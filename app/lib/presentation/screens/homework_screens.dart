import '../../l10n/extra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/achievements.dart';
import '../../domain/assignments.dart';
import '../../domain/quick_add.dart';
import '../../domain/models.dart';
import '../../domain/stats.dart';
import '../../domain/study_history.dart';
import '../providers.dart';

String _fmtMin(int m) {
  if (m < 60) return '$m min';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '$h h' : '$h h $r min';
}

Color _prioColor(int p) => switch (p) {
      3 => const Color(0xFFE5566D),
      2 => const Color(0xFFF2994A),
      _ => const Color(0xFF3FA34D),
    };

String _prioName(int p) => switch (p) { 3 => 'High', 2 => 'Medium', _ => 'Low' };

/// Homework list: open items soonest first, finished ones below.
class AssignmentsScreen extends ConsumerWidget {
  const AssignmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(assignmentsProvider);
    final goals = {
      for (final g in ref.watch(goalsProvider).value ?? const <Goal>[]) g.id: g
    };
    final repo = ref.read(habitRepositoryProvider);
    final today = dateKey(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Homework'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const AssignmentFormScreen())),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add')),
      ),
      body: Column(children: [
        const _QuickAdd(),
        Expanded(
          child: items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                    'No homework yet. Add an assignment with a due date and it shows up on Today when it is close.',
                    textAlign: TextAlign.center),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
              for (final a in items)
                Dismissible(
                  key: ValueKey(a.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: theme.colorScheme.errorContainer,
                    child: const Icon(Icons.delete_outline),
                  ),
                  onDismissed: (_) => repo.deleteGoal(a.id),
                  child: Card(
                    child: ListTile(
                      leading: Checkbox(
                        value: a.done,
                        onChanged: (v) {
                          final g = goals[a.id];
                          if (g != null) repo.setAssignmentDone(g, v ?? false);
                        },
                      ),
                      title: Text(a.task,
                          style: TextStyle(
                              decoration:
                                  a.done ? TextDecoration.lineThrough : null)),
                      subtitle: Text([
                        if (a.subject.isNotEmpty) a.subject,
                        a.done ? 'Done' : dueLabel(a.daysUntil(today)),
                      ].join('  ·  ')),
                      trailing: a.done
                          ? null
                          : Chip(
                              label: Text(_prioName(a.priority)),
                              side: BorderSide(color: _prioColor(a.priority)),
                              visualDensity: VisualDensity.compact),
                      onTap: () {
                        final g = goals[a.id];
                        if (g == null) return;
                        Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => AssignmentFormScreen(goal: g)));
                      },
                    ),
                  ),
                ),
            ]),
        ),
      ]),
    );
  }
}

/// One line: "Math sheet 4 friday !high #Maths" becomes a finished assignment.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd();

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final q = parseQuickTask(_c.text, dateKey(DateTime.now()));
    if (q == null) return;
    await ref.read(habitRepositoryProvider).createAssignment(
        subject: q.subject, task: q.task, priority: q.priority, due: q.due);
    _c.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Added "${q.task}", due ${q.due}')));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: TextField(
          controller: _c,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'Quick add: Math sheet 4 friday !high #Maths',
            prefixIcon: const Icon(Icons.bolt),
            suffixIcon: IconButton(
                tooltip: 'Add', icon: const Icon(Icons.add), onPressed: _submit),
          ),
        ),
      );
}

class AssignmentFormScreen extends ConsumerStatefulWidget {
  const AssignmentFormScreen({super.key, this.goal});
  final Goal? goal;

  @override
  ConsumerState<AssignmentFormScreen> createState() => _AssignmentFormState();
}

class _AssignmentFormState extends ConsumerState<AssignmentFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Assignment? _a =
      widget.goal == null ? null : assignmentFromGoal(widget.goal!);
  late final _task = TextEditingController(text: _a?.task);
  late final _subject = TextEditingController(text: _a?.subject);
  late int _priority = _a?.priority ?? 2;
  late String _due = _a?.due ?? dateKey(addDays(DateTime.now(), 1));

  @override
  void dispose() {
    _task.dispose();
    _subject.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: parseDateKey(_due),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) setState(() => _due = dateKey(d));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final g = widget.goal;
    if (g == null) {
      await repo.createAssignment(
          subject: _subject.text, task: _task.text, priority: _priority, due: _due);
    } else {
      await repo.updateAssignment(g,
          subject: _subject.text, task: _task.text, priority: _priority, due: _due);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Subjects already used elsewhere, offered as suggestions.
    final subjects = <String>{
      for (final l in ref.watch(lessonsProvider).value ?? const <Lesson>[]) l.subject,
      for (final m in ref.watch(marksProvider).value ?? const <Mark>[]) m.subject,
      for (final a in ref.watch(assignmentsProvider)) a.subject,
    }..remove('');

    return Scaffold(
      appBar: AppBar(
          title: Text(widget.goal == null ? 'New assignment' : 'Edit assignment')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _task,
            autofocus: widget.goal == null,
            maxLength: 150,
            decoration: InputDecoration(labelText: tr(context, 'What do you need to do?')),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Enter a short description' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _subject,
            maxLength: 40,
            decoration: InputDecoration(labelText: tr(context, 'Subject (optional)')),
          ),
          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final s in subjects)
                ActionChip(
                    label: Text(s), onPressed: () => setState(() => _subject.text = s)),
            ]),
          ],
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(tr(context, 'Due')),
            subtitle: Text(_due),
            onTap: _pickDate,
          ),
          const SizedBox(height: 8),
          Text(tr(context, 'Priority')),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('Low')),
              ButtonSegment(value: 2, label: Text('Medium')),
              ButtonSegment(value: 3, label: Text('High')),
            ],
            selected: {_priority},
            onSelectionChanged: (s) => setState(() => _priority = s.first),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: Text(tr(context, 'Save'))),
        ]),
      ),
    );
  }
}

