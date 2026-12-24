import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osssync/app.dart';
import 'package:osssync/models/sync_task.dart';
import 'package:osssync/providers/account_provider.dart';
import 'package:osssync/providers/locale_provider.dart';
import 'package:osssync/providers/sync_provider.dart';
import 'package:osssync/providers/theme_provider.dart';
import 'package:osssync/services/storage_service.dart';
import 'package:osssync/services/window_material.dart';
import 'package:osssync/widgets/desktop_title_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AccountProvider> openWorkspace(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async => call.method == 'isMaximized' ? false : null);
  final store = StorageService();
  await store.init();
  final accounts = AccountProvider(store);
  await accounts.addAccount(accounts.createNewAccount(
      name: '演示', accessKeyId: 'test', accessKeySecret: 'test'));
  await tester.pumpWidget(MultiProvider(
      providers: [
        Provider.value(value: store),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider.value(value: accounts),
        ChangeNotifierProvider(create: (_) => SyncProvider(store)),
        ChangeNotifierProvider(create: (_) => ThemeProvider(store)),
      ],
      child: const RepaintBoundary(
          key: ValueKey('workspace'), child: OssSyncApp())));
  await tester.pumpAndSettle();
  return accounts;
}

Future<void> click(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);

Future<void> checkTransition(WidgetTester tester, Finder trigger,
    {Finder? firstFrame}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('workspace')));
  final rail = tester.getRect(find.byType(NavigationRail));
  // Sample the empty corner beside the sidebar, clear of moving page content.
  final sample = Rect.fromLTWH(rail.right + 8, rail.top + 2, 1, 1);
  Future<int> background() async {
    final pixel = await tester.runAsync(() async {
      final layer = boundary.debugLayer! as OffsetLayer;
      final image = await layer.toImage(sample);
      try {
        final data =
            await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        return data!.getUint32(0);
      } finally {
        image.dispose();
      }
    });
    return pixel!;
  }

  final initial = await background();
  await tester.tap(trigger);
  await tester.pump();
  // Menu actions can push the route one frame after the menu closes.
  var checkedForm = false;
  for (var frame = 0; frame <= 28; frame++) {
    if (firstFrame != null &&
        !checkedForm &&
        find.byType(Form).evaluate().isNotEmpty) {
      expect(firstFrame, findsOneWidget);
      checkedForm = true;
    }
    expect(await background(), initial, reason: '$trigger at ${frame * 16} ms');
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
  expect(await background(), initial);
  if (firstFrame != null) expect(checkedForm, isTrue);
}

