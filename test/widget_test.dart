import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osssync/app.dart';
import 'package:osssync/models/sync_task.dart';
import 'package:osssync/providers/account_provider.dart';
import 'package:osssync/providers/locale_provider.dart';
import 'package:osssync/providers/sync_provider.dart';
import 'package:osssync/providers/theme_provider.dart';
import 'package:osssync/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Dashboard survives resize, task changes and navigation',
      (tester) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    final store = StorageService();
    await store.init();
    final sync = SyncProvider(store);
    final theme = ThemeProvider(store);
    await theme.init();
    expect(theme.themeMode, ThemeMode.dark);
    await tester.pumpWidget(MultiProvider(providers: [
      Provider.value(value: store),
      ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ChangeNotifierProvider(create: (_) => AccountProvider(store)),
      ChangeNotifierProvider.value(value: sync),
      ChangeNotifierProvider.value(value: theme),
    ], child: const OssSyncApp()));
    expect(find.text('添加账户'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '立即同步全部'))
            .onPressed,
        isNull);
    await tester.tap(find.text('管理任务'));
    await tester.pumpAndSettle();
    expect(find.text('新建任务'), findsOneWidget);
    await sync.addTask(sync.createNewTask(
        name: '项目备份',
        accountId: 'a',
        bucketConfigId: 'b',
        localPath: 'folder',
        remotePath: '',
        syncDirection: SyncDirection.upload,
        intervalMinutes: 0));
    await tester.tap(find.text('控制台'));
    await tester.pumpAndSettle();
    expect(find.text('项目备份'), findsOneWidget);
    await tester.tap(find.text('立即同步全部'));
    await tester.pumpAndSettle();
    expect(sync.tasks.single.status, SyncStatus.error);
    for (final width in [1200.0, 800.0]) {
      await tester.binding.setSurfaceSize(Size(width, 600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byTooltip('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(await store.getThemeMode(), 'system');
    await tester.binding.setSurfaceSize(null);
  });
  testWidgets('Phone layout opens pages through the navigation drawer',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final store = StorageService();
    await store.init();
    await tester.pumpWidget(MultiProvider(providers: [
      Provider.value(value: store),
      ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ChangeNotifierProvider(create: (_) => AccountProvider(store)),
      ChangeNotifierProvider(create: (_) => SyncProvider(store)),
      ChangeNotifierProvider(create: (_) => ThemeProvider(store)),
    ], child: const OssSyncApp()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('账户'));
    await tester.pumpAndSettle();
    expect(find.text('新增账户'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
