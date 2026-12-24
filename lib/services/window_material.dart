import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;

enum WindowMaterial { solid, transparent, acrylic, mica }

bool get supportsWindowMaterials =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

class WindowMaterialController {
  static const _channel = MethodChannel('osssync/window');
  static Future<void>? _init;
  Future<void> _pending = Future.value();
  (WindowMaterial, Brightness)? _latest;

  void apply(WindowMaterial material, Brightness brightness,
      void Function(bool translucent, bool fallback) onApplied) {
    final request = (material, brightness);
    if (!supportsWindowMaterials || request == _latest) return;
    _latest = request;
    _pending = _pending.then((_) async {
      if (_latest != request) return;
      try {
        final dark = brightness == Brightness.dark;
        await _channel.invokeMethod<void>('setDarkFrame', dark);
        if (material == WindowMaterial.solid && _init == null) return;
        _init ??= acrylic.Window.initialize();
        await _init;
        final supported = await _channel.invokeMethod<bool>(
                'prepareMaterial', material.name) ??
            false;
        final effective = supported ? material : WindowMaterial.solid;
        final tint = dark ? const Color(0xff17171c) : const Color(0xfff8f7f5);
        await acrylic.Window.setEffect(
          effect: switch (effective) {
            WindowMaterial.solid => acrylic.WindowEffect.solid,
            WindowMaterial.transparent => acrylic.WindowEffect.transparent,
            WindowMaterial.acrylic => acrylic.WindowEffect.acrylic,
            WindowMaterial.mica => acrylic.WindowEffect.mica,
          },
          dark: dark,
          color: tint.withValues(
              alpha: effective == WindowMaterial.solid
                  ? 1
                  : effective == WindowMaterial.transparent
                      ? 0
                      : .3),
        );
        if (_latest == request) {
          onApplied(effective != WindowMaterial.solid, !supported);
        }
      } catch (_) {
        if (_latest == request) onApplied(false, true);
      }
    });
  }
}
