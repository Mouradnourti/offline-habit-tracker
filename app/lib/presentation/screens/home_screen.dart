import '../../domain/assignments.dart';
import '../../domain/planner.dart';
import '../../domain/pro.dart';
import 'pro_screen.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/level.dart';
import '../../domain/mood.dart';
import '../../domain/stats.dart';
import '../../domain/templates.dart';
import '../providers.dart';
import '../widgets/ui.dart';
import '../theme.dart';
import '../widgets/sync_indicator.dart';
import 'archive_screen.dart';
import 'conflicts_screen.dart';
import 'daily_log_screen.dart';
import 'focus_timer_screen.dart';
import 'habit_detail_screen.dart';
import 'habit_form_screen.dart';
import 'sync_status_screen.dart';
import 'weekly_review_screen.dart';
import 'journal_screen.dart';

/// Exam countdown and homework that is due soon; hidden when there is none.
class _StudyTodayCard extends ConsumerWidget {
  const _StudyTodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exams = [
      for (final e in ref.watch(examsProvider))
        if (e.plan.status != ExamStatus.passed && e.plan.daysLeft <= 30) e
    ];
    final due = ref.watch(dueSoonProvider);
    if (exams.isEmpty && due.isEmpty) return const SizedBox.shrink();
    final today = dateKey(DateTime.now());
    String exam(ExamEntry e) {
      final d = e.plan.daysLeft;
      final when = d == 0 ? 'today' : d == 1 ? 'tomorrow' : 'in $d days';
      final todo = e.plan.status == ExamStatus.done
          ? 'plan complete'
          : '${_hm(e.plan.dailyMinutes)} to study today';
      return '${e.goal.title} $when · $todo';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Card(
        color: theme.colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in exams.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Text('🎯 '),
                  Expanded(child: Text(exam(e))),
                ]),
              ),
            for (final a in due.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Text('📌 '),
                  Expanded(
                      child: Text(
                          '${a.task}${a.subject.isEmpty ? '' : ' (${a.subject})'} · ${dueLabel(a.daysUntil(today)).toLowerCase()}')),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  static String _hm(int m) =>
      m < 60 ? '$m min' : '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}';
}

