import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';
import 'package:provider/provider.dart';

import 'providers/theme_provider.dart';
import 'widgets/main_shell.dart';
import 'widgets/desktop_title_bar.dart';

class OssSyncApp extends StatelessWidget {
  const OssSyncApp({super.key, this.home = const MainShell()});
  final Widget home;

  static final _transitions = PageTransitionsTheme(builders: {
    ...const PageTransitionsTheme().builders,
    TargetPlatform.windows: const _WorkspaceTransitions(),
    TargetPlatform.linux: const _WorkspaceTransitions(),
    TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(
        fallbackColor: Colors.transparent),
  });

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<ThemeProvider>();
    final opacity = appearance.translucent ? appearance.opacity : 1.0;
    return MaterialApp(
      title: 'OSS Sync',
      debugShowCheckedModeBanner: false,
      themeMode: appearance.themeMode,
      theme: _theme(Brightness.light, opacity),
      darkTheme: _theme(Brightness.dark, opacity),
      builder: (context, navigator) {
        if (!hasDesktopCaption) return navigator!;
        appearance.applyMaterial(Theme.of(context).brightness);
        // Paint one surface for the whole window, including translucent modes.
        final content = Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Column(children: [
            const DesktopTitleBar(),
            Expanded(child: navigator!),
          ]),
        );
        return Overlay.wrap(
            child: defaultTargetPlatform == TargetPlatform.linux
                ? DragToResizeArea(resizeEdgeSize: 4, child: content)
                : content);
      },
      home: home,
    );
  }

  ThemeData _theme(Brightness brightness, double opacity) {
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
      pageTransitionsTheme: _transitions,
      visualDensity: VisualDensity.compact,
      fontFamilyFallback: const [
        'Microsoft YaHei UI',
        'PingFang SC',
        'Noto Sans CJK SC'
      ],
      scaffoldBackgroundColor:
          (dark ? const Color(0xff17171c) : const Color(0xfff8f7f5))
              .withValues(alpha: opacity),
      buttonTheme: const ButtonThemeData(alignedDropdown: true),
      dividerTheme: DividerThemeData(color: outline),
      navigationRailTheme: NavigationRailThemeData(
          backgroundColor: Colors.transparent,
          indicatorColor: colors.primaryContainer),
      cardTheme: CardThemeData(
          color: surface.withValues(alpha: opacity), elevation: 0, shape: card),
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

// Desktop pages share the shell's background. The default zoom transition
// paints an extra surface over it, changing both its color and opacity.
class _WorkspaceTransitions extends PageTransitionsBuilder {
  const _WorkspaceTransitions();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      child;
}
