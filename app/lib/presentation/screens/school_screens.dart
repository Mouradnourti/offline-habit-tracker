import '../../l10n/extra.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/school.dart';
import '../../domain/stats.dart';
import '../providers.dart';

const _dayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];

String _pct(double v) => '${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1)}%';

Color _pctColor(BuildContext context, double v) => v >= 75
    ? Colors.green
    : v >= 50
        ? Colors.orange
        : Theme.of(context).colorScheme.error;

String _num(double v) =>
    v.truncateToDouble() == v ? v.toInt().toString() : v.toStringAsFixed(1);

// ---------------------------------------------------------------- grades

class GradesScreen extends ConsumerWidget {
  const GradesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final marks = ref.watch(marksProvider).value ?? const <Mark>[];
    final subjects = ref.watch(subjectAveragesProvider);
    final overall = overallAverage(subjects);

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Grades'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MarkFormScreen())),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add mark')),
      ),
      body: marks.isEmpty
          ? const Center(
              child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                      'Add your marks to see your average per subject and what '
                      'you need on the next exam.',
                      textAlign: TextAlign.center)))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(children: [
                    Text(overall == null ? '–' : _pct(overall),
                        style: theme.textTheme.displayMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onPrimaryContainer)),
                    const SizedBox(width: 16),
                    Expanded(
                        child: Text(
                            'overall average across ${subjects.length} '
                            '${subjects.length == 1 ? 'subject' : 'subjects'}',
                            style: TextStyle(
                                color: theme.colorScheme.onPrimaryContainer))),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Text('By subject',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final s in subjects)
                Card(
                  child: ListTile(
                    title: Text(s.subject),
                    subtitle: Text('${s.count} ${s.count == 1 ? 'mark' : 'marks'}'),
                    trailing: Text(_pct(s.percent),
                        style: theme.textTheme.titleMedium?.copyWith(
                            color: _pctColor(context, s.percent),
                            fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => SubjectMarksScreen(subject: s.subject))),
                  ),
                ),
            ]),
    );
  }
}

class SubjectMarksScreen extends ConsumerStatefulWidget {
  const SubjectMarksScreen({super.key, required this.subject});
  final String subject;

  @override
  ConsumerState<SubjectMarksScreen> createState() => _SubjectMarksScreenState();
}

class _SubjectMarksScreenState extends ConsumerState<SubjectMarksScreen> {
  final _target = TextEditingController(text: '70');
  final _nextWeight = TextEditingController(text: '2');

  @override
  void dispose() {
    _target.dispose();
    _nextWeight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final marks = [
      for (final m in ref.watch(marksProvider).value ?? const <Mark>[])
        if (m.subject == widget.subject) m
    ];
    final inputs = [
      for (final m in marks) MarkInput(m.subject, m.score, m.maxScore, m.weight)
    ];
    final avg = subjectAverages(inputs);

    final target = double.tryParse(_target.text.replaceAll(',', '.'));
    final w = int.tryParse(_nextWeight.text);
    final need = (target == null || w == null)
        ? null
        : neededOnNext(marks: inputs, targetPercent: target, nextWeight: w);

    String needText() {
      if (need == null) return 'Enter a target and a weight.';
      if (need <= 0) return 'You are already safe: any result keeps you at ${_pct(target!)}.';
      if (need > 100) {
        return 'Out of reach with this weight: you would need ${_pct(need)}.';
      }
      return 'You need ${_pct(need)} on the next one.';
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.subject)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (avg.isNotEmpty)
          Text('Average ${_pct(avg.first.percent)}',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        for (final m in marks)
          Card(
            child: ListTile(
              title: Text(m.title.isEmpty ? 'Mark' : m.title),
              subtitle: Text('${m.date} · weight ${m.weight}'),
              trailing: Text('${_num(m.score)} / ${_num(m.maxScore)}',
                  style: theme.textTheme.titleMedium),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => MarkFormScreen(mark: m))),
            ),
          ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('What do I need?',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _target,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        labelText: 'Target average', suffixText: '%'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _nextWeight,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration:
                        const InputDecoration(labelText: 'Next exam weight'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(needText(),
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class MarkFormScreen extends ConsumerStatefulWidget {
  const MarkFormScreen({super.key, this.mark});
  final Mark? mark;

  @override
  ConsumerState<MarkFormScreen> createState() => _MarkFormScreenState();
}

class _MarkFormScreenState extends ConsumerState<MarkFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.mark?.subject);
  late final _title = TextEditingController(text: widget.mark?.title);
  late final _score = TextEditingController(
      text: widget.mark == null ? '' : _num(widget.mark!.score));
  late final _max = TextEditingController(
      text: widget.mark == null ? '20' : _num(widget.mark!.maxScore));
  late final _weight =
      TextEditingController(text: '${widget.mark?.weight ?? 1}');
  late String _date = widget.mark?.date ?? dateKey(DateTime.now());

  @override
  void dispose() {
    _subject.dispose();
    _title.dispose();
    _score.dispose();
    _max.dispose();
    _weight.dispose();
    super.dispose();
  }

  double _d(TextEditingController c) =>
      double.parse(c.text.replaceAll(',', '.'));

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: parseDateKey(_date),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
    );
    if (d != null) setState(() => _date = dateKey(d));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final m = widget.mark;
    if (m == null) {
      await repo.createMark(
          subject: _subject.text,
          title: _title.text,
          score: _d(_score),
          maxScore: _d(_max),
          weight: int.parse(_weight.text),
          date: _date);
    } else {
      await repo.updateMark(m.copyWith(
          subject: _subject.text,
          title: _title.text,
          score: _d(_score),
          maxScore: _d(_max),
          weight: int.parse(_weight.text),
          date: _date));
    }
    if (mounted) Navigator.of(context).pop();
  }

  String? _positive(String? v) {
    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
    return (n == null || n < 0) ? 'Enter a number' : null;
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.mark != null;
    final subjects = {
      for (final m in ref.watch(marksProvider).value ?? const <Mark>[]) m.subject
    }.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit mark' : 'New mark'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(habitRepositoryProvider).deleteMark(widget.mark!.id);
                  if (context.mounted) Navigator.of(context).pop();
                }),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _subject,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Subject'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter a subject' : null,
          ),
          if (subjects.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final s in subjects)
                  ActionChip(
                      label: Text(s),
                      onPressed: () => setState(() => _subject.text = s)),
              ]),
            ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'What was it? (optional)', hintText: 'Midterm'),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _score,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Your score'),
                validator: _positive,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _max,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Out of'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                  return (n == null || n <= 0) ? 'More than 0' : null;
                },
              ),
            ),
          ]),
          const SizedBox(height: 16),
          TextFormField(
            controller: _weight,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Weight',
                helperText: 'A final can count 3, a quiz 1.'),
            validator: (v) {
              final n = int.tryParse(v ?? '');
              return (n == null || n < 1 || n > 100) ? 'Between 1 and 100' : null;
            },
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(_date),
            onTap: _pickDate,
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(tr(context, 'Save'))),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- timetable