enum _More { review, focus, journal, archive, syncStatus, vacation }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Future<void> _vacation(BuildContext context) async {
    final days = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Vacation mode'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
                'Excuse all your habits starting today so your streaks stay '
                'safe while you are away. Days you already completed are kept.'),
          ),
          for (final d in const [3, 7, 14, 30])
            SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, d), child: Text('$d days')),
        ],
      ),
    );
    if (days == null) return;
    final habits = ref.read(habitsProvider).value ?? const <Habit>[];
    final n = await ref.read(habitRepositoryProvider).skipDays(
        habitIds: [for (final h in habits) h.id],
        dates: vacationDates(DateTime.now(), days));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Excused $n habit days over the next $days days.')));
  }

  bool _reordering = false;
  bool _searching = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static void _push(BuildContext c, Widget w) =>
      Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    // A local write triggers a sync attempt (single-flight inside the coordinator).
    ref.listen(pendingCountProvider, (prev, next) {
      final n = next.value ?? 0;
      if (n > 0 && n != (prev?.value ?? 0)) {
        ref.read(syncCoordinatorProvider).requestSync();
      }
    });

    final summaries = ref.watch(summariesProvider);
    final category = ref.watch(categoryFilterProvider);
    final categories = ref.watch(categoriesProvider);
    final conflicts = ref.watch(conflictsProvider).value?.length ?? 0;
    final now = DateTime.now();
    final l = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Search habits', border: InputBorder.none),
                onChanged: (v) => ref.read(searchQueryProvider.notifier).set(v),
              )
            : Text(_reordering ? l.reorder : l.today),
        actions: [
          if (_reordering)
            TextButton(
                onPressed: () => setState(() => _reordering = false),
                child: Text(l.done))
          else if (_searching)
            IconButton(
                tooltip: 'Close search',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _searchController.clear();
                  ref.read(searchQueryProvider.notifier).set('');
                  setState(() => _searching = false);
                })
          else ...[
            const SyncIndicator(),
            if (conflicts > 0)
              IconButton(
                tooltip: l.syncConflicts,
                icon: Badge.count(
                    count: conflicts, child: const Icon(Icons.merge_type_rounded)),
                onPressed: () => _push(context, const ConflictsScreen()),
              ),
            IconButton(
              tooltip: l.dailyLog,
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => _push(context, const DailyLogScreen()),
            ),
            PopupMenuButton<_More>(
              tooltip: l.more,
              onSelected: (m) => switch (m) {
                _More.review => _push(context, const WeeklyReviewScreen()),
                _More.syncStatus => _push(context, const SyncStatusScreen()),
                _More.focus => _push(context, const FocusTimerScreen()),
                _More.journal => _push(context, const JournalScreen()),
                _More.archive => _push(context, const ArchiveScreen()),
                _More.vacation => _vacation(context),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: _More.review, child: Text('Weekly review')),
                PopupMenuItem(value: _More.focus, child: Text(l.focusTimer)),
                PopupMenuItem(value: _More.journal, child: Text(l.journal)),
                PopupMenuItem(value: _More.archive, child: Text(l.archivedHabits)),
                const PopupMenuItem(value: _More.vacation, child: Text('Vacation mode')),
                const PopupMenuItem(value: _More.syncStatus, child: Text('Sync status')),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: _reordering
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                final count = ref.read(habitsProvider).value?.length ?? 0;
                if (!canAddHabit(
                    currentCount: count, isPro: ref.read(proProvider))) {
                  showPaywall(context);
                  return;
                }
                _push(context, const HabitFormScreen());
              },
              icon: const Icon(Icons.add),
              label: Text(l.newHabit),
            ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(syncCoordinatorProvider).requestSync();
        },
        child: summaries.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(children: [
            Padding(padding: const EdgeInsets.all(24), child: Text('Error: $e'))
          ]),
          data: (all) {
            if (all.isEmpty) return const _EmptyState();
            final query = ref.watch(searchQueryProvider);
            final sort = ref.watch(sortModeProvider);
            final items = sortSummaries(
                all
                    .where((s) =>
                        (category == null || s.habit.category == category) &&
                        matchesQuery(s.habit, query))
                    .toList(),
                sort);
            // Count only habits due today (or already done): a Mon/Wed/Fri habit
            // on a Thursday, or a skipped day, must not keep the ring from filling.
            final due = items.where((s) => s.dueToday).length;
            final done = items.where((s) => s.doneToday).length;

            if (_reordering) {
              return ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: all.length,
                onReorderItem: (from, to) {
                  final ids = [for (final s in all) s.habit.id];
                  ids.insert(to, ids.removeAt(from));
                  ref.read(habitRepositoryProvider).reorder(ids);
                },
                itemBuilder: (context, i) => Padding(
                  key: ValueKey(all[i].habit.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: Text(
                          all[i].habit.icon.isEmpty ? '•' : all[i].habit.icon,
                          style: const TextStyle(fontSize: 22)),
                      title: Text(all[i].habit.name),
                      trailing: const Icon(Icons.drag_handle),
                    ),
                  ),
                ),
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: items.length + 3,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return _HeroCard(
                      done: done,
                      total: due,
                      xp: all.fold(0, (n, s) => n + s.completedDays.length),
                      bestStreak: all.fold(0, (m, s) => s.streak > m ? s.streak : m));
                }
                if (i == 1) {
                  return const Column(children: [
                    _MoodCard(),
                    _StudyTodayCard(),
                  ]);
                }
                if (i == 2) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 6),
                          child: Text(
                            '${DateFormat.MMMEd(Localizations.localeOf(context).toString()).format(now)}  ·  ${l.doneOfTotal(done, due)}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                      IconButton(
                          tooltip: 'Search',
                          icon: const Icon(Icons.search),
                          onPressed: () => setState(() => _searching = true),
                        ),
                      if (all.length > 1)
                        PopupMenuButton<HabitSort>(
                          tooltip: 'Sort',
                          icon: const Icon(Icons.sort_rounded),
                          initialValue: ref.watch(sortModeProvider),
                          onSelected: (m) =>
                              ref.read(sortModeProvider.notifier).set(m),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: HabitSort.manual, child: Text('My order')),
                            PopupMenuItem(
                                value: HabitSort.name, child: Text('Name')),
                            PopupMenuItem(
                                value: HabitSort.streak,
                                child: Text('Longest streak')),
                          ],
                        ),
                      if (all.length > 1)
                        IconButton(
                          tooltip: l.reorder,
                          icon: const Icon(Icons.swap_vert_rounded),
                          onPressed: () => setState(() => _reordering = true),
                        ),
                    ]),
                    if (categories.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(l.all),
                              selected: category == null,
                              onSelected: (_) =>
                                  ref.read(categoryFilterProvider.notifier).set(null),
                            ),
                          ),
                          for (final c in categories)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(c),
                                selected: category == c,
                                onSelected: (_) =>
                                    ref.read(categoryFilterProvider.notifier).set(c),
                              ),
                            ),
                        ]),
                      ),
                  ]);
                }
                return _HabitCard(summary: items[i - 3]);
              },
            );
          },
        ),
      ),
    );
  }

}

