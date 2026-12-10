import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reminders/reminder_service.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/stats.dart';
import '../../domain/templates.dart';
import '../providers.dart';
import '../theme.dart';

enum _Schedule { daily, weekdays, custom, weekly }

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
  late final _category = TextEditingController(text: widget.habit?.category);
  late final _icon = TextEditingController(text: widget.habit?.icon);
  late final _unit = TextEditingController(text: widget.habit?.unit);
  late final _target =
      TextEditingController(text: '${widget.habit?.target ?? 1}');
  late String? _after = widget.habit?.afterHabitId;
  late String _kind = widget.habit?.kind ?? HabitKind.check;
  late int _color = widget.habit?.color ?? 0;

  late TimeOfDay? _reminder = () {
    final id = widget.habit?.id;
    final t = id == null ? null : parseTime(ref.read(remindersProvider)[id]);
    return t == null ? null : TimeOfDay(hour: t.hour, minute: t.minute);
  }();
  late _Schedule _schedule = _initialSchedule();
  late final Set<int> _days = _initialDays();
  late int _weeklyN = weeklyTarget(widget.habit?.frequency ?? '') ?? 3;

  _Schedule _initialSchedule() {
    final f = widget.habit?.frequency ?? 'daily';
    if (f == 'weekdays') return _Schedule.weekdays;
    if (f.startsWith('days:')) return _Schedule.custom;
    if (f.startsWith('weekly:')) return _Schedule.weekly;
    return _Schedule.daily;
  }

  Set<int> _initialDays() {
    final f = widget.habit?.frequency ?? '';
    return f.startsWith('days:') ? parseScheduleDays(f) : {1, 3, 5};
  }

  String get _frequency => switch (_schedule) {
        _Schedule.daily => 'daily',
        _Schedule.weekdays => 'weekdays',
        _Schedule.custom => daysFrequency(_days.isEmpty ? {1} : _days),
        _Schedule.weekly => 'weekly:$_weeklyN',
      };

  void _applyTemplate(HabitTemplate t) {
    setState(() {
      _name.text = t.name;
      _icon.text = t.icon;
      _category.text = t.category;
      _unit.text = t.unit;
      _target.text = '${t.target}';
      _kind = t.kind;
      _color = t.color;
      final f = t.frequency;
      if (f == 'weekdays') {
        _schedule = _Schedule.weekdays;
      } else if (f.startsWith('days:')) {
        _schedule = _Schedule.custom;
        _days
          ..clear()
          ..addAll(parseScheduleDays(f));
      } else if (f.startsWith('weekly:')) {
        _schedule = _Schedule.weekly;
        _weeklyN = weeklyTarget(f) ?? 3;
      } else {
        _schedule = _Schedule.daily;
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _category, _icon, _unit, _target]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final l = AppLocalizations.of(context);
    final existing = widget.habit;
    final target = int.tryParse(_target.text) ?? 1;
    Habit saved;
    if (existing == null) {
      saved = await repo.createHabit(
        name: _name.text,
        description: _desc.text,
        frequency: _frequency,
        color: _color,
        kind: _kind,
        target: target,
        unit: _unit.text,
        category: _category.text,
        icon: _icon.text,
        afterHabitId: _after,
      );
    } else {
      saved = existing.copyWith(
        name: _name.text.trim(),
        description: _desc.text,
        frequency: _frequency,
        color: _color,
        kind: _kind,
        target: _kind == HabitKind.check ? 1 : target,
        unit: _unit.text,
        category: _category.text,
        icon: _icon.text,
        afterHabitId: _after,
        clearAfter: _after == null,
      );
      await repo.updateHabit(saved);
    }
    final reminders = ref.read(remindersProvider.notifier);
    if (_reminder == null) {
      await reminders.clear(saved.id);
    } else {
      final ok = await reminders.set(
          saved, _reminder!.hour, _reminder!.minute, l.reminderBody);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l.notificationsOff)));
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppLocalizations.of(c).deleteHabitTitle),
        content: Text(AppLocalizations.of(c).deleteHabitBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(AppLocalizations.of(c).cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(AppLocalizations.of(c).delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = ref.read(habitRepositoryProvider);
    final id = widget.habit!.id;
    final name = widget.habit!.name;
    final messenger = ScaffoldMessenger.of(context);
    final deletedAt = await repo.deleteHabit(id);
    await ref.read(remindersProvider.notifier).clear(id);
    if (mounted) Navigator.of(context).pop();
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('Deleted $name'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
            label: 'Undo', onPressed: () => repo.restoreHabit(id, deletedAt)),
      ));
  }

  Future<void> _archive() async {
    if (!widget.habit!.isArchived) {
      await ref.read(remindersProvider.notifier).clear(widget.habit!.id);
    }
    await ref
        .read(habitRepositoryProvider)
        .setArchived(widget.habit!.id, !widget.habit!.isArchived);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.habit != null;
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider);
    const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? l.editHabit : l.newHabit),
        actions: [
          if (editing)
            IconButton(
                tooltip: widget.habit!.isArchived ? l.unarchive : l.archive,
                onPressed: _archive,
                icon: Icon(widget.habit!.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined)),
          if (editing)
            IconButton(
                tooltip: l.delete,
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          if (!editing) ...[
            Text('Start from a template', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in habitTemplates)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: Text(t.icon),
                      label: Text(t.name),
                      onPressed: () => _applyTemplate(t),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          Row(children: [
            SizedBox(
              width: 72,
              child: TextFormField(
                controller: _icon,
                textAlign: TextAlign.center,
                maxLength: 2,
                decoration:
                    const InputDecoration(labelText: 'Icon', counterText: ''),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _name,
                autofocus: !editing,
                textCapitalization: TextCapitalization.sentences,
                decoration:
                    InputDecoration(labelText: l.name, hintText: l.nameHint),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l.nameRequired : null,
              ),
            ),
          ]),
          const SizedBox(height: 16),
          TextFormField(
            controller: _desc,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration:
                InputDecoration(labelText: l.descriptionOptional),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _category,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
                labelText: l.categoryOptional, hintText: 'Study, Health…'),
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final c in categories)
                ActionChip(
                    label: Text(c),
                    onPressed: () => setState(() => _category.text = c)),
            ]),
          ],
          const SizedBox(height: 16),
          Builder(builder: (context) {
            final others = [
              for (final h in ref.watch(habitsProvider).value ?? const <Habit>[])
                if (h.id != widget.habit?.id) h
            ];
            if (others.isEmpty) return const SizedBox.shrink();
            return DropdownButtonFormField<String?>(
              initialValue: others.any((h) => h.id == _after) ? _after : null,
              decoration: const InputDecoration(
                  labelText: 'Do this after… (habit stacking, optional)'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('No anchor')),
                for (final h in others)
                  DropdownMenuItem<String?>(value: h.id, child: Text(h.name)),
              ],
              onChanged: (v) => setState(() => _after = v),
            );
          }),
          const SizedBox(height: 24),
          Text(l.howTrack, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: HabitKind.check, label: Text(l.kindDone)),
              ButtonSegment(value: HabitKind.count, label: Text(l.kindCount)),
              ButtonSegment(value: HabitKind.duration, label: Text(l.kindMinutes)),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          if (_kind != HabitKind.check) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _target,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: _kind == HabitKind.duration
                          ? l.dailyTargetMinutes
                          : l.dailyTarget),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return (n == null || n < 1) ? '≥ 1' : null;
                  },
                ),
              ),
              if (_kind == HabitKind.count) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _unit,
                    decoration: InputDecoration(
                        labelText: l.unit, hintText: 'glasses, pages…'),
                  ),
                ),
              ],
            ]),
          ],
          const SizedBox(height: 24),
          Text(l.repeat, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<_Schedule>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Schedule.daily, label: Text(l.scheduleDaily)),
              ButtonSegment(value: _Schedule.weekdays, label: Text(l.scheduleWeekdays)),
              ButtonSegment(value: _Schedule.custom, label: Text(l.scheduleDays)),
              ButtonSegment(value: _Schedule.weekly, label: Text(l.scheduleWeekly)),
            ],
            selected: {_schedule},
            onSelectionChanged: (s) => setState(() => _schedule = s.first),
          ),
          if (_schedule == _Schedule.custom) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(dayNames[d - 1]),
                  selected: _days.contains(d),
                  onSelected: (on) => setState(() {
                    on ? _days.add(d) : _days.remove(d);
                  }),
                ),
            ]),
          ],
          if (_schedule == _Schedule.weekly) ...[
            const SizedBox(height: 12),
            Row(children: [
              IconButton.outlined(
                  onPressed: _weeklyN > 1 ? () => setState(() => _weeklyN--) : null,
                  icon: const Icon(Icons.remove)),
              Expanded(
                  child: Text(l.timesAWeekAnyDays(_weeklyN),
                      textAlign: TextAlign.center)),
              IconButton.outlined(
                  onPressed: _weeklyN < 7 ? () => setState(() => _weeklyN++) : null,
                  icon: const Icon(Icons.add)),
            ]),
          ],
          if (!kIsWeb) ...[
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.dailyReminder),
            subtitle: Text(_reminder == null
                ? l.off
                : l.everyDayAt(_reminder!.format(context))),
            value: _reminder != null,
            onChanged: (on) async {
              if (!on) return setState(() => _reminder = null);
              final t = await showTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 20, minute: 0));
              if (t != null) setState(() => _reminder = t);
            },
          ),
          if (_reminder != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  final t = await showTimePicker(
                      context: context, initialTime: _reminder!);
                  if (t != null) setState(() => _reminder = t);
                },
                child: Text(l.changeTime),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(l.colour, style: theme.textTheme.titleSmall),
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
          FilledButton(
              onPressed: _save,
              child: Text(editing ? l.saveChanges : l.createHabit)),
        ]),
      ),
    );
  }
}
