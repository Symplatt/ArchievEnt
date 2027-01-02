import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

// 普通横拖识别器只看横向位移，斜划时可能先于列表赢得手势竞争。
// 越过触摸容差后只允许明显向左的轨迹，中途转为纵滑也会取消整次删除。
class _DeleteDrag extends HorizontalDragGestureRecognizer {
  _DeleteDrag() {
    onlyAcceptDragOnThreshold = true;
    dragStartBehavior = DragStartBehavior.down;
  }

  Offset? _origin;
  bool cancelled = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    cancelled = _origin != null;
    _origin ??= event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) cancelled = true;
    if (event is PointerMoveEvent && !cancelled) {
      final delta = event.position - _origin!;
      final slop = computeHitSlop(event.kind, gestureSettings);
      if (delta.distance > slop && -delta.dx < 2 * delta.dy.abs()) {
        cancelled = true;
      }
    }
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind kind,
    double? slop,
  ) => !cancelled && super.hasSufficientGlobalDistanceToAccept(kind, slop);

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _origin = null;
  }
}

// 以松手时的距离判定，不让快速短划直接删除。右滑回来即可取消。
class SwipeDelete extends StatefulWidget {
  const SwipeDelete({
    super.key,
    required this.onDelete,
    required this.child,
    this.radius = 0,
  });
  final Future<void> Function() onDelete;
  final Widget child;
  final double radius;
  @override
  State<SwipeDelete> createState() => _SwipeDeleteState();
}

class _SwipeDeleteState extends State<SwipeDelete>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  static const _threshold = .43;
  bool _busy = false;

  void _configureDrag(_DeleteDrag drag) {
    drag
      ..gestureSettings = MediaQuery.gestureSettingsOf(context)
      ..onStart = (_) {
        _slide.value = 0;
      }
      ..onUpdate = (event) {
        if (drag.cancelled) {
          if (!_slide.isAnimating) unawaited(_slide.reverse());
          return;
        }
        final prev = _slide.value;
        _slide.value = (prev - event.delta.dx / context.size!.width).clamp(
          0,
          1,
        );
        if (prev < _threshold && _slide.value >= _threshold) {
          HapticFeedback.selectionClick();
        }
      }
      ..onEnd = (_) {
        if (drag.cancelled) {
          unawaited(_slide.reverse());
        } else {
          unawaited(_release());
        }
      }
      ..onCancel = () => _slide.reverse();
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  Future<void> _release() async {
    if (_busy) return;
    if (_slide.value < _threshold) {
      unawaited(_slide.reverse());
      return;
    }
    setState(() => _busy = true);
    unawaited(_slide.forward());
    try {
      await widget.onDelete();
    } catch (_) {
      if (!mounted) return;
      unawaited(_slide.reverse());
      setState(() => _busy = false);
      notice(context, '删除失败，原记录已保留');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: AbsorbPointer(
        absorbing: _busy,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _DeleteDrag: GestureRecognizerFactoryWithHandlers<_DeleteDrag>(
              _DeleteDrag.new,
              _configureDrag,
            ),
          },
          child: AnimatedBuilder(
            animation: _slide,
            child: widget.child,
            builder: (context, child) => Stack(
              children: [
                if (_slide.value > 0)
                  Positioned.fill(
                    child: ColoredBox(
                      color: _slide.value >= _threshold
                          ? Warm.danger
                          : const Color(0xFFD98873),
                      child: const Padding(
                        padding: EdgeInsets.only(right: 20),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.white,
                            semanticLabel: '删除',
                          ),
                        ),
                      ),
                    ),
                  ),
                FractionalTranslation(
                  translation: Offset(-_slide.value, 0),
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
