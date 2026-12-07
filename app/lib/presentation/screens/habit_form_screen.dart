import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../providers.dart';
import '../theme.dart';

/// Add (habit == null) or edit a habit.
class HabitFormScreen extends ConsumerStatefulWidget {
  const HabitFormScreen({super.key, this.habit});
  final Habit? habit;

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.habit?.name);
  late final _desc = TextEditingController(text: widget.habit?.description);
  late String _frequency = widget.habit?.frequency ?? 'daily';
  late int _color = widget.habit?.color ?? 0;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final existing = widget.habit;
    if (existing == null) {
      await repo.createHabit(
          name: _name.text,
          description: _desc.text,
          frequency: _frequency,
          color: _color);
    } else {
      await repo.updateHabit(existing.copyWith(
          name: _name.text,
          description: _desc.text,
          frequency: _frequency,
          color: _color));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete habit?'),
        content: const Text('Its history is removed too. This syncs to your other devices.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(habitRepositoryProvider).deleteHabit(widget.habit!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.habit != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit habit' : 'New habit'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _name,
            autofocus: !editing,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Study algorithms'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give it a name' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _desc,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Description (optional)'),
          ),
          const SizedBox(height: 24),
          Text('Repeat', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'daily', label: Text('Every day')),
              ButtonSegment(value: 'weekdays', label: Text('Weekdays')),
            ],
            selected: {_frequency},
            onSelectionChanged: (s) => setState(() => _frequency = s.first),
          ),
          const SizedBox(height: 24),
          Text('Colour', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < habitPalette.length; i++)
              GestureDetector(
                onTap: () => setState(() => _color = i),
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: habitPalette[i],
                  child: _color == i
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
              ),
          ]),
          const SizedBox(height: 32),
          FilledButton(onPressed: _save, child: Text(editing ? 'Save changes' : 'Create habit')),
        ]),
      ),
    );
  }
}
