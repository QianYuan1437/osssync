import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/account_model.dart';
import '../models/bucket_config.dart';
import '../models/sync_log.dart';
import '../models/sync_task.dart';
import 'oss_service.dart';

class SyncEngine {
  SyncEngine({this.createService = OssService.new});

  final OssService Function({
    required AccountModel account,
    required BucketConfig bucket,
  }) createService;
  bool _cancelled = false;

  OssService? _service;

  void cancel() {
    _cancelled = true;
    _service?.cancel();
  }

  Future<SyncLog> runSync({
    required SyncTask task,
    required AccountModel account,
    required BucketConfig bucket,
    void Function(String message)? onProgress,
  }) async {
    final started = DateTime.now();
    final oss = createService(account: account, bucket: bucket);
    _service = oss;
    final errors = <String>[];
    int uploaded = 0, downloaded = 0, skipped = 0;
    try {
      final root = Directory(task.localPath);
      if (!await root.exists()) {
        if (task.syncDirection != SyncDirection.download) {
          throw FileSystemException('本地同步目录不存在', root.path);
        }
        await root.create(recursive: true);
      }
      final prefix = task.remotePath
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'^/+|/+$'), '');
      final folder = prefix.isEmpty ? '' : '$prefix/';
      onProgress?.call('正在获取 OSS 文件列表…');
      final remote = <String, OssObject>{
        for (final obj in await oss.listObjects(folder))
          if (obj.key.startsWith(folder) && !obj.key.endsWith('/'))
            obj.key.substring(folder.length): obj,
      };
      onProgress?.call('正在扫描本地目录…');
      final local = <String, File>{};
      await for (final entry
          in root.list(recursive: true, followLinks: false)) {
        if (_cancelled) throw StateError('同步已取消');
        if (entry is File) {
          local[p.split(p.relative(entry.path, from: root.path)).join('/')] =
              entry;
        }
      }

      final keys = <String>{
        if (task.syncDirection != SyncDirection.download) ...local.keys,
        if (task.syncDirection != SyncDirection.upload) ...remote.keys,
      };
      final spellings = <String, String>{};
      final collisions = <String>{};
      if (Platform.isWindows && task.syncDirection != SyncDirection.upload) {
        for (final key in {...local.keys, ...remote.keys}) {
          final folded = key.toLowerCase();
          if (spellings.putIfAbsent(folded, () => key) != key) {
            collisions.add(folded);
          }
        }
      }
      for (final key in keys) {
        if (_cancelled) throw StateError('同步已取消');
        try {
          if (collisions.contains(key.toLowerCase())) {
            throw StateError('文件名仅大小写不同，请手动处理');
          }
          final file = local[key];
          final obj = remote[key];
          var upload =
              obj == null || task.syncDirection == SyncDirection.upload;
          if (file != null && obj != null) {
            final stat = await file.stat();
            if (stat.size == obj.size &&
                (await md5.bind(file.openRead()).first).toString() ==
                    obj.etag) {
              skipped++;
              continue;
            }
            if (task.syncDirection == SyncDirection.bidirectional) {
              // OSS reports whole seconds. A tie cannot identify a newer copy.
              final localSecond = stat.modified.millisecondsSinceEpoch ~/ 1000;
              final remoteSecond =
                  obj.lastModified.millisecondsSinceEpoch ~/ 1000;
              if (localSecond == remoteSecond) {
                throw StateError('修改时间相同但内容无法确认一致，请手动处理');
              }
              upload = localSecond > remoteSecond;
            }
          }
          if (upload) {
            onProgress?.call('上传: $key');
            await oss.uploadFile(file!.path, '$folder$key');
            uploaded++;
          } else {
            final target = await _downloadTarget(root, key);
            onProgress?.call('下载: $key');
            await oss.downloadFile(obj!.key, target.path);
            await target.setLastModified(obj.lastModified);
            downloaded++;
          }
        } catch (e) {
          if (_cancelled) rethrow;
          errors.add('$key: $e');
        }
      }
    } catch (e) {
      errors.add('同步失败: $e');
    }
    _service = null;
    final counts = '上传 $uploaded, 下载 $downloaded, 跳过 $skipped';
    return SyncLog(
      id: const Uuid().v4(),
      taskId: task.id,
      taskName: task.name,
      timestamp: started,
      level: errors.isEmpty ? LogLevel.success : LogLevel.error,
      message:
          errors.isEmpty ? '同步成功: $counts' : '$counts\n${errors.join('\n')}',
      filesUploaded: uploaded,
      filesDownloaded: downloaded,
      filesSkipped: skipped,
      duration: DateTime.now().difference(started),
    );
  }

  Future<File> _downloadTarget(Directory root, String key) async {
    var path = root.path;
    for (final part in key.split('/')) {
      if (part.isEmpty ||
          part == '.' ||
          part == '..' ||
          part.contains('\\') ||
          (Platform.isWindows &&
              (RegExp(r'[<>:"|?*\x00-\x1f]|[. ]$').hasMatch(part) ||
                  RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)',
                          caseSensitive: false)
                      .hasMatch(part)))) {
        throw FormatException('对象名称无法映射到本地文件', key);
      }
      path = p.join(path, part);
      if (await FileSystemEntity.isLink(path)) {
        throw FileSystemException('同步路径包含链接', path);
      }
    }
    return File(path);
  }
}
