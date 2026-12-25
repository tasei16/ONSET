import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/channel/video/fullscreen_swipe_controls.dart';
import 'package:onset/services/screen_control.dart';
import 'package:onset/theme.dart';

class FakeScreenControl extends ScreenControl {
  double volume = 0.5;
  double brightness = 0.5;
  final volumeHistory = <double>[];
  final brightnessHistory = <double>[];
  int resetCount = 0;

  @override
  bool get isSupported => true;

  @override
  Future<double> getVolume() async => volume;

  @override
  Future<void> setVolume(double value) async {
    volume = value;
    volumeHistory.add(value);
  }

  @override
  Future<double> getBrightness() async => brightness;

  @override
  Future<void> setBrightness(double value) async {
    brightness = value;
    brightnessHistory.add(value);
  }

  @override
  Future<void> resetBrightness() async {
    resetCount++;
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: const OnsetThemes(colorSchemeSeed: Color(0xffc8ff3d)).dark,
    home: Scaffold(
      body: SizedBox(width: 800, height: 400, child: child),
    ),
  );
}

void main() {
  testWidgets('left half vertical swipe adjusts brightness and resets on exit', (
    tester,
  ) async {
    final control = FakeScreenControl();
    var enabled = true;
    late StateSetter setOuterState;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            setOuterState = setState;
            return FullscreenSwipeControls(
              enabled: enabled,
              control: control,
              child: const ColoredBox(color: Colors.black),
            );
          },
        ),
      ),
    );

    final gesture = await tester.startGesture(const Offset(150, 220));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(control.brightnessHistory, isNotEmpty);
    expect(control.brightness, greaterThan(0.5));
    expect(control.volumeHistory, isEmpty);

    setOuterState(() => enabled = false);
    await tester.pump();
    expect(control.resetCount, 1);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('right half vertical swipe adjusts volume', (tester) async {
    final control = FakeScreenControl();

    await tester.pumpWidget(
      _wrap(
        FullscreenSwipeControls(
          enabled: true,
          control: control,
          child: const ColoredBox(color: Colors.black),
        ),
      ),
    );

    final gesture = await tester.startGesture(const Offset(650, 220));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(control.volumeHistory, isNotEmpty);
    expect(control.volume, lessThan(0.5));
    expect(control.brightnessHistory, isEmpty);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('drags near top edge or while pinching are ignored', (
    tester,
  ) async {
    final control = FakeScreenControl();
    final pinching = ValueNotifier<bool>(false);

    await tester.pumpWidget(
      _wrap(
        FullscreenSwipeControls(
          enabled: true,
          pinching: pinching,
          control: control,
          child: const ColoredBox(color: Colors.black),
        ),
      ),
    );

    // Near top system bar edge (< 28 dp)
    final edgeGesture = await tester.startGesture(const Offset(150, 10));
    await tester.pump();
    await edgeGesture.moveBy(const Offset(0, 100));
    await tester.pump();
    await edgeGesture.up();
    await tester.pump();

    expect(control.brightnessHistory, isEmpty);

    // While pinching
    pinching.value = true;
    final pinchGesture = await tester.startGesture(const Offset(650, 200));
    await tester.pump();
    await pinchGesture.moveBy(const Offset(0, -100));
    await tester.pump();
    await pinchGesture.up();
    await tester.pump();

    expect(control.volumeHistory, isEmpty);
    pinching.dispose();
  });
}