class _HeroCard extends StatelessWidget {
  const _HeroCard(
      {required this.done,
      required this.total,
      required this.xp,
      required this.bestStreak});
  final int done, total, xp, bestStreak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final lvl = levelFor(xp);
    final quotes = [l.quote0, l.quote1, l.quote2, l.quote3, l.quote4, l.quote5, l.quote6];
    final greeting = [l.greetMorning, l.greetAfternoon, l.greetEvening][greetingSlot(now)];
    final frac = total == 0 ? 0.0 : done / total;
    final allDone = total > 0 && done == total;
    final on = scheme.onPrimary;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.65)!],
        ),
      ),
      child: Stack(children: [
        Positioned(
            right: -40,
            top: -50,
            child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: on.withValues(alpha: 0.09)))),
        Positioned(
            left: -30,
            bottom: -60,
            child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: on.withValues(alpha: 0.07)))),
        Padding(
      padding: const EdgeInsets.all(22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(greeting,
                  style: TextStyle(
                      color: on,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5)),
              const SizedBox(height: 4),
              Text(allDone ? l.allDoneToday : quotes[quoteIndex(now)],
                  style: TextStyle(color: on.withValues(alpha: 0.85))),
            ]),
          ),
          Semantics(
            label: l.doneOfTotal(done, total),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: frac,
                    strokeCap: StrokeCap.round,
                    strokeWidth: 8,
                    color: on,
                    backgroundColor: on.withValues(alpha: 0.25),
                  ),
                ),
                Text('$done/$total',
                    style: TextStyle(color: on, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _Pill(icon: Icons.local_fire_department, text: l.bestStreakPill(bestStreak), color: on),
          const SizedBox(width: 8),
          _Pill(icon: Icons.bolt, text: l.levelPill(lvl.level), color: on),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: lvl.progress,
            minHeight: 6,
            color: on,
            backgroundColor: on.withValues(alpha: 0.25),
          ),
        ),
        const SizedBox(height: 4),
        Text(l.xpToNext(lvl.xpIntoLevel, lvl.xpForNext, lvl.level + 1),
            style: TextStyle(color: on.withValues(alpha: 0.8), fontSize: 12)),
      ]),
        ),
      ]),
    );
  }
}

class _MoodCard extends ConsumerWidget {
  const _MoodCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateKey(DateTime.now());
    final current = ref.watch(moodByDateProvider)[today];
    final scheme = Theme.of(context).colorScheme;
    final moodNames = [
      AppLocalizations.of(context).mood1,
      AppLocalizations.of(context).mood2,
      AppLocalizations.of(context).mood3,
      AppLocalizations.of(context).mood4,
      AppLocalizations.of(context).mood5,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(AppLocalizations.of(context).moodQuestion,
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var m = 1; m <= 5; m++)
              Semantics(
                button: true,
                selected: current == m,
                label: moodNames[m - 1],
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(habitRepositoryProvider).setMood(today, m);
                  },
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: current == m
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(18),
                      border: current == m
                          ? Border.all(color: scheme.primary, width: 2)
                          : null,
                    ),
                    child: Text(moodEmojis[m - 1],
                        style: TextStyle(fontSize: current == m ? 30 : 26)),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 12.5)),
        ]),
      );
}

