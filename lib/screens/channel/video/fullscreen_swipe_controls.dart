import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:onset/services/screen_control.dart';
import 'package:onset/theme.dart';
import 'package:onset/utils/context_extensions.dart';

enum _SwipeControlKind { brightness, volume }

/// Fullscreen vertical swipe controls over the video surface:
/// - Left half vertical drag adjusts reversible per-window screen brightness.
/// - Right half vertical drag adjusts media stream volume.
///
/// Drags starting near the top or bottom system-bar edge, or during a
/// two-finger pinch, are ignored so system gestures and pinch-to-fill keep
/// working cleanly.
class FullscreenSwipeControls extends StatefulWidget {
  const FullscreenSwipeControls({
    super.key,
    required this.enabled,
    required this.child,
    this.pinching,
    this.control = ScreenControl.instance,
  });

  final bool enabled;
  final Widget child;
  final ValueListenable<bool>? pinching;
  final ScreenControl control;

  @override
  State<FullscreenSwipeControls> createState() =>
      _FullscreenSwipeControlsState();
}

class _FullscreenSwipeControlsState extends State<FullscreenSwipeControls> {
  static const _edgeGuardDp = 28.0;
  static const _hudDismissDelay = Duration(milliseconds: 900);

  _SwipeControlKind? _activeKind;
  _SwipeControlKind? _hudKind;
  double _value = 0.5;
  double? _lastSentValue;
  double _pendingDelta = 0.0;
  bool _ready = false;
  bool _brightnessModified = false;
  int _dragToken = 0;
  Timer? _hideTimer;

  @override
  void didUpdateWidget(FullscreenSwipeControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      _cancelActiveDrag(hideImmediately: true);
      _restoreBrightnessIfNeeded();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _restoreBrightnessIfNeeded();
    super.dispose();
  }

  void _restoreBrightnessIfNeeded() {
    if (!_brightnessModified) return;
    _brightnessModified = false;
    unawaited(widget.control.resetBrightness());
  }

  void _cancelActiveDrag({bool hideImmediately = false}) {
    _dragToken++;
    _activeKind = null;
    _ready = false;
    _pendingDelta = 0.0;
    _lastSentValue = null;
    if (hideImmediately) {
      _hideTimer?.cancel();
      if (_hudKind != null && mounted) {
        setState(() => _hudKind = null);
      } else {
        _hudKind = null;
      }
    }
  }

  void _onVerticalDragStart(
    DragStartDetails details,
    BoxConstraints constraints,
  ) {
    if (!widget.enabled || (widget.pinching?.value ?? false)) return;
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    if (width <= 0 || height <= 0) return;

    final dy = details.localPosition.dy;
    if (dy < _edgeGuardDp || dy > height - _edgeGuardDp) return;

    final kind = details.localPosition.dx < width / 2
        ? _SwipeControlKind.brightness
        : _SwipeControlKind.volume;

    _hideTimer?.cancel();
    final token = ++_dragToken;
    _activeKind = kind;
    _ready = false;
    _pendingDelta = 0.0;
    _lastSentValue = null;

    unawaited(_loadInitialValue(kind, token));
  }

  Future<void> _loadInitialValue(_SwipeControlKind kind, int token) async {
    final initial = kind == _SwipeControlKind.brightness
        ? await widget.control.getBrightness()
        : await widget.control.getVolume();
    if (!mounted || token != _dragToken || _activeKind != kind) return;
    final next = (initial + _pendingDelta).clamp(0.0, 1.0);
    _pendingDelta = 0.0;
    _ready = true;
    setState(() {
      _hudKind = kind;
      _value = next;
    });
    _pushValue(kind, next, force: true);
  }

  void _onVerticalDragUpdate(
    DragUpdateDetails details,
    BoxConstraints constraints,
  ) {
    final kind = _activeKind;
    if (kind == null) return;
    if (!widget.enabled || (widget.pinching?.value ?? false)) {
      _cancelActiveDrag(hideImmediately: true);
      return;
    }

    final sensitivity = (constraints.maxHeight * 0.65).clamp(160.0, 320.0);
    final delta = -details.delta.dy / sensitivity;

    if (!_ready) {
      _pendingDelta += delta;
      return;
    }

    final next = (_value + delta).clamp(0.0, 1.0);
    if ((next - _value).abs() < 0.001) return;
    setState(() {
      _hudKind = kind;
      _value = next;
    });
    _pushValue(kind, next);
  }

  void _pushValue(
    _SwipeControlKind kind,
    double value, {
    bool force = false,
  }) {
    final last = _lastSentValue;
    final atBoundary = value <= 0.001 || value >= 0.999;
    if (!force && last != null && !atBoundary && (value - last).abs() < 0.01) {
      return;
    }
    _lastSentValue = value;
    if (kind == _SwipeControlKind.brightness) {
      _brightnessModified = true;
      unawaited(widget.control.setBrightness(value.clamp(0.01, 1.0)));
    } else {
      unawaited(widget.control.setVolume(value));
    }
  }

  void _onVerticalDragEnd([DragEndDetails? _]) {
    if (_activeKind == null) return;
    _activeKind = null;
    _ready = false;
    _pendingDelta = 0.0;
    _lastSentValue = null;
    _hideTimer?.cancel();
    _hideTimer = Timer(_hudDismissDelay, () {
      if (mounted) setState(() => _hudKind = null);
    });
  }

  IconData _iconFor(_SwipeControlKind kind, double value) {
    if (kind == _SwipeControlKind.brightness) {
      if (value < 0.34) return Icons.brightness_low_rounded;
      if (value < 0.67) return Icons.brightness_medium_rounded;
      return Icons.brightness_high_rounded;
    }
    if (value <= 0.005) return Icons.volume_off_rounded;
    if (value < 0.5) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final accent = context.onsetColors.accent;
    final hudKind = _hudKind;
    final percent = (_value * 100).round().clamp(0, 100);

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: (d) => _onVerticalDragStart(d, constraints),
            onVerticalDragUpdate: (d) => _onVerticalDragUpdate(d, constraints),
            onVerticalDragEnd: _onVerticalDragEnd,
            onVerticalDragCancel: _onVerticalDragEnd,
            child: widget.child,
          ),
          Positioned(
            top: 24,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: hudKind == null ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    child: hudKind == null
                        ? const SizedBox.shrink()
                        : Container(
                            width: 184,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xBD0A0A0A),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0x33FFFFFF),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _iconFor(hudKind, _value),
                                  size: 20,
                                  color: OnsetTokens.textPrimaryDark,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: _value,
                                      minHeight: 4,
                                      backgroundColor: const Color(0x3DFFFFFF),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        accent,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    '$percent%',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontFamily: OnsetTokens.bodyFamily,
                                      color: OnsetTokens.textPrimaryDark,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
