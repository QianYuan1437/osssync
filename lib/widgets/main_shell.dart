import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/locale_provider.dart';
import '../providers/sync_provider.dart';
import 'desktop_title_bar.dart';
import '../screens/accounts_screen.dart';
import '../screens/file_preview_screen.dart';
import '../screens/home_screen.dart';
import '../screens/logs_screen.dart';
import '../screens/remote_files_screen.dart';
import '../screens/sync_tasks_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  bool _drawerOpen = false;
  final _navigators = {0: GlobalKey<NavigatorState>()};

  void _go(int index) {
    if (index == _index) {
      _navigators[index]?.currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() {
      _index = index;
      _navigators.putIfAbsent(index, () => GlobalKey<NavigatorState>());
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleProvider>().t;
    final colors = Theme.of(context).colorScheme;
    final syncing = context.select<SyncProvider, bool>((s) => s.hasAnySyncing);
    final pages = [
      HomeScreen(onManage: () => _go(2)),
      const AccountsScreen(),
      const SyncTasksScreen(),
      const LogsScreen(),
      const FilePreviewScreen(),
      const RemoteFilesScreen(),
      const AppSettingsScreen(),
    ];
    final destinations = [
      (Icons.grid_view_rounded, t('控制台', 'Overview')),
      (Icons.manage_accounts_outlined, t('账户', 'Accounts')),
      (Icons.sync_rounded, t('同步任务', 'Tasks')),
      (Icons.history_rounded, t('同步日志', 'Logs')),
      (Icons.folder_open_rounded, t('文件预览', 'Local files')),
      (Icons.cloud_outlined, t('远程文件', 'Remote')),
      (Icons.tune_rounded, t('设置', 'Settings')),
    ];
    final narrow = MediaQuery.sizeOf(context).width < 640;
    return Scaffold(
        backgroundColor: hasDesktopCaption ? Colors.transparent : null,
        onDrawerChanged: (open) => setState(() => _drawerOpen = open),
        drawer: narrow
            ? NavigationDrawer(
                selectedIndex: _index,
                onDestinationSelected: (index) {
                  Navigator.pop(context);
                  _go(index);
                },
                children: [
                  for (final entry in destinations)
                    NavigationDrawerDestination(
                        icon: Icon(entry.$1), label: Text(entry.$2)),
                ],
              )
            : null,
        body: SafeArea(
            child: Column(children: [
          if (!hasDesktopCaption)
            Material(
                type: MaterialType.transparency,
                child: SizedBox(
                    height: 52,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(children: [
                          if (narrow)
                            Builder(
                                builder: (ctx) => IconButton(
                                      tooltip: MaterialLocalizations.of(ctx)
                                          .openAppDrawerTooltip,
                                      icon: const Icon(Icons.menu),
                                      onPressed: () =>
                                          Scaffold.of(ctx).openDrawer(),
                                    )),
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(10)),
                              child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(Icons.cloud_sync_rounded,
                                      size: 22,
                                      color: colors.onPrimaryContainer))),
                          const SizedBox(width: 10),
                          Text('OSS Sync',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          const AppearanceMenu(),
                        ])))),
          if (hasDesktopCaption && narrow)
            Align(
                alignment: Alignment.centerLeft,
                child: Builder(
                    builder: (ctx) => IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: () => Scaffold.of(ctx).openDrawer()))),
          const Divider(height: 1),
          Expanded(
              child: Row(children: [
            if (!narrow)
              SizedBox(
                  width: 92,
                  child: NavigationRail(
                    scrollable: true,
                    minWidth: 92,
                    selectedIndex: _index,
                    onDestinationSelected: _go,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final (i, entry) in destinations.indexed)
                        NavigationRailDestination(
                          icon: Badge(
                              isLabelVisible: i == 2 && syncing,
                              child: Icon(entry.$1, size: 21)),
                          label: Text(entry.$2),
                        ),
                    ],
                  )),
            if (!narrow) const VerticalDivider(width: 1),
            Expanded(
                child: IndexedStack(index: _index, children: [
              for (var i = 0; i < pages.length; i++)
                TickerMode(enabled: i == _index, child: _section(i, pages[i])),
            ])),
          ])),
        ])));
  }

  Widget _section(int index, Widget page) {
    final key = _navigators[index];
    if (key == null) return const SizedBox.shrink();
    // Keep unfinished forms in their own tab. Only the visible navigator
    // should handle system back, even when several tabs have open editors.
    return NavigatorPopHandler<Object?>(
      enabled: index == _index && !_drawerOpen,
      onPopWithResult: (_) {
        if (index == _index && !_drawerOpen) key.currentState?.maybePop();
      },
      child: Navigator(
        key: key,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => page,
        ),
      ),
    );
  }
}
