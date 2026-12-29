import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class Warm {
  static const Color bg = Color(0xFFFFF8F1);
  static const Color surface = Color(0xFFFFFDFA);
  static const Color ink = Color(0xFF462F29);
  static const Color muted = Color(0xFF866B60);
  static const Color novelAuthor = Color(0xFF946952);
  static const Color accent = Color(0xFFB44D32);
  static const Color onTint = Color(0xFFA8462D);
  static const Color tint = Color(0xFFFCE5D7);
  static const Color line = Color(0xFFEFDFD2);
  static const Color danger = Color(0xFFB73834);

  static const double page = 20;
  static const double inset = 16;
  static const cardShape = RoundedRectangleBorder(
    side: BorderSide(color: Color(0xFFDDBDA5), width: 1),
    borderRadius: BorderRadius.all(Radius.circular(18)),
  );
}

ThemeData archiveTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: Warm.accent,
    primary: Warm.accent,
    onPrimary: Warm.surface,
    primaryContainer: Warm.tint,
    onPrimaryContainer: Warm.accent,
    secondary: Warm.accent,
    secondaryContainer: Warm.tint,
    onSecondaryContainer: Warm.accent,
    surface: Warm.surface,
    surfaceContainerLow: Warm.bg,
    surfaceContainer: const Color(0xFFFCF0E5),
    surfaceContainerHigh: const Color(0xFFF9E9DD),
    surfaceContainerHighest: const Color(0xFFF5E6DB),
    onSurface: Warm.ink,
    onSurfaceVariant: Warm.muted,
    outline: Warm.muted,
    outlineVariant: Warm.line,
    error: Warm.danger,
  );
  final base = ThemeData(colorScheme: colors, useMaterial3: true);
  const corners = BorderRadius.all(Radius.circular(14));
  const controlShape = RoundedRectangleBorder(borderRadius: corners);
  const outline = OutlineInputBorder(
    borderSide: BorderSide(color: Warm.line),
    borderRadius: corners,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Warm.bg,
    textTheme: base.textTheme.apply(
      displayColor: Warm.ink,
      bodyColor: Warm.ink,
    ),
    appBarTheme: const AppBarThemeData(
      centerTitle: false,
      titleSpacing: 4,
      leadingWidth: 56,
      actionsPadding: EdgeInsets.only(right: 8),
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Warm.bg,
      foregroundColor: Warm.ink,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: 'sans-serif',
        fontWeight: FontWeight.w700,
        fontSize: 20,
        color: Warm.ink,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Warm.line,
      thickness: 1,
      space: 1,
    ),
    cardTheme: const CardThemeData(
      color: Warm.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Warm.line),
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Warm.surface,
      contentPadding: const EdgeInsets.all(Warm.inset),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: Warm.accent, width: 1.5),
      ),
      hintStyle: const TextStyle(
        color: Warm.muted,
        fontWeight: FontWeight.w400,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: controlShape,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Warm.ink,
      contentTextStyle: TextStyle(color: Warm.surface, fontSize: 15),
      behavior: SnackBarBehavior.floating,
      shape: controlShape,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Warm.surface),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Warm.bg,
      modalBackgroundColor: Warm.bg,
    ),
  );
}

class ArchivePill extends StatelessWidget {
  const ArchivePill(
    this.text, {
    super.key,
    this.active = false,
    this.compact = false,
  });
  final String text;
  final bool active;
  final bool compact;
  static const _compactPadding = EdgeInsets.symmetric(
    horizontal: 7,
    vertical: 3,
  );

  static TextStyle _style({required bool compact, bool active = false}) =>
      TextStyle(
        fontSize: compact ? 11 : 12,
        height: 1.35,
        color: active ? Warm.onTint : const Color(0xFF785443),
        fontWeight: FontWeight.normal,
      );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: active ? Warm.tint : const Color(0xFFF5E9DF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: compact
          ? _compactPadding
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        text,
        style: _style(compact: compact, active: active),
        maxLines: compact ? 1 : null,
        overflow: compact ? TextOverflow.ellipsis : null,
      ),
    ),
  );
}

class TagList extends StatelessWidget {
  const TagList(this.tags, {super.key, this.compact = false});
  final List<String> tags;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    if (compact) return LayoutBuilder(builder: _compactTags);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final tag in tags) ArchivePill(tag)],
    );
  }

  Widget _compactTags(BuildContext context, BoxConstraints bounds) {
    const gap = 4.0;
    var style = DefaultTextStyle.of(context).style
        .merge(ArchivePill._style(compact: true));
    if (MediaQuery.boldTextOf(context)) {
      style = style.copyWith(fontWeight: FontWeight.bold);
    }
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    );
    final visible = <Widget>[];
    var lines = 1;
    var used = 0.0;
    for (final tag in tags) {
      painter.text = TextSpan(text: tag, style: style);
      painter.layout();
      // 按同一宽度测量和排版，整枚保留标签，避免第四行露出一部分。
      final width =
          (painter.width.ceilToDouble() +
                  ArchivePill._compactPadding.horizontal)
              .clamp(0.0, bounds.maxWidth);
      if (used + width > bounds.maxWidth) {
        if (++lines > 3) break;
        used = 0;
      }
      visible.add(
        SizedBox(width: width, child: ArchivePill(tag, compact: true)),
      );
      used += width + gap;
    }
    painter.dispose();
    return Wrap(spacing: gap, runSpacing: gap, children: visible);
  }
}
