import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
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
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => _slide.stop(),
          onHorizontalDragUpdate: (event) {
            final prev = _slide.value;
            _slide.value = (prev - event.delta.dx / context.size!.width).clamp(
              0,
              1,
            );
            if (prev < _threshold && _slide.value >= _threshold) {
              HapticFeedback.selectionClick();
            }
          },
          onHorizontalDragEnd: (_) => _release(),
          onHorizontalDragCancel: () => _slide.reverse(),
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
