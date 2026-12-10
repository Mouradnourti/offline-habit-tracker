import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/daily_plan.dart';
import '../../domain/models.dart';
import '../../domain/planner.dart';
import '../../domain/school.dart';
import '../../domain/stats.dart';
import '../../l10n/extra.dart';
import '../providers.dart';
import 'study_screen.dart' show ReviewScreen;

/// Today's classes plus study blocks placed in the free time between them.
final dailyPlanProvider = Provider<DayPlan>((ref) {
  final now = DateTime.now();
  final today = dateKey(now);
  final tasks = <PlanTask>[];

  for (final e in ref.watch(examsProvider)) {
    if (e.plan.status == ExamStatus.passed || e.plan.status == ExamStatus.done) continue;
    if (e.plan.dailyMinutes <= 0) continue;
    // The closer the exam, the more it matters.
    tasks.add(PlanTask('Study for ${e.goal.title}', e.plan.dailyMinutes,
        30 - e.plan.daysLeft.clamp(0, 25), PlanKind.exam));
  }
  for (final a in ref.watch(assignmentsProvider)) {
    if (a.done) continue;
    final d = a.daysUntil(today);
    if (d > 2) continue;
    tasks.add(PlanTask(
        a.subject.isEmpty ? a.task : '${a.task} (${a.subject})',
        30,
        20 - d.clamp(-5, 5) + a.priority,
        PlanKind.homework));
  }
  final due = ref.watch(dueCardsProvider).length;
  if (due > 0) {
    tasks.add(PlanTask('Review $due flashcards', ((due / 3).ceil()).clamp(5, 30), 12,
        PlanKind.cards));
  }
  for (final s in ref.watch(summariesProvider).value ?? const []) {
    if (s.habit.kind != HabitKind.duration || s.doneToday || s.skippedToday) continue;
    if (!isScheduled(s.habit.frequency, now)) continue;
    final left = s.habit.target - s.todayValue;
    if (left > 0) tasks.add(PlanTask(s.habit.name, left, 5, PlanKind.habit));
  }

  final lessons = [
    for (final l in ref.watch(lessonsProvider).value ?? const <Lesson>[])
      if (l.weekday == now.weekday)
        LessonSlot(
            id: l.id,
            subject: l.subject,
            weekday: l.weekday,
            startMin: l.startMin,
            endMin: l.endMin)
  ];
  return planDay(lessons: lessons, tasks: tasks, nowMin: now.hour * 60 + now.minute);
});

IconData _icon(PlanKind k) => switch (k) {
      PlanKind.lesson => Icons.school_outlined,
      PlanKind.exam => Icons.edit_note,
      PlanKind.homework => Icons.assignment_outlined,
      PlanKind.cards => Icons.style_outlined,
      PlanKind.habit => Icons.timer_outlined,
    };

class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plan = ref.watch(dailyPlanProvider);
    final studyMin = plan.blocks
        .where((b) => b.kind != PlanKind.lesson)
        .fold<int>(0, (a, b) => a + b.minutes);

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Plan my day'))),
      body: plan.blocks.isEmpty && plan.unplaced.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                    'Nothing to plan. Add an exam, homework or flashcards and they are scheduled into your free time here.',
                    textAlign: TextAlign.center),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                      '$studyMin min of study planned in ${plan.freeMinutes} free minutes left today.',
                      style: theme.textTheme.titleSmall),
                ),
              ),
              const SizedBox(height: 8),
              for (final b in plan.blocks)
                Card(
                  color: b.kind == PlanKind.lesson
                      ? theme.colorScheme.surfaceContainerHighest
                      : null,
                  child: ListTile(
                    leading: Icon(_icon(b.kind),
                        color: b.kind == PlanKind.lesson
                            ? theme.colorScheme.outline
                            : theme.colorScheme.primary),
                    title: Text(b.title),
                    subtitle: Text(
                        '${formatMinutes(b.startMin)} – ${formatMinutes(b.endMin)}  ·  ${b.minutes} min'),
                    trailing: b.kind == PlanKind.cards
                        ? TextButton(
                            onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) => const ReviewScreen())),
                            child: Text(tr(context, 'Review')))
                        : null,
                  ),
                ),
              if (plan.unplaced.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Does not fit today',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(color: theme.colorScheme.error)),
                for (final t in plan.unplaced)
                  ListTile(
                    dense: true,
                    leading: Icon(_icon(t.kind), color: theme.colorScheme.error),
                    title: Text(t.title),
                    subtitle: Text('${t.minutes} min left'),
                  ),
              ],
            ]),
    );
  }
}
