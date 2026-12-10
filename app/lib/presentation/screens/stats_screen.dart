import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import '../widgets/activity_charts.dart';
import '../../domain/models.dart';
import '../../domain/mood.dart';
import '../../domain/stats.dart' show dateKey;

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _days = 7;
  bool _year = false;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(summariesProvider).value ?? const [];
    final rates = [for (final s in items) s.rate(_days)].whereType<double>().toList();
    final overall = rates.isEmpty ? null : rates.reduce((a, b) => a + b) / rates.length;
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final today = items.isEmpty ? DateTime.now() : items.first.today;
    final byHabit = [for (final s in items) s.completedDays];
    final week = countsFor(byHabit, today, 7);
    final heat = countsFor(byHabit, today, _year ? 364 : 84);

    return Scaffold(
      appBar: AppBar(title: Text(l.stats)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 7, label: Text(l.last7Days)),
            ButtonSegment(value: 30, label: Text(l.last30Days)),
          ],
          selected: {_days},
          onSelectionChanged: (s) => setState(() => _days = s.first),
        ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(22),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.primary,
                Color.lerp(scheme.primary, scheme.tertiary, 0.65)!
              ],
            ),
          ),
          child: Row(children: [
            Text(overall == null ? '–' : '${(overall * 100).round()}%',
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: scheme.onPrimary)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(l.overallCompletion(_days),
                  style: TextStyle(
                      color: scheme.onPrimary.withValues(alpha: 0.9),
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const _InsightsCard(),
        if (items.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.thisWeek,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                WeekBars(data: week, maxCount: maxOf(week)),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(_year ? 'Last year' : l.last12Weeks,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                        visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: false, label: Text('12 wk')),
                      ButtonSegment(value: true, label: Text('1 yr')),
                    ],
                    selected: {_year},
                    onSelectionChanged: (v) => setState(() => _year = v.first),
                  ),
                ]),
                const SizedBox(height: 12),
                ActivityHeatmap(data: heat, maxCount: maxOf(heat)),
              ]),
            ),
          ),
          if (items.any((s) => s.habit.kind == HabitKind.duration)) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Study time (last 14 days)',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                      '${ref.watch(studyMinutesProvider).fold<int>(0, (a, e) => a + e.minutes)} minutes in total',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 12),
                  WeekBars(
                    data: [
                      for (final e in ref.watch(studyMinutesProvider))
                        (day: e.day, count: e.minutes)
                    ],
                    maxCount: maxOf([
                      for (final e in ref.watch(studyMinutesProvider))
                        (day: e.day, count: e.minutes)
                    ]),
                  ),
                ]),
              ),
            ),
          ],
          if (ref.watch(moodByDateProvider).isNotEmpty) ...[
            const SizedBox(height: 10),
            _MoodStats(
                mood: ref.watch(moodByDateProvider),
                insight: ref.watch(moodInsightProvider)),
          ],
          if (ref.watch(minutesBySubjectProvider).isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.studyBySubject,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  for (final e in ref.watch(minutesBySubjectProvider)) ...[
                    Row(children: [
                      Expanded(child: Text(e.category)),
                      Text(l.minutesShort(e.minutes)),
                    ]),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: e.minutes /
                            ref.watch(minutesBySubjectProvider).first.minutes,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ]),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.milestones,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in ref.watch(milestonesProvider))
                    Tooltip(
                      message: m.description,
                      child: Chip(
                        avatar: Icon(
                            m.earned
                                ? Icons.emoji_events_rounded
                                : Icons.lock_outline,
                            size: 18,
                            color: m.earned ? Colors.amber : scheme.outline),
                        label: Text(m.title,
                            style: TextStyle(
                                color: m.earned ? null : scheme.outline)),
                      ),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(
                    l.milestonesEarned(
                        ref.watch(milestonesProvider).where((m) => m.earned).length,
                        ref.watch(milestonesProvider).length),
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (items.isEmpty)
          Padding(
              padding: const EdgeInsets.all(32),
              child: Column(children: [
                IconTile(
                    icon: Icons.insights_rounded, color: scheme.primary, size: 72),
                const SizedBox(height: 16),
                Text(l.addHabitForStats, textAlign: TextAlign.center),
              ])),
        for (final s in items) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconTile(
                      emoji: s.habit.icon,
                      letter: s.habit.name.isEmpty
                          ? '?'
                          : s.habit.name.characters.first.toUpperCase(),
                      color: habitColor(s.habit.color),
                      size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(s.habit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  Text(
                      s.rate(_days) == null ? '–' : '${(s.rate(_days)! * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: habitColor(s.habit.color),
                          fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: s.rate(_days) ?? 0,
                    color: habitColor(s.habit.color),
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(s.rate(_days) == null
                      ? l.noScheduledDays
                      : l.percentCompleted((s.rate(_days)! * 100).round())),
                  Text('🔥 ${s.streak} now · ${s.longest} best (${s.streakUnit}s)'),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}


class _MoodStats extends StatelessWidget {
  const _MoodStats({required this.mood, required this.insight});
  final Map<String, int> mood;
  final MoodInsight? insight;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = [
      for (var i = 13; i >= 0; i--)
        dateKey(DateTime(today.year, today.month, today.day - i))
    ];
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final i = insight;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.moodLast14, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 70,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final d in days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      label: '$d: ${mood[d] ?? "-"}',
                      child: Container(
                        height: mood[d] == null ? 4 : 12.0 * mood[d]!,
                        decoration: BoxDecoration(
                          color: mood[d] == null
                              ? scheme.surfaceContainerHighest
                              : scheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (i != null) ...[
            const SizedBox(height: 12),
            Text(
              i.difference > 0.3
                  ? 'You feel better on days you do most of your habits (${i.avgOnActiveDays.toStringAsFixed(1)} vs ${i.avgOnQuietDays.toStringAsFixed(1)}).'
                  : i.difference < -0.3
                      ? 'Your mood is lower on your most active days (${i.avgOnActiveDays.toStringAsFixed(1)} vs ${i.avgOnQuietDays.toStringAsFixed(1)}). Maybe ease off?'
                      : 'No clear link between your habits and your mood yet.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Log your mood on a few more days to see how it relates to your habits.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
        ]),
      ),
    );
  }
}

/// "What I noticed": a few plain-language observations from the user's history.
class _InsightsCard extends ConsumerWidget {
  const _InsightsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(insightsProvider);
    if (insights.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('What I noticed', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final i in insights)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.emoji, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.title,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(i.detail, style: theme.textTheme.bodySmall),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