class TimetableScreen extends ConsumerWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lessons = ref.watch(lessonsProvider).value ?? const <Lesson>[];
    final today = DateTime.now().weekday;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Timetable')), actions: [
        if (!kIsWeb)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(children: [
            Text(tr(context, 'Remind me')),
            Switch(
              value: ref.watch(classRemindersProvider),
              onChanged: (v) async {
                if (v) {
                  final ok = await ref.read(reminderServiceProvider).requestPermission();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Notifications are turned off for this app.')));
                    return;
                  }
                }
                ref.read(classRemindersProvider.notifier).set(v);
              },
            ),
          ]),
          ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LessonFormScreen())),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add class')),
      ),
      body: lessons.isEmpty
          ? const Center(
              child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                      'Add your weekly classes. The Study tab then shows what is next today.',
                      textAlign: TextAlign.center)))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
              for (var d = 1; d <= 7; d++)
                if (lessons.any((l) => l.weekday == d)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 6),
                    child: Text(_dayNames[d - 1] + (d == today ? '  ·  today' : ''),
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: d == today ? theme.colorScheme.primary : null)),
                  ),
                  for (final l in lessons.where((l) => l.weekday == d))
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.schedule),
                        title: Text(l.subject),
                        subtitle: Text(
                            '${formatMinutes(l.startMin)} – ${formatMinutes(l.endMin)}'
                            '${l.room.isEmpty ? '' : '  ·  ${l.room}'}'),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => LessonFormScreen(lesson: l))),
                      ),
                    ),
                ],
            ]),
    );
  }
}

class LessonFormScreen extends ConsumerStatefulWidget {
  const LessonFormScreen({super.key, this.lesson});
  final Lesson? lesson;

  @override
  ConsumerState<LessonFormScreen> createState() => _LessonFormScreenState();
}

class _LessonFormScreenState extends ConsumerState<LessonFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.lesson?.subject);
  late final _room = TextEditingController(text: widget.lesson?.room);
  late int _weekday = widget.lesson?.weekday ?? DateTime.now().weekday;
  late int _start = widget.lesson?.startMin ?? 9 * 60;
  late int _end = widget.lesson?.endMin ?? 10 * 60;

  @override
  void dispose() {
    _subject.dispose();
    _room.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final cur = start ? _start : _end;
    final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60));
    if (t == null) return;
    setState(() {
      final m = t.hour * 60 + t.minute;
      if (start) {
        _start = m;
        if (_end <= _start) _end = (_start + 60).clamp(0, 24 * 60);
      } else {
        _end = m;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final l = widget.lesson;
      if (l == null) {
        await repo.createLesson(
            subject: _subject.text,
            weekday: _weekday,
            startMin: _start,
            endMin: _end,
            room: _room.text);
      } else {
        await repo.updateLesson(l.copyWith(
            subject: _subject.text,
            weekday: _weekday,
            startMin: _start,
            endMin: _end,
            room: _room.text));
      }
      if (mounted) Navigator.of(context).pop();
    } on ArgumentError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.lesson != null;
    final subjects = {
      for (final l in ref.watch(lessonsProvider).value ?? const <Lesson>[]) l.subject
    }.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit class' : 'New class'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(habitRepositoryProvider).deleteLesson(widget.lesson!.id);
                  if (context.mounted) Navigator.of(context).pop();
                }),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _subject,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Subject'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter a subject' : null,
          ),
          if (subjects.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final s in subjects)
                  ActionChip(
                      label: Text(s),
                      onPressed: () => setState(() => _subject.text = s)),
              ]),
            ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _weekday,
            decoration: const InputDecoration(labelText: 'Day'),
            items: [
              for (var d = 1; d <= 7; d++)
                DropdownMenuItem(value: d, child: Text(_dayNames[d - 1])),
            ],
            onChanged: (v) => setState(() => _weekday = v ?? _weekday),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(formatMinutes(_start)),
                subtitle: Text(tr(context, 'Starts')),
                onTap: () => _pick(true),
              ),
            ),
            Expanded(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(formatMinutes(_end)),
                subtitle: Text(tr(context, 'Ends')),
                onTap: () => _pick(false),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextFormField(
            controller: _room,
            decoration:
                const InputDecoration(labelText: 'Room (optional)', hintText: 'B2'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: Text(tr(context, 'Save'))),
        ]),
      ),
    );
  }
}
