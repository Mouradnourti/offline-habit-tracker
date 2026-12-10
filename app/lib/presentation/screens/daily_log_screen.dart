import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../domain/stats.dart';
import '../providers.dart';
import '../theme.dart';

/// Mark habits done / not done for any day, with an optional note.
class DailyLogScreen extends ConsumerStatefulWidget {
  const DailyLogScreen({super.key});

  @override
  ConsumerState<DailyLogScreen> createState() => _DailyLogScreenState();
}

class _DailyLogScreenState extends ConsumerState<DailyLogScreen> {
  late DateTime _day = () {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }();

  bool get _isToday {
    final n = DateTime.now();
    return _day == DateTime(n.year, n.month, n.day);
  }

  Future<void> _editNote(Habit h, HabitLog? log) async {
    final day = _day;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(habitName: h.name, initial: log?.note ?? ''),
    );
    if (saved == null) return;
    await ref.read(habitRepositoryProvider).setNote(
        habitId: h.id, date: dateKey(day), note: saved);
  }

  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(habitsProvider).value ?? const [];
    final index = ref.watch(logIndexProvider);
    final key = dateKey(_day);
    final scheduled = habits.where((h) => isScheduled(h.frequency, _day)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Daily log')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconButton(
                onPressed: () => setState(() => _day = addDays(_day, -1)),
                icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  final n = DateTime.now();
                  _day = DateTime(n.year, n.month, n.day);
                }),
                child: Text(
                  _isToday ? 'Today · $key' : key,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
                onPressed: _isToday ? null : () => setState(() => _day = addDays(_day, 1)),
                icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        Expanded(
          child: scheduled.isEmpty
              ? const Center(child: Text('Nothing scheduled for this day'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: scheduled.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final h = scheduled[i];
                    final log = index['${h.id}|$key'];
                    final done = log?.completed ?? false;
                    final repo = ref.read(habitRepositoryProvider);
                    final skipped = log?.skipped ?? false;
                    final step = h.kind == HabitKind.duration ? 5 : 1;
                    final unit = h.kind == HabitKind.duration ? 'min' : h.unit;
                    return Card(
                      child: ListTile(
                        leading: h.isMeasured
                            ? SizedBox(
                                width: 56,
                                child: Text('${log?.value ?? 0}/${h.target}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: done ? habitColor(h.color) : null)),
                              )
                            : Checkbox(
                                value: done,
                                activeColor: habitColor(h.color),
                                onChanged: skipped
                                    ? null
                                    : (v) => repo.setLog(
                                        habitId: h.id,
                                        date: key,
                                        completed: v ?? false),
                              ),
                        title: Text('${h.icon} ${h.name}'.trim()),
                        subtitle: Text([
                          if (h.isMeasured) unit,
                          if (skipped) 'skipped',
                          if (log?.note.isNotEmpty ?? false) log!.note,
                        ].where((e) => e.isNotEmpty).join(' · ')),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (h.isMeasured) ...[
                            IconButton(
                                tooltip: 'Less',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => repo.addValue(
                                    habitId: h.id, date: key, delta: -step)),
                            IconButton(
                                tooltip: 'More',
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => repo.addValue(
                                    habitId: h.id, date: key, delta: step)),
                          ],
                          PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'note') _editNote(h, log);
                              if (v == 'skip') {
                                repo.setSkipped(
                                    habitId: h.id, date: key, skipped: !skipped);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                  value: 'note', child: Text('Edit note')),
                              PopupMenuItem(
                                  value: 'skip',
                                  child: Text(skipped ? 'Remove skip' : 'Skip this day')),
                            ],
                          ),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}


/// Owns its text controller, so the controller is disposed only after the
/// dialog's closing animation has finished with it.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.habitName, required this.initial});
  final String habitName;
  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Note · ${widget.habitName}'),
      content: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'What did you do?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
            child: const Text('Save')),
      ],
    );
  }
}
