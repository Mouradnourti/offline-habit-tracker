import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/level.dart';
import '../../domain/models.dart';
import '../../domain/stats.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'habit_form_screen.dart';

/// One habit: streaks, completion rates and a month calendar where any past
/// day can be edited.
class HabitDetailScreen extends ConsumerStatefulWidget {
  const HabitDetailScreen({super.key, required this.habitId});
  final String habitId;

  @override
  ConsumerState<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends ConsumerState<HabitDetailScreen> {
  late DateTime _month = () {
    final n = DateTime.now();
    return DateTime(n.year, n.month);
  }();

  Future<void> _editDay(HabitSummary s, DateTime day) async {
    final repo = ref.read(habitRepositoryProvider);
    final key = dateKey(day);
    final log = s.logsByDate[key];
    final h = s.habit;
    if (h.isMeasured) {
      final value = await showDialog<int>(
        context: context,
        builder: (_) => _ValueDialog(
            title: '${h.name} · $key',
            initial: log?.value ?? 0,
            target: h.target,
            unit: h.kind == HabitKind.duration ? 'min' : h.unit),
      );
      if (value != null) {
        await repo.setValue(habitId: h.id, date: key, value: value);
      }
    } else {
      await repo.setLog(
          habitId: h.id, date: key, completed: !(log?.completed ?? false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref
        .watch(summariesProvider)
        .value
        ?.where((s) => s.habit.id == widget.habitId)
        .firstOrNull;
    if (summary == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final h = summary.habit;
    final color = habitColor(h.color);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final today = summary.today;
    final first = _month;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday-first grid
    final repo = ref.read(habitRepositoryProvider);
    final created = DateTime(h.createdAt.toLocal().year,
        h.createdAt.toLocal().month, h.createdAt.toLocal().day);
    final canNext = DateTime(_month.year, _month.month + 1).isBefore(
        DateTime(today.year, today.month + 1));

    Widget stat(String label, String value) => Expanded(
          child: Column(children: [
            Text(value,
                style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800, color: Colors.white)),
            Text(label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
          ]),
        );

    String pct(double? r) => r == null ? '–' : '${(r * 100).round()}%';

    return Scaffold(
      appBar: AppBar(
        title: Text('${h.icon} ${h.name}'.trim(),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => HabitFormScreen(habit: h))),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color, Color.lerp(color, Colors.black, 0.35)!],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.zero,
            child: Row(children: [
              stat('current ${summary.streakUnit}s', '${summary.streak}'),
              stat('best', '${summary.longest}'),
              stat('30 days', pct(summary.rate(30))),
              stat('all time', pct(summary.rate(3650))),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const IconTile(icon: Icons.ac_unit, color: Color(0xFF2D9CDB), size: 40),
            title: Text(
                '${freezesAvailable(completions: summary.completedDays.length, skippedDays: summary.skippedDays.length)} streak freezes'),
            subtitle: const Text('Long-press a missed day to use one'),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(
                        () => _month = DateTime(_month.year, _month.month - 1))),
                Expanded(
                  child: Text(DateFormat.yMMMM(locale).format(_month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium),
                ),
                IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: canNext
                        ? () => setState(() =>
                            _month = DateTime(_month.year, _month.month + 1))
                        : null),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                      child: Center(
                          child: Text(d, style: theme.textTheme.labelSmall))),
              ]),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= daysInMonth; d++)
                    _DayCell(
                      day: DateTime(first.year, first.month, d),
                      today: today,
                      created: created,
                      habit: h,
                      log: summary.logsByDate[dateKey(DateTime(first.year, first.month, d))],
                      color: color,
                      onTap: (day) => _editDay(summary, day),
                      onLongPress: (day) => repo.setSkipped(
                          habitId: h.id,
                          date: dateKey(day),
                          skipped: !(summary.skippedDays.contains(dateKey(day)))),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Tap a day to edit it. Long-press to skip it.',
                  style: theme.textTheme.bodySmall),
            ]),
          ),
        ),
        if (h.description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(16), child: Text(h.description))),
        ],
        const SizedBox(height: 12),
        Text('Recent notes', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._notes(summary),
      ]),
    );
  }

  List<Widget> _notes(HabitSummary s) {
    final notes = s.logsByDate.values.where((l) => l.note.trim().isNotEmpty).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (notes.isEmpty) {
      return [const Text('No notes yet. Add one from the daily log.')];
    }
    return [
      for (final n in notes.take(10))
        Card(
          child: ListTile(
              dense: true, title: Text(n.note), subtitle: Text(n.date)),
        ),
    ];
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.today,
    required this.created,
    required this.habit,
    required this.log,
    required this.color,
    required this.onTap,
    required this.onLongPress,
  });
  final DateTime day, today, created;
  final Habit habit;
  final HabitLog? log;
  final Color color;
  final void Function(DateTime) onTap;
  final void Function(DateTime) onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final future = day.isAfter(today);
    final before = day.isBefore(created);
    final done = log?.completed ?? false;
    final skipped = log?.skipped ?? false;
    final scheduled = isScheduled(habit.frequency, day);
    final isToday = day == today;
    final enabled = !future && !before;

    Color bg;
    Color fg = scheme.onSurface;
    if (done) {
      bg = color;
      fg = Colors.white;
    } else if (skipped) {
      bg = scheme.surfaceContainerHighest;
    } else if (!scheduled || before || future) {
      bg = Colors.transparent;
      fg = scheme.outline;
    } else {
      bg = scheme.surfaceContainerHigh;
    }

    return Semantics(
      label: '${day.day}, ${done ? 'done' : skipped ? 'skipped' : 'not done'}',
      button: enabled,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? () => onTap(day) : null,
        onLongPress: enabled ? () => onLongPress(day) : null,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: isToday ? Border.all(color: color, width: 2) : null,
          ),
          child: Text(skipped && !done ? '–' : '${day.day}',
              style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _ValueDialog extends StatefulWidget {
  const _ValueDialog(
      {required this.title,
      required this.initial,
      required this.target,
      required this.unit});
  final String title;
  final int initial;
  final int target;
  final String unit;

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  late final _c = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: 'Amount (target ${widget.target} ${widget.unit})'.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, int.tryParse(_c.text.trim()) ?? 0),
              child: const Text('Save')),
        ],
      );
}
