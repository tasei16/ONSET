import 'dart:io';

import 'package:flutter/services.dart';

/// Platform bridge for fullscreen swipe controls: media volume and reversible
/// per-window screen brightness on Android.
class ScreenControl {
  const ScreenControl();

  static const ScreenControl instance = ScreenControl();

  static const _channel = MethodChannel('onset/screen-control');

  bool get isSupported => Platform.isAndroid;

  Future<double> getVolume() async {
    if (!isSupported) return 0.5;
    try {
      final value = await _channel.invokeMethod<num>('getVolume');
      return (value?.toDouble() ?? 0.5).clamp(0.0, 1.0);
    } on PlatformException {
      return 0.5;
    } on MissingPluginException {
      return 0.5;
    }
  }

  Future<void> setVolume(double value) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('setVolume', value.clamp(0.0, 1.0));
    } on PlatformException {
      // Best-effort control.
    } on MissingPluginException {
      // Not available outside Android runtime (e.g. unit tests).
    }
  }

  Future<double> getBrightness() async {
    if (!isSupported) return 0.5;
    try {
      final value = await _channel.invokeMethod<num>('getBrightness');
      return (value?.toDouble() ?? 0.5).clamp(0.0, 1.0);
    } on PlatformException {
      return 0.5;
    } on MissingPluginException {
      return 0.5;
    }
  }

  Future<void> setBrightness(double value) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>(
        'setBrightness',
        value.clamp(0.01, 1.0),
      );
    } on PlatformException {
      // Best-effort control.
    } on MissingPluginException {
      // Not available outside Android runtime (e.g. unit tests).
    }
  }

  Future<void> resetBrightness() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('resetBrightness');
    } on PlatformException {
      // Best-effort cleanup.
    } on MissingPluginException {
      // Not available outside Android runtime.
    }
  }
}
