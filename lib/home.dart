import 'dart:math' show pi;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'model.dart';
import 'store.dart';
import 'theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.onCategory,
    required this.onEntry,
    required this.onSettings,
  });

  final ArchiveStore store;
  final ValueChanged<Kind> onCategory;
  final ValueChanged<Entry> onEntry;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Warm.page),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final compact = bounds.maxHeight < 700;
                final gap = compact ? 8.0 : 12.0;
                final tileHeight = (bounds.maxHeight * .142).clamp(72.0, 118.0);
                final rows = categoryRows;
                return ListenableBuilder(
                  listenable: store,
                  builder: (context, _) {
                    final ongoing = store.ongoing;
                    return CustomScrollView(
                      slivers: [
                        SliverList.list(
                          children: [
                            SizedBox(height: compact ? 4 : 10),
                            _Header(onSettings: onSettings),
                            SizedBox(height: compact ? 10 : 22),
                            const _Heading('分类浏览'),
                            for (final row in rows) ...[
                              SizedBox(height: gap),
                              // 预留空列，成组的分类换行时仍与上行对齐。
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (
                                      int slot = 0;
                                      slot < categoryColumns;
                                      slot++
                                    ) ...[
                                      if (slot != 0) const SizedBox(width: 12),
                                      Expanded(
                                        child: slot >= row.length
                                            ? const SizedBox.shrink()
                                            : _Category(
                                                kind: row[slot],
                                                height: tileHeight,
                                                onTap: () =>
                                                    onCategory(row[slot]),
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(height: compact ? 20 : 32),
                            const _Heading('正在进行'),
                            SizedBox(height: gap),
                            if (ongoing.isEmpty)
                              _EmptyProgress(
                                height: (bounds.maxHeight * .24).clamp(
                                  116.0,
                                  212.0,
                                ),
                              ),
                          ],
                        ),
                        SliverList.separated(
                          itemCount: ongoing.length,
                          itemBuilder: (context, i) => _InProgress(
                            entry: ongoing[i],
                            compact: compact,
                            onTap: () => onEntry(ongoing[i]),
                          ),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CustomPaint(size: Size.square(36), painter: _Mark()),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'ArchievEnt',
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.3),
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 27,
              fontWeight: FontWeight.w700,
              letterSpacing: -.8,
              color: Warm.ink,
            ),
          ),
        ),
        IconButton(
          style: IconButton.styleFrom(
            foregroundColor: Warm.ink,
            minimumSize: const Size.square(48),
            backgroundColor: Warm.surface,
            side: const BorderSide(color: Warm.line),
          ),
          onPressed: onSettings,
          tooltip: '设置',
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: Warm.ink,
        fontWeight: FontWeight.w700,
        fontSize: 19,
        height: 1.4,
      ),
    );
  }
}

class _Category extends StatelessWidget {
  const _Category({
    required this.kind,
    required this.height,
    required this.onTap,
  });

  final Kind kind;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final compact = height < 94;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: compact ? 6 : 10,
              horizontal: 4,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                categoryGlyph(kind, (height * .44).clamp(36.0, 50.0)),
                SizedBox(height: compact ? 4 : 8),
                Text(
                  kind.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InProgress extends StatelessWidget {
  const _InProgress({
    required this.entry,
    required this.onTap,
    required this.compact,
  });

  final Entry entry;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Warm.inset,
            vertical: compact ? 10 : Warm.inset,
          ),
          child: Row(
            children: [
              categoryGlyph(entry.kind, 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        entry.kind.label,
                        if (entry.author.isNotEmpty) entry.author,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Warm.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: Warm.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyProgress extends StatelessWidget {
  const _EmptyProgress({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.all(Warm.inset),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: Size(height * .86, height * .46),
                painter: const _Shelf(),
              ),
              const SizedBox(height: 12),
              const Text(
                '设为「在看」的作品会显示在这里',
                textAlign: TextAlign.center,
                style: TextStyle(color: Warm.muted, fontSize: 14, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget categoryGlyph(Kind kind, double size) =>
    CustomPaint(size: Size.square(size), painter: _CategoryArt(kind));

const _coral = Color(0xFFDE6845);
const _rust = Color(0xFFAF492F);
const _peach = Color(0xFFF8AC76);
const _honey = Color(0xFFF6BD5B);
const _wheat = Color(0xFFFFDC9D);
const _cream = Color(0xFFFFF5DF);
const _cocoa = Color(0xFF784537);

class _Mark extends CustomPainter {
  const _Mark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 80, size.height / 80);
    canvas.translate(-14, -14);
    final art = _Art(canvas);
    art.rect(14, 14, 80, 80, 22, const Color(0xFFC25435));
    art.path(
      Path()
        ..moveTo(26, 38)
        ..quadraticBezierTo(26, 33, 31, 33)
        ..lineTo(45, 33)
        ..quadraticBezierTo(47, 33, 49, 35)
        ..lineTo(54, 40)
        ..lineTo(77, 40)
        ..quadraticBezierTo(82, 40, 82, 45)
        ..lineTo(82, 60)
        ..lineTo(26, 60),
      _peach,
    );
    art.path(
      Path()
        ..moveTo(32, 42)
        ..lineTo(69, 31)
        ..quadraticBezierTo(73, 30, 74, 34)
        ..lineTo(79, 57)
        ..lineTo(37, 67),
      _wheat,
    );
    art.rect(26, 46, 56, 30, 5, _cream);
    art.path(
      Path()
        ..moveTo(60, 46)
        ..lineTo(72, 46)
        ..lineTo(72, 64)
        ..lineTo(66, 60)
        ..lineTo(60, 64),
      _coral,
    );
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

class _CategoryArt extends CustomPainter {
  const _CategoryArt(this.kind);

  final Kind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    final a = _Art(canvas);
    switch (kind) {
      case Kind.anime:
        a.rect(5, 16, 38, 26, 5, _rust);
        a.rect(5, 14, 38, 26, 5, _coral);
        a.rect(5, 15, 38, 7, 2, _cocoa);
        a.rotated(6, 16, -.23, () {
          a.rect(5, 8, 37, 7, 2, _cocoa);
          for (final x in [10.0, 22.0, 34.0]) {
            a.polygon([x, 8, x + 5, 8, x + 1, 15, x - 4, 15], _cream);
          }
        });
        for (final x in [10.0, 22.0, 34.0]) {
          a.polygon([x - 4, 15, x + 1, 15, x + 5, 22, x, 22], _cream);
        }
        a.polygon([20, 25, 30, 31, 20, 37], _cream);
      case Kind.comic:
        a.rect(14, 17, 31, 22, 10, _honey);
        a.polygon([31, 38, 41, 44, 39, 35], _honey);
        a.rect(3, 6, 34, 26, 12, _rust);
        a.rect(3, 5, 34, 25, 12, _coral);
        a.polygon([10, 26, 7, 37, 21, 28], _coral);
        for (final x in [12.0, 20.0, 28.0]) {
          a.dot(x, 18, 2.3, _cream);
        }
      case Kind.novel:
        a.rect(3, 12, 42, 29, 4, _rust);
        a.rect(3, 10, 42, 29, 4, _coral);
        a.path(
          Path()
            ..moveTo(24, 38)
            ..quadraticBezierTo(16, 33, 6, 35)
            ..lineTo(6, 8)
            ..quadraticBezierTo(16, 6, 24, 11),
          _wheat,
        );
        a.path(
          Path()
            ..moveTo(24, 38)
            ..quadraticBezierTo(31, 33, 42, 35)
            ..lineTo(42, 8)
            ..quadraticBezierTo(33, 6, 24, 11),
          _honey,
        );
        a.polygon([31, 7, 37, 6, 37, 22, 34, 19, 31, 22], _coral);
        a.line(11, 16, 19, 17.5, _peach);
        a.line(11, 22, 19, 23.5, _peach);
        a.line(11, 28, 16, 29, _peach);
      case Kind.fanfic:
        a.rotated(19, 24, -.1, () {
          a.rect(6, 6, 28, 37, 4, _peach);
          a.rect(6, 4, 28, 37, 4, _wheat);
          for (final y in [14.0, 21.0, 28.0]) {
            a.line(12, y, y == 14 ? 25 : 20, y, _coral);
          }
        });
        a.rotated(35, 22, .6, () {
          a.rect(30, 5, 10, 30, 4, _coral);
          a.rect(30, 10, 10, 3, 0, _rust);
          a.rect(30, 29, 10, 4, 0, _cocoa);
          a.polygon([30, 33, 40, 33, 35, 43], _honey);
          a.polygon([33, 39, 37, 39, 35, 43], _cocoa);
        });
      case Kind.fanart:
        a.rotated(22, 22, -.21, () => a.rect(5, 6, 33, 32, 4, _honey));
        a.rotated(26, 26, .09, () {
          a.rect(9, 10, 34, 32, 4, _rust);
          a.rect(9, 9, 34, 31, 4, _coral);
          a.rect(12, 12, 28, 25, 3, _wheat);
          a.dot(32, 19, 4, _honey);
          a.polygon([12, 30, 21, 19, 33, 34, 12, 34], _peach);
          a.polygon([22, 34, 32, 24, 40, 30, 40, 35, 12, 35, 12, 34], _coral);
          a.rect(10, 34, 32, 3, 1, _coral);
        });
      case Kind.artist:
        a.path(
          Path()
            ..moveTo(4, 26)
            ..cubicTo(4, 11, 21, 0, 34, 9)
            ..cubicTo(42, 14, 39, 22, 33, 24)
            ..cubicTo(24, 26, 29, 33, 26, 39)
            ..cubicTo(21, 47, 4, 40, 4, 26),
          _honey,
        );
        a.dot(12, 29, 3.3, _rust);
        a.dot(13, 19, 3.3, _cream);
        a.dot(21, 13, 3.3, _coral);
        a.dot(30, 15, 3.3, _cocoa);
        a.dot(21, 33, 3, Warm.surface);
        a.rotated(36, 28, .41, () {
          a.rect(33, 5, 6, 27, 3, _coral);
          a.rect(32, 26, 8, 5, 1, _wheat);
          a.path(
            Path()
              ..moveTo(33, 31)
              ..lineTo(39, 31)
              ..cubicTo(44, 39, 38, 43, 30, 44)
              ..cubicTo(34, 40, 28, 38, 33, 31),
            _cocoa,
          );
        });
      case Kind.game:
        a.line(24, 10, 24, 15, _cocoa, width: 3);
        a.rect(19, 7, 10, 4, 2, _honey);
        final controller = Path()
          ..moveTo(15, 12)
          ..lineTo(33, 12)
          ..quadraticBezierTo(40, 12, 42, 21)
          ..lineTo(45, 32)
          ..cubicTo(47, 43, 38, 44, 33, 36)
          ..lineTo(30, 32)
          ..lineTo(18, 32)
          ..lineTo(15, 36)
          ..cubicTo(10, 44, 1, 43, 3, 32)
          ..lineTo(6, 21)
          ..quadraticBezierTo(8, 12, 15, 12);
        a.path(controller.shift(const Offset(0, 1.5)), _rust);
        a.path(controller, _coral);
        a.rect(12, 17, 4, 12, 1, _cream);
        a.rect(8, 21, 12, 4, 1, _cream);
        a.dot(31, 25, 2.6, _honey);
        a.dot(37, 20, 2.6, _cream);
      case Kind.collection:
        a.polygon([4, 15, 17, 10, 17, 37, 4, 42], _honey);
        a.polygon([17, 10, 31, 15, 31, 42, 17, 37], _wheat);
        a.polygon([31, 15, 44, 10, 44, 37, 31, 42], _peach);
        a.dot(10, 32, 3, _rust);
        a.line(14, 29, 17, 26, _rust);
        a.line(21, 26, 24, 29, _rust);
        a.line(28, 29, 30, 27, _rust);
        a.path(
          Path()
            ..moveTo(34, 25)
            ..cubicTo(31, 22, 25, 15, 25, 11)
            ..arcToPoint(const Offset(43, 11), radius: const Radius.circular(9))
            ..cubicTo(43, 15, 37, 22, 34, 25),
          _coral,
        );
        a.dot(34, 11, 3.5, _cream);
      case Kind.movie:
        a.rect(19, 36, 26, 6, 1, _cocoa);
        for (final x in [30.0, 35.0, 40.0]) {
          a.rect(x, 38, 3, 2, .5, _wheat);
        }
        a.dot(22, 24, 18, _rust);
        a.dot(22, 22, 18, _coral);
        a.dot(22, 22, 3, _honey);
        for (var i = 0; i < 5; i++) {
          a.rotated(22, 22, i * 2 * pi / 5, () => a.dot(22, 12, 4.4, _cream));
        }
    }
  }

  @override
  bool shouldRepaint(_CategoryArt oldDelegate) => oldDelegate.kind != kind;
}

class _Shelf extends CustomPainter {
  const _Shelf();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 172, size.height / 92);
    final a = _Art(canvas);
    a.dot(86, 48, 43, const Color(0xFFFFF1DE));
    a.rect(12, 82, 148, 3, 1.5, _wheat);
    a.rect(6, 82, 3, 3, 1.5, _wheat);
    a.rect(163, 82, 3, 3, 1.5, _wheat);
    a.rect(42, 26, 17, 56, 4, _peach);
    a.rect(42, 32, 17, 3, 0, _cream);
    a.rect(42, 73, 17, 3, 0, _cream);
    a.rect(59, 15, 21, 67, 4, _coral);
    a.rect(65, 25, 9, 24, 2, _cream);
    a.line(69.5, 30, 69.5, 43, _peach);
    a.rect(59, 70, 21, 4, 0, _rust);
    a.rect(80, 23, 13, 59, 3, _honey);
    a.rect(80, 31, 13, 3, 0, _cream);
    a.rect(80, 37, 13, 3, 0, _cream);
    a.rotated(120, 81, -.34, () {
      a.rect(112, 18, 18, 63, 4, _rust);
      a.rect(112, 23, 18, 3, 0, _peach);
      a.rect(112, 71, 18, 3, 0, _peach);
      a.dot(121, 36, 3.5, _wheat);
    });
    a.star(25, 48, 8, _honey);
    a.star(130, 15, 7, _peach);
    a.star(145, 32, 4, _honey);
    a.dot(37, 15, 2.5, _wheat);
    a.dot(145, 66, 2.5, _wheat);
  }

  @override
  bool shouldRepaint(_Shelf oldDelegate) => false;
}

// 图形在各自的逻辑画布上绘制，首页和「正在进行」共用同一套分类图。
class _Art {
  _Art(this.canvas);
  final Canvas canvas;
  final Paint _fill = Paint();
  final Paint _stroke = Paint()..strokeCap = StrokeCap.round;

  void rect(
    double x,
    double y,
    double w,
    double h,
    double radius,
    Color color,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      _fill..color = color,
    );
  }

  void line(
    double x,
    double y,
    double endX,
    double endY,
    Color color, {
    double width = 2,
  }) {
    canvas.drawLine(
      Offset(x, y),
      Offset(endX, endY),
      _stroke
        ..color = color
        ..strokeWidth = width,
    );
  }

  void dot(double x, double y, double radius, Color color) =>
      canvas.drawCircle(Offset(x, y), radius, _fill..color = color);

  void path(Path shape, Color color) =>
      canvas.drawPath(shape, _fill..color = color);

  void polygon(List<double> points, Color color) {
    final shape = Path()..moveTo(points[0], points[1]);
    for (int i = 2; i < points.length; i += 2) {
      shape.lineTo(points[i], points[i + 1]);
    }
    path(shape..close(), color);
  }

  void star(double x, double y, double r, Color color) {
    final t = r / 4;
    polygon([
      x,
      y - r,
      x + t,
      y - t,
      x + r,
      y,
      x + t,
      y + t,
      x,
      y + r,
      x - t,
      y + t,
      x - r,
      y,
      x - t,
      y - t,
    ], color);
  }

  void rotated(double x, double y, double angle, VoidCallback draw) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    canvas.translate(-x, -y);
    draw();
    canvas.restore();
  }
}