/// What was studied, day by day.
class StudyHistoryScreen extends ConsumerWidget {
  const StudyHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(studyEntriesProvider);
    final names = {
      for (final s in ref.watch(summariesProvider).value ?? const [])
        s.habit.id: s.habit.name
    };
    final today = dateKey(DateTime.now());
    final timeline = studyTimeline(entries, today, days: 60);
    final w = weekTotals(entries, today);
    final diff = w.thisWeek - w.lastWeek;

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Study history'))),
      body: timeline.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                    'No study time yet. Log minutes on a habit counted in Minutes, or use the focus timer.',
                    textAlign: TextAlign.center),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Last 7 days', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Text(_fmtMin(w.thisWeek),
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(w.lastWeek == 0 && w.thisWeek == 0
                        ? ''
                        : diff == 0
                            ? 'Same as the week before'
                            : '${diff > 0 ? '+' : '−'}${_fmtMin(diff.abs())} vs the week before'),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              for (final d in timeline)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                            child: Text(d.date == today ? 'Today' : d.date,
                                style: theme.textTheme.titleSmall)),
                        Text(_fmtMin(d.total),
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 6),
                      for (final e in d.byHabit)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(children: [
                            Expanded(child: Text(names[e.key] ?? 'Deleted habit')),
                            Text(_fmtMin(e.value),
                                style: theme.textTheme.bodySmall),
                          ]),
                        ),
                    ]),
                  ),
                ),
            ]),
    );
  }
}

/// How well the flashcards are sticking.
class DeckStatsScreen extends ConsumerWidget {
  const DeckStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(deckStatsProvider);

    Widget tile(String label, int n, Color c) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(children: [
                Text('$n',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800, color: c)),
                const SizedBox(height: 4),
                Text(label, style: theme.textTheme.bodySmall),
              ]),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Flashcard stats'))),
      body: s.total == 0
          ? const Center(child: Text('Add flashcards to see your stats.'))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(children: [
                    Text(
                        s.retention == null
                            ? '–'
                            : '${(s.retention! * 100).round()}%',
                        style: theme.textTheme.displayMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 16),
                    const Expanded(
                        child: Text(
                            'Recall rate: reviews where you remembered the card.')),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                tile('New', s.newCards, theme.colorScheme.outline),
                tile('Learning', s.learning, const Color(0xFFF2994A)),
                tile('Mature', s.mature, const Color(0xFF3FA34D)),
              ]),
              Row(children: [
                tile('Due today', s.dueToday, theme.colorScheme.primary),
                tile('Total', s.total, theme.colorScheme.onSurface),
              ]),
              if (s.hardest.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Hardest cards',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final c in s.hardest)
                  Card(
                    child: ListTile(
                      title: Text(c.front, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(c.deck.isEmpty ? 'No deck' : c.deck),
                      trailing: Text('${c.lapses} lapses'),
                    ),
                  ),
              ],
            ]),
    );
  }
}

/// Badges, unlocked ones first.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final all = ref.watch(achievementsProvider);
    final sorted = [...all]..sort((a, b) {
        if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
        return b.fraction.compareTo(a.fraction);
      });
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Achievements'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text('${unlockedCount(all)} of ${all.length} unlocked',
              style: theme.textTheme.titleMedium),
        ),
        for (final a in sorted)
          Card(
            child: Opacity(
              opacity: a.unlocked ? 1 : 0.7,
              child: ListTile(
                leading: Text(a.unlocked ? a.emoji : '🔒',
                    style: const TextStyle(fontSize: 28)),
                title: Text(a.title),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.blurb),
                  if (!a.unlocked) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: a.fraction),
                  ],
                ]),
                trailing: a.unlocked
                    ? const Icon(Icons.check_circle, color: Color(0xFF3FA34D))
                    : Text('${a.current}/${a.target}',
                        style: theme.textTheme.bodySmall),
              ),
            ),
          ),
      ]),
    );
  }
}
