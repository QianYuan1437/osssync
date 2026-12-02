import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../providers/locale_provider.dart';
import '../providers/theme_provider.dart';
import 'choice_menu.dart';

bool get hasDesktopCaption =>
    !kIsWeb &&
    {TargetPlatform.windows, TargetPlatform.linux}
        .contains(defaultTargetPlatform);

class DesktopTitleBar extends StatelessWidget {
  const DesktopTitleBar({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
        color: theme.scaffoldBackgroundColor,
        child: SizedBox(
            height: 38,
            child: Row(children: [
              Expanded(
                  child: DragToMoveArea(
                      child: Padding(
                padding: const EdgeInsets.only(left: 18),
                child: Row(children: [
                  Icon(Icons.cloud_sync_rounded,
                      color: theme.colorScheme.primary, size: 23),
                  const SizedBox(width: 8),
                  const Text('OSS Sync',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
              ))),
              const AppearanceMenu(),
              const SizedBox(width: 10),
              SizedBox(
                  width: 138,
                  child: WindowCaption(
                      brightness: theme.brightness,
                      backgroundColor: Colors.transparent)),
            ])));
  }
}

class AppearanceMenu extends StatelessWidget {
  const AppearanceMenu({super.key});
  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleProvider>().t;
    final theme = context.watch<ThemeProvider>();
    return ChoiceMenu<ThemeMode>(
      value: theme.themeMode,
      label: t('外观', 'Appearance'),
      width: 118,
      icon: Icons.contrast_rounded,
      onChanged: theme.setThemeMode,
      options: {
        ThemeMode.system: t('跟随系统', 'System'),
        ThemeMode.light: t('浅色模式', 'Light'),
        ThemeMode.dark: t('深色模式', 'Dark')
      },
    );
  }
}
