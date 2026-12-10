import 'challenges_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../domain/stats.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Long-term goals. A goal linked to a habit fills up from that habit's logs.
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(goalProgressProvider);
    final habits = {
      for (final h in ref.watch(habitsProvider).value ?? const <Habit>[]) h.id: h
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Goals'), actions: [
        TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ChallengesScreen())),
            icon: const Icon(Icons.local_fire_department_outlined),
            label: const Text('Challenges')),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const GoalFormScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New goal'),
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    IconTile(
                        icon: Icons.flag_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 80),
                    const SizedBox(height: 20),
                    Text('No goals yet',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text(
                        'A goal like "Read 20 chapters by March" '
                        'fills up as you log its habit.',
                        textAlign: TextAlign.center),
                  ])))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
              for (final p in items) ...[
                _GoalCard(progress: p, habit: habits[p.goal.habitId]),
                const SizedBox(height: 10),
              ],
            ]),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.progress, required this.habit});
  final GoalProgress progress;
  final Habit? habit;

  @override
  Widget build(BuildContext context) {
    final g = progress.goal;
    final theme = Theme.of(context);
    final color = habit == null ? theme.colorScheme.primary : habitColor(habit!.color);
    String? deadline;
    if (g.deadline != null) {
      final left = parseDateKey(g.deadline!).difference(DateTime.now()).inDays + 1;
      deadline = progress.reached
          ? null
          : left < 0
              ? 'Overdue by ${-left} days'
              : left == 0
                  ? 'Due today'
                  : '$left days left (${g.deadline})';
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => GoalFormScreen(goal: g))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconTile(
                  icon: progress.reached ? Icons.emoji_events_rounded : Icons.flag_rounded,
                  color: progress.reached ? Colors.amber : color,
                  size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(g.title, style: theme.textTheme.titleMedium),
              ),
              Text('${(progress.fraction * 100).round()}%',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: progress.fraction,
                color: color,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 8),
            Text('${progress.progress} / ${g.targetValue} ${g.unit}'.trim() +
                (habit == null ? '' : '  ·  ${habit!.name}')),
            if (deadline != null) Text(deadline, style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}

class GoalFormScreen extends ConsumerStatefulWidget {
  const GoalFormScreen({super.key, this.goal});
  final Goal? goal;

  @override
  ConsumerState<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends ConsumerState<GoalFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.goal?.title);
  late final _target =
      TextEditingController(text: '${widget.goal?.targetValue ?? ''}');
  late final _unit = TextEditingController(text: widget.goal?.unit);
  late String? _habitId = widget.goal?.habitId;
  late String? _deadline = widget.goal?.deadline;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _deadline == null ? now.add(const Duration(days: 30)) : parseDateKey(_deadline!),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (d != null) setState(() => _deadline = dateKey(d));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final target = int.parse(_target.text);
    final g = widget.goal;
    if (g == null) {
      await repo.createGoal(
          title: _title.text,
          habitId: _habitId,
          unit: _unit.text,
          targetValue: target,
          deadline: _deadline);
    } else {
      await repo.updateGoal(g.copyWith(
          title: _title.text,
          unit: _unit.text,
          targetValue: target,
          habitId: _habitId,
          clearHabit: _habitId == null,
          deadline: _deadline,
          clearDeadline: _deadline == null));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(habitsProvider).value ?? const <Habit>[];
    final editing = widget.goal != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit goal' : 'New goal'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final repo = ref.read(habitRepositoryProvider);
                  final id = widget.goal!.id;
                  final title = widget.goal!.title;
                  final messenger = ScaffoldMessenger.of(context);
                  await repo.deleteGoal(id);
                  if (context.mounted) Navigator.of(context).pop();
                  messenger
                    ..clearSnackBars()
                    ..showSnackBar(SnackBar(
                      content: Text('Deleted $title'),
                      action: SnackBarAction(
                          label: 'Undo', onPressed: () => repo.restoreGoal(id)),
                    ));
                }),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Goal', hintText: 'e.g. Study 100 hours'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Give it a title' : null,
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _target,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Target'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return (n == null || n < 1) ? 'Number ≥ 1' : null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _unit,
                decoration:
                    const InputDecoration(labelText: 'Unit', hintText: 'min, pages…'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: habits.any((h) => h.id == _habitId) ? _habitId : null,
            decoration: const InputDecoration(
                labelText: 'Fills up from habit',
                helperText:
                    'Counts completions (or logged amounts) since the goal was created'),
            items: [
              const DropdownMenuItem(value: null, child: Text('None (no progress)')),
              for (final h in habits)
                DropdownMenuItem(value: h.id, child: Text(h.name)),
            ],
            onChanged: (v) => setState(() => _habitId = v),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(_deadline ?? 'No deadline'),
            trailing: _deadline == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _deadline = null)),
            onTap: _pickDate,
          ),
          const SizedBox(height: 24),
          FilledButton(
              onPressed: _save,
              child: Text(editing ? 'Save changes' : 'Create goal')),
        ]),
      ),
    );
  }
}