class _HabitCard extends ConsumerWidget {
  const _HabitCard({required this.summary});
  final HabitSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = summary.habit;
    final color = habitColor(h.color);
    final done = summary.doneToday;
    final skipped = summary.skippedToday;
    final scheduled = isScheduled(h.frequency, summary.today);
    final repo = ref.read(habitRepositoryProvider);
    final date = dateKey(summary.today);
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);

    void undoable(String message, Future<void> Function() undo) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(message),
          action: SnackBarAction(label: l.undo, onPressed: undo),
        ));
    }

    void toggle() {
      if (!done) HapticFeedback.mediumImpact();
      repo.setLog(habitId: h.id, date: date, completed: !done);
      undoable(done ? l.habitNotDone(h.name) : l.habitDone(h.name),
          () => repo.setLog(habitId: h.id, date: date, completed: done));
    }

    void addAmount(int delta) {
      final before = summary.todayValue;
      repo.addValue(habitId: h.id, date: date, delta: delta);
      undoable('${h.name}: ${before + delta}${h.isMeasured ? ' ${_unit(h)}' : ''}',
          () => repo.setValue(habitId: h.id, date: date, value: before));
    }

    final anchor = (ref.watch(habitsProvider).value ?? const <Habit>[])
        .where((x) => x.id == h.afterHabitId)
        .map((x) => x.name)
        .firstOrNull;
    final subtitle = StringBuffer(summary.weekly != null
        ? l.weekStreak(summary.streak)
        : l.dayStreak(summary.streak));
    if (summary.weekly != null) {
      subtitle.write('  ·  ${l.timesAWeek(summary.weekly!)}');
      subtitle.write('  ·  ${l.thisWeekProgress(summary.doneThisWeek, summary.weekly!)}');
    } else if (h.frequency != 'daily') {
      subtitle.write('  ·  ${describeFrequency(h.frequency)}');
    }

    if (anchor != null) subtitle.write('  ·  ${l.afterHabit(anchor)}');

    return Card(
      clipBehavior: Clip.antiAlias,
      color: done
          ? Color.alphaBlend(
              color.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.14 : 0.08),
              theme.cardTheme.color ?? theme.colorScheme.surface)
          : null,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => HabitDetailScreen(habitId: h.id))),
        onLongPress: () => showModalBottomSheet<void>(
          context: context,
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                leading: Icon(skipped ? Icons.undo : Icons.event_busy_outlined),
                title: Text(skipped ? l.removeSkip : l.skipToday),
                subtitle: Text(l.skipHint),
                onTap: () {
                  Navigator.pop(c);
                  repo.setSkipped(habitId: h.id, date: date, skipped: !skipped);
                },
              ),
              ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: Text(l.archiveHabit),
                onTap: () {
                  Navigator.pop(c);
                  repo.setArchived(h.id, true);
                },
              ),
            ]),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(children: [
            IconTile(
                emoji: h.icon,
                letter: h.name.isEmpty ? '?' : h.name.characters.first.toUpperCase(),
                color: color,
                size: 50),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 3),
                Row(children: [
                  Icon(Icons.local_fire_department_rounded,
                      size: 16,
                      color: summary.streak > 0
                          ? Colors.orange
                          : theme.colorScheme.outline),
                  const SizedBox(width: 4),
                  Flexible(
                      child: Text(subtitle.toString(),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                          overflow: TextOverflow.ellipsis)),
                ]),
                if (h.isMeasured && !skipped) ...[
                  const SizedBox(height: 3),
                  // LTR isolate: in Arabic, "60 / 90 min" would otherwise
                  // be reordered by the bidi algorithm into "min 90 / 60".
                  Text('\u2066${summary.todayValue} / ${h.target} ${_unit(h)}\u2069',
                      style: theme.textTheme.labelMedium?.copyWith(
                          color: color, fontWeight: FontWeight.w800)),
                ],
              ]),
            ),
            if (skipped)
              Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip(label: Text(l.skipped)))
            else if (!h.isMeasured)
              CheckButton(
                color: color,
                done: done,
                tooltip: done ? l.markNotDone : l.markDone,
                onTap: scheduled || done ? toggle : null,
              )
            else
              CheckButton(
                color: color,
                done: done,
                idleIcon: Icons.add_rounded,
                progress: (summary.todayValue / h.target).clamp(0.0, 1.0),
                tooltip: h.kind == HabitKind.duration ? 'Add 5 minutes' : 'Add one',
                onTap: scheduled || done
                    ? () => addAmount(h.kind == HabitKind.duration ? 5 : 1)
                    : null,
              ),
          ]),
        ),
      ),
    );
  }

  static String _unit(Habit h) =>
      h.kind == HabitKind.duration ? 'min' : h.unit;
}

class _EmptyState extends ConsumerWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // ListView so pull-to-refresh still works on an empty list.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.spa_outlined, size: 72, color: scheme.primary),
                const SizedBox(height: 16),
                Text(l.noHabitsYet,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  l.noHabitsBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  for (final t in habitTemplates.take(4))
                    ActionChip(
                      avatar: Text(t.icon),
                      label: Text(t.name),
                      onPressed: () => ref.read(habitRepositoryProvider).createHabit(
                          name: t.name,
                          frequency: t.frequency,
                          color: t.color,
                          kind: t.kind,
                          target: t.target,
                          unit: t.unit,
                          category: t.category,
                          icon: t.icon),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
