import 'package:material_ui/material_ui.dart';

import '../../domain/stats.dart';

typedef DayCount = ({DateTime day, int count});

/// GitHub-style heatmap: one column per week, one row per weekday.
class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({super.key, required this.data, required this.maxCount});
  final List<DayCount> data; // oldest first
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      final weeks = _weekColumns().length;
      const gap = 3.0;
      final cell = ((c.maxWidth - gap * (weeks - 1)) / weeks).clamp(6.0, 22.0);
      return SizedBox(
        height: cell * 7 + gap * 6,
        child: CustomPaint(
          size: Size(c.maxWidth, cell * 7 + gap * 6),
          painter: _HeatmapPainter(
            columns: _weekColumns(),
            maxCount: maxCount,
            cell: cell,
            gap: gap,
            empty: scheme.surfaceContainerHighest,
            full: scheme.primary,
          ),
        ),
      );
    });
  }

  /// Columns of 7 slots (Mon..Sun); null = outside the range.
  List<List<DayCount?>> _weekColumns() {
    if (data.isEmpty) return const [];
    final cols = <List<DayCount?>>[];
    var col = List<DayCount?>.filled(7, null);
    for (final d in data) {
      final row = d.day.weekday - 1;
      if (row == 0 && col.any((e) => e != null)) {
        cols.add(col);
        col = List<DayCount?>.filled(7, null);
      }
      col[row] = d;
    }
    cols.add(col);
    return cols;
  }
}

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter({
    required this.columns,
    required this.maxCount,
    required this.cell,
    required this.gap,
    required this.empty,
    required this.full,
  });
  final List<List<DayCount?>> columns;
  final int maxCount;
  final double cell, gap;
  final Color empty, full;

  @override
  void paint(Canvas canvas, Size size) {
    for (var x = 0; x < columns.length; x++) {
      for (var y = 0; y < 7; y++) {
        final d = columns[x][y];
        if (d == null) continue;
        final t = maxCount == 0 ? 0.0 : d.count / maxCount;
        final color = d.count == 0
            ? empty
            : Color.lerp(full.withValues(alpha: 0.35), full, t)!;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x * (cell + gap), y * (cell + gap), cell, cell),
            const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.columns != columns || old.maxCount != maxCount || old.full != full;
}

/// Bars for the last 7 days (completions per day).
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.data, required this.maxCount});
  final List<DayCount> data;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in data)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('${d.count}', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 4),
                Container(
                  height: maxCount == 0 ? 4 : 4 + 60 * d.count / maxCount,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: d.count == 0 ? scheme.surfaceContainerHighest : scheme.primary,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                const SizedBox(height: 4),
                Text(labels[d.day.weekday - 1],
                    style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
        ],
      ),
    );
  }
}

int maxOf(List<DayCount> d) =>
    d.fold(0, (m, e) => e.count > m ? e.count : m);

List<DayCount> countsFor(Iterable<Set<String>> byHabit, DateTime today, int days) =>
    dailyCompletionCounts(completedByHabit: byHabit, today: today, days: days);
