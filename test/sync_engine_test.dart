import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osssync/models/account_model.dart';
import 'package:osssync/models/bucket_config.dart';
import 'package:osssync/models/sync_log.dart';
import 'package:osssync/models/sync_task.dart';
import 'package:osssync/services/oss_service.dart';
import 'package:osssync/services/sync_engine.dart';

void main() {
  final date = DateTime.utc(2025, 4, 1);
  late Directory root;
  late HttpServer server;
  late Dio client;
  late Map<String, String> remote;
  late List<String> transfers;
  var failedDownload = false;
  Completer<void>? partialSent;
  Completer<void>? releaseServer;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('oss-sync-test-');
    remote = {};
    transfers = [];
    failedDownload = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    client = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        request.path = request.uri
            .replace(scheme: 'http', host: '127.0.0.1', port: server.port)
            .toString();
        handler.next(request);
      }));
    server.listen((request) async {
      final key = request.uri.pathSegments.join('/');
      final response = request.response;
      if (request.uri.queryParameters.containsKey('prefix')) {
        final xml =
            StringBuffer('<ListBucketResult><IsTruncated>false</IsTruncated>');
        for (final entry in remote.entries) {
          final bytes = utf8.encode(entry.value);
          xml.write(
              '<Contents><Key>${const HtmlEscape().convert(entry.key)}</Key>'
              '<LastModified>${date.toIso8601String()}</LastModified>'
              '<ETag>&quot;${md5.convert(bytes)}&quot;</ETag><Size>${bytes.length}</Size></Contents>');
        }
        response.write('$xml</ListBucketResult>');
      } else if (request.method == 'PUT') {
        transfers.add('upload $key');
        final bytes = await request
            .fold<List<int>>([], (data, chunk) => data..addAll(chunk));
        if (request.headers.value('Content-MD5') !=
            base64.encode(md5.convert(bytes).bytes)) {
          response.statusCode = 400;
        } else {
          remote[key] = utf8.decode(bytes);
        }
      } else {
        transfers.add('download $key');
        if (partialSent != null) {
          response.add([1]);
          await response.flush();
          partialSent!.complete();
          await releaseServer!.future;
        } else if (failedDownload) {
          response.contentLength = 150;
          final socket = await response.detachSocket();
          socket.add([0]);
          await socket.flush();
          await socket.close();
          return;
        }
        if (partialSent == null) response.add(utf8.encode(remote[key]!));
      }
      await response.close();
    });
  });

  tearDown(() async {
    client.close(force: true);
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  SyncEngine engine() => SyncEngine(
        createService: ({required account, required bucket}) =>
            OssService(account: account, bucket: bucket, client: client),
      );

  Future<SyncLog> run(SyncDirection direction, [SyncEngine? active]) =>
      (active ?? engine()).runSync(
        task: SyncTask(
            id: 't',
            name: 'backup',
            accountId: 'a',
            bucketConfigId: 'b',
            localPath: root.path,
            remotePath: '/docs',
            syncDirection: direction,
            intervalMinutes: 0,
            isEnabled: true,
            status: SyncStatus.idle,
            createdAt: date),
        account: AccountModel(
            id: 'a',
            name: 'test',
            accessKeyId: 'test',
            accessKeySecret: 'test',
            createdAt: date),
        bucket: BucketConfig(
            id: 'b',
            name: 'test',
            accountId: 'a',
            bucketName: 'bucket',
            endpoint: 'example.invalid',
            region: 'test',
            createdAt: date),
      );

  Future<File> local(String name, String text, int dayOffset) async {
    final file = await File('${root.path}/$name').writeAsString(text);
    await file.setLastModified(date.add(Duration(days: dayOffset)));
    return file;
  }

  test('Two-way transfer chooses the newer side and counts each key once',
      () async {
    remote = {
      'docs/cloud': 'remote-new',
      'docs/local': 'old',
      'docs/equal': 'same',
      'docs/图 & 表': 'cloud only',
      'docs/folder/': ''
    };
    final cloud = await local('cloud', 'old', -1);
    await local('local', 'local-new', 1);
    await local('equal', 'same', 1);
    await local('only-local', 'new', 1);
    final log = await run(SyncDirection.bidirectional);
    expect(log.level, LogLevel.success, reason: log.message);
    expect(
        [log.filesUploaded, log.filesDownloaded, log.filesSkipped], [2, 2, 1]);
    expect(await cloud.readAsString(), 'remote-new');
    expect((await cloud.lastModified()).toUtc(), date);
    expect(remote['docs/local'], 'local-new');
    expect(await File('${root.path}/图 & 表').readAsString(), 'cloud only');
    expect(transfers.length, 4);
  });

  test('Equal timestamps preserve both versions and report a conflict',
      () async {
    final file = await local('file', 'one', 0);
    remote['docs/file'] = 'two';
    final log = await run(SyncDirection.bidirectional);
    expect(log.level, LogLevel.error);
    expect(transfers, isEmpty);
    expect(await file.readAsString(), 'one');
    expect(remote['docs/file'], 'two');
  });

  test('One-way upload and download keep their configured direction', () async {
    final file = await local('file', 'older', -1);
    remote['docs/file'] = 'newer';
    expect((await run(SyncDirection.upload)).filesUploaded, 1);
    expect(remote['docs/file'], 'older');
    remote['docs/file'] = 'cloud';
    expect((await run(SyncDirection.download)).filesDownloaded, 1);
    expect(await file.readAsString(), 'cloud');
  });

  test('Interrupted download keeps the original and removes partial data',
      () async {
    final file = await local('file', 'original', -1);
    remote['docs/file'] = 'different';
    failedDownload = true;
    expect((await run(SyncDirection.download)).level, LogLevel.error);
    expect(await file.readAsString(), 'original');
    expect(await root.list().length, 1);
  });
  test('Cancelling a stalled download closes it and removes staging data',
      () async {
    final file = await local('file', 'original', -1);
    remote['docs/file'] = 'different';
    partialSent = Completer<void>();
    releaseServer = Completer<void>();
    final active = engine();
    final running = run(SyncDirection.download, active);
    try {
      await partialSent!.future.timeout(const Duration(seconds: 3));
      active.cancel();
      final log = await running.timeout(const Duration(seconds: 2));
      expect(log.level, LogLevel.error);
      expect(await file.readAsString(), 'original');
      expect(await root.list().length, 1);
    } finally {
      releaseServer!.complete();
    }
  });
}
