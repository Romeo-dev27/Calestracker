import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../program/domain/program.dart';
import '../../../today/domain/day_log.dart';
import '../../domain/stats.dart';

/// Géométrie de la grille : 7 lignes (lun..dim), une colonne par semaine.
class HeatmapGrid {
  HeatmapGrid(this.year)
    : first = DateTime(year, 1, 1),
      dayCount = DateTime(
        year + 1,
        1,
        1,
      ).difference(DateTime(year, 1, 1)).inDays;

  static const double cell = 14;
  static const double gap = 3;
  static const double step = cell + gap;
  static const double top = 18; // place pour les noms de mois

  final int year;
  final DateTime first;
  final int dayCount;

  int get offset => first.weekday - 1;
  int get columns => (offset + dayCount - 1) ~/ 7 + 1;
  double get width => columns * step;
  double get height => top + 7 * step;

  Offset originOf(int index) {
    final pos = offset + index;
    return Offset((pos ~/ 7) * step, top + (pos % 7) * step);
  }

  /// Index du jour (0 = 1er janvier) sous le point, ou null.
  int? indexAt(Offset p) {
    if (p.dx < 0 || p.dy < top) return null;
    final col = p.dx ~/ step;
    final row = (p.dy - top) ~/ step;
    if (row > 6 || col >= columns) return null;
    final index = col * 7 + row - offset;
    return index >= 0 && index < dayCount ? index : null;
  }

  DateTime dateOf(int index) => DateTime(year, 1, 1 + index);
}

/// Niveau de couleur 0..4 d'un jour.
int heatLevel(DayLog? log, Program p) {
  if (log == null) return 0;
  if (isValidated(log, p)) return 4;
  final ratio = log.progress(p);
  if (ratio <= 0) return 0;
  return (1 + (ratio * 3).floor()).clamp(1, 3);
}

/// Calendrier façon GitHub Contributions, dessiné à la main.
/// Survol (desktop) : infobulle élégante ; toucher : sélection du jour.
class Heatmap extends StatefulWidget {
  const Heatmap({
    super.key,
    required this.grid,
    required this.days,
    required this.program,
    required this.today,
    required this.selected,
    required this.onSelect,
  });

  final HeatmapGrid grid;
  final Map<String, DayLog> days;
  final Program program;
  final DateTime today;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  @override
  State<Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<Heatmap> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final g = widget.grid;
    final p = context.pal;
    final hover = _hover;
    return MouseRegion(
      onHover: (e) {
        final i = g.indexAt(e.localPosition);
        if (i != _hover) setState(() => _hover = i);
      },
      onExit: (_) => setState(() => _hover = null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final i = g.indexAt(d.localPosition);
          if (i != null) widget.onSelect(g.dateOf(i));
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size(g.width, g.height),
              painter: _HeatmapPainter(
                g,
                widget.days,
                widget.program,
                widget.today,
                widget.selected,
                p,
              ),
            ),
            if (hover != null) _tooltip(g, hover, p),
          ],
        ),
      ),
    );
  }

  Widget _tooltip(HeatmapGrid g, int i, AppPalette p) {
    final date = g.dateOf(i);
    final log = widget.days[dayKey(date)];
    final pct = log == null ? 0 : (log.progress(widget.program) * 100).round();
    final o = g.originOf(i);
    return Positioned(
      left: (o.dx - 40).clamp(0.0, g.width - 110),
      top: o.dy - 40,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: p.surfaceHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), blurRadius: 12),
            ],
          ),
          child: Text(
            '${frDate(date)} · $pct %',
            style: TextStyle(
              color: p.text,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: tabular,
            ),
          ),
        ),
      ),
    );
  }
}

/// Légende « Moins … Plus ».
class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('Moins', style: TextStyle(color: p.muted, fontSize: 11)),
        const SizedBox(width: 6),
        for (var l = 0; l <= 4; l++)
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: _heatColor(p, l),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 6),
        Text('Plus', style: TextStyle(color: p.muted, fontSize: 11)),
      ],
    );
  }
}

const _alphas = [0.0, 0.3, 0.5, 0.75, 1.0];

Color _heatColor(AppPalette p, int level) =>
    level == 0 ? p.surfaceHigh : p.accent.withValues(alpha: _alphas[level]);

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter(
    this.grid,
    this.days,
    this.program,
    this.today,
    this.selected,
    this.pal,
  );

  final HeatmapGrid grid;
  final Map<String, DayLog> days;
  final Program program;
  final DateTime today;
  final DateTime? selected;
  final AppPalette pal;

  @override
  void paint(Canvas canvas, Size size) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final fill = Paint();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    var lastMonth = 0;
    for (var i = 0; i < grid.dayCount; i++) {
      final date = grid.dateOf(i);
      final o = grid.originOf(i);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(o.dx, o.dy, HeatmapGrid.cell, HeatmapGrid.cell),
        const Radius.circular(4),
      );
      final future = date.isAfter(todayDate);
      final level = future ? 0 : heatLevel(days[dayKey(date)], program);
      fill.color = future
          ? pal.surfaceHigh.withValues(alpha: 0.45)
          : _heatColor(pal, level);
      canvas.drawRRect(rect, fill);
      if (date == todayDate) {
        stroke.color = pal.muted;
        canvas.drawRRect(rect, stroke);
      }
      if (selected == date) {
        stroke.color = pal.text;
        canvas.drawRRect(rect.inflate(1), stroke);
      }
      if (date.month != lastMonth && (date.day <= 7)) {
        lastMonth = date.month;
        final tp = TextPainter(
          text: TextSpan(
            text: frMonthShort(date.month),
            style: TextStyle(color: pal.muted, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(o.dx, 0));
      }
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.days != days ||
      old.selected != selected ||
      old.today != today ||
      old.program != program ||
      old.pal != pal;
}
