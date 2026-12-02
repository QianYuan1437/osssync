import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/theme_provider.dart';
import 'widgets/main_shell.dart';

class OssSyncApp extends StatelessWidget {
  const OssSyncApp({super.key, this.home = const MainShell()});
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OSS Sync',
      debugShowCheckedModeBanner: false,
      themeMode: context.watch<ThemeProvider>().themeMode,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: home,
    );
  }

  ThemeData _theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
        seedColor: const Color(0xffa47c16), brightness: brightness);
    final dark = brightness == Brightness.dark;
    final surface = dark ? const Color(0xff232228) : Colors.white;
    final outline = colors.outlineVariant.withValues(alpha: .55);
    final radius = BorderRadius.circular(14);
    final controls = RoundedRectangleBorder(borderRadius: radius);
    final card = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: outline));
    return ThemeData(
      colorScheme: colors,
      visualDensity: VisualDensity.compact,
      fontFamilyFallback: const [
        'Microsoft YaHei UI',
        'PingFang SC',
        'Noto Sans CJK SC'
      ],
      scaffoldBackgroundColor:
          dark ? const Color(0xff17171c) : const Color(0xfff8f7f5),
      dividerTheme: DividerThemeData(color: outline),
      navigationRailTheme: NavigationRailThemeData(
          backgroundColor: Colors.transparent,
          indicatorColor: colors.primaryContainer),
      cardTheme: CardThemeData(color: surface, elevation: 0, shape: card),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHighest.withValues(alpha: .55),
        border: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: colors.primary, width: 1.5)),
      ),
      filledButtonTheme:
          FilledButtonThemeData(style: FilledButton.styleFrom(shape: controls)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(shape: controls)),
      textButtonTheme:
          TextButtonThemeData(style: TextButton.styleFrom(shape: controls)),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: card),
      popupMenuTheme: PopupMenuThemeData(color: surface, shape: controls),
    );
  }
}