void main() {
  testWidgets('Workspace background stays constant throughout page transitions',
      variant: TargetPlatformVariant(const {
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.android,
      }), (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('osssync/window'), (call) async => true);
    await openWorkspace(tester);
    final appearance =
        tester.element(find.byType(NavigationRail)).read<ThemeProvider>();
    await appearance.setThemeMode(ThemeMode.dark);
    // Simulate a supported translucent window without invoking native plugins.
    appearance.translucent = supportsWindowMaterials;
    await appearance.saveOpacity(.65);
    await tester.pumpAndSettle();
    expect(appearance.translucent, supportsWindowMaterials);
    await click(tester, find.text('账户'));
    await checkTransition(tester, find.text('新增账户'));
    await checkTransition(tester, find.text('取消'));
    await checkTransition(tester, find.byTooltip('编辑'));
    await checkTransition(tester, find.text('取消'));
    await click(tester, find.byIcon(Icons.sync_rounded).first);
    await checkTransition(tester, find.text('新建任务'));
    await checkTransition(tester, find.text('取消'));
  });

  testWidgets(
      'A narrow editor keeps the drawer and system back closes it first',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openWorkspace(tester);
    await click(tester, find.byIcon(Icons.menu));
    await click(tester, find.text('账户'));
    await click(tester, find.text('新增账户'));
    expect(find.byTooltip('外观'), findsOneWidget);
    await click(tester, find.byIcon(Icons.menu));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDrawer), findsNothing);
    expect(find.text('账户信息'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('账户管理'), findsOneWidget);
  });

  testWidgets('Changing region updates the editable endpoint in account edit',
      (tester) async {
    final accounts = await openWorkspace(tester);
    await click(tester, find.text('账户'));
    await click(tester, find.byTooltip('编辑'));
    await click(tester, find.text('添加存储桶'));
    await tester.enterText(field('配置名称'), '生产');
    await tester.enterText(field('Bucket 名称'), 'my-bucket');
    await click(tester, find.byType(DropdownButtonFormField<String>));
    await click(tester, find.text('华东2（上海）').last);
    final endpoint = tester.widget<TextField>(field('Endpoint'));
    expect(endpoint.controller!.text, 'oss-cn-shanghai.aliyuncs.com');
    expect(endpoint.readOnly, isFalse);
    await tester.enterText(field('Endpoint'), 'https://example.com/path');
    await click(tester, find.text('保存'));
    expect(accounts.bucketConfigs, isEmpty);
    expect(find.text('请填写有效域名，不含协议或路径'), findsOneWidget);
    const custom = 'oss-cn-shanghai-internal.aliyuncs.com';
    await tester.enterText(field('Endpoint'), custom);
    await click(tester, find.text('保存'));
    expect(accounts.bucketConfigs.single.region, 'cn-shanghai');
    expect(accounts.bucketConfigs.single.endpoint, custom);
    await checkTransition(tester, find.byTooltip('编辑'),
        firstFrame: field('Endpoint'));
    expect(
        tester.widget<TextField>(field('Endpoint')).controller!.text, custom);
    await click(tester, find.text('添加存储桶'));
    await click(tester, find.byType(DropdownButtonFormField<String>).last);
    await click(tester, find.text('华北2（北京）').last);
    expect(tester.widget<TextField>(field('Endpoint').first).controller!.text,
        custom);
    await click(tester, find.byTooltip('删除此存储桶').first);
    expect(tester.widget<TextField>(field('Endpoint')).controller!.text,
        'oss-cn-beijing.aliyuncs.com');
  });

  testWidgets('Account and task editors keep the sidebar and appearance menu',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    await openWorkspace(tester);
    final rail = find.byType(NavigationRail);
    final bounds = tester.getRect(rail);
    final menu = tester.getRect(find.byTooltip('外观'));
    await click(tester, find.text('账户'));
    await click(tester, find.text('新增账户'));
    expect(find.text('账户信息'), findsOneWidget);
    expect(rail, findsOneWidget);
    expect(tester.getRect(rail), bounds);
    expect(tester.widget<NavigationRail>(rail).selectedIndex, 1);
    await click(tester, find.text('取消'));
    await click(tester, find.byTooltip('编辑'));
    expect(tester.getRect(rail), bounds);
    await tester.enterText(field('账户名称'), '未保存');
    await click(tester, find.byIcon(Icons.sync_rounded).first);
    await click(tester, find.text('新建任务'));
    expect(find.text('新建同步任务'), findsOneWidget);
    expect(tester.getRect(rail), bounds);
    expect(tester.getRect(find.byTooltip('外观')), menu);
    await tester.enterText(field('任务名称'), '草稿');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('新建任务'), findsOneWidget);
    await click(tester, find.text('新建任务'));
    expect(find.text('草稿'), findsOneWidget);
    await click(tester, find.text('取消'));
    expect(tester.element(rail).read<SyncProvider>().getDraft(null), isNull);
    await click(tester, find.text('账户'));
    expect(find.text('未保存'), findsOneWidget);
    await click(tester, find.text('账户'));
    expect(find.text('账户管理'), findsOneWidget);
  });

  testWidgets('Task editing and remote browsing stay inside their sections',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    final accounts = await openWorkspace(tester);
    final rail = find.byType(NavigationRail);
    final bounds = tester.getRect(rail);
    final sync = tester.element(rail).read<SyncProvider>();
    final bucket = accounts.createNewBucketConfig(
        accountId: accounts.accounts.single.id,
        name: '测试',
        bucketName: 'example',
        endpoint: 'oss.example.invalid',
        region: 'cn-hangzhou');
    await accounts.addBucketConfig(bucket);
    await sync.addTask(sync.createNewTask(
        name: '测试任务',
        accountId: bucket.accountId,
        bucketConfigId: bucket.id,
        localPath: 'folder',
        remotePath: '',
        syncDirection: SyncDirection.upload,
        intervalMinutes: 0));
    await tester.pumpAndSettle();
    await click(tester, find.text('管理任务'));
    await click(tester, find.byIcon(Icons.more_vert));
    await checkTransition(tester, find.text('编辑任务'),
        firstFrame: find.text('测试 (example)'));
    expect(find.text('编辑同步任务'), findsOneWidget);
    expect(tester.getRect(rail), bounds);
    await click(tester, find.text('保存'));
    expect(find.text('新建任务'), findsOneWidget);
    expect(sync.getDraft(sync.tasks.single.id), isNull);
    await click(tester, find.text('远程文件'));
    await checkTransition(tester, find.text('测试任务'));
    expect(tester.getRect(rail), bounds);
    expect(tester.widget<NavigationRail>(rail).selectedIndex, 5);
    await checkTransition(tester, find.byTooltip('返回'));
    expect(find.text('测试任务'), findsOneWidget);
    await click(tester, find.text('测试任务'));
    await click(tester, find.byIcon(Icons.sync_rounded).first);
    await click(tester, find.byIcon(Icons.more_vert));
    await click(tester, find.text('编辑任务'));
    await accounts.deleteBucketConfig(bucket.id);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await click(tester, find.text('远程文件'));
    expect(find.text('上传'), findsNothing);
    await click(tester, find.text('返回'));
    expect(find.text('测试任务'), findsOneWidget);
  });

  testWidgets('Dark title and editor share the workspace background',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    final frameModes = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('osssync/window'), (call) async {
      if (call.method == 'setDarkFrame') frameModes.add(call.arguments as bool);
      return null;
    });
    await openWorkspace(tester);
    await click(tester, find.byTooltip('外观'));
    await click(tester, find.text('深色模式'));
    await click(tester, find.text('账户'));
    await click(tester, find.text('新增账户'));
    final theme = Theme.of(tester.element(find.byType(DesktopTitleBar)));
    expect(theme.brightness, Brightness.dark);
    expect(frameModes, [false, true]);
    final background = find.byWidgetPredicate(
        (w) => w is Material && w.color == theme.scaffoldBackgroundColor);
    final surface = tester.element(
        find.ancestor(of: find.text('OSS Sync'), matching: background));
    expect(
        tester.element(
            find.ancestor(of: find.text('账户信息'), matching: background)),
        same(surface));
    await click(tester, find.byTooltip('外观'));
    await click(tester, find.text('浅色模式'));
    final light = Theme.of(tester.element(find.byType(DesktopTitleBar)));
    expect(light.brightness, Brightness.light);
    expect(frameModes, [false, true, false]);
    expect((surface.widget as Material).color, light.scaffoldBackgroundColor);
    expect(find.text('账户信息'), findsOneWidget);
  });
}
