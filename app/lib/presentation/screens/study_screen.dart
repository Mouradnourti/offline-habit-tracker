import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/planner.dart';
import '../../domain/srs.dart';
import '../../domain/stats.dart';
import '../providers.dart';
import '../theme.dart';

/// Study hub: today's card review, exam planner and the card library.
class StudyScreen extends ConsumerWidget {
  const StudyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final due = ref.watch(dueCardsProvider);
    final cards = ref.watch(cardsProvider).value ?? const <Flashcard>[];
    final exams = ref.watch(examsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Study')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        _ReviewCard(dueCount: due.length, total: cards.length),
        const SizedBox(height: 20),
        _SectionHeader(
          title: 'Exams',
          actionLabel: 'Add exam',
          onAction: () => _open(context, const ExamFormScreen()),
        ),
        if (exams.isEmpty)
          const _Hint(
              'Add an exam date and how many hours you want to study. '
              'You get a daily target that adapts as the days pass.')
        else
          for (final e in exams) ...[
            _ExamCard(entry: e),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 12),
        _SectionHeader(
          title: 'Flashcards',
          actionLabel: 'Add card',
          onAction: () => _open(context, const CardFormScreen()),
        ),
        if (cards.isEmpty)
          const _Hint(
              'Make cards for anything you need to remember. The app shows '
              'each one again just before you would forget it.')
        else ...[
          for (final d in _decks(cards)) _DeckTile(deck: d),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${cards.length} cards in total',
                style: theme.textTheme.bodySmall),
          ),
        ],
      ]),
    );
  }

  static void _open(BuildContext context, Widget page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}

class _Deck {
  _Deck(this.name, this.cards, this.due);
  final String name;
  final List<Flashcard> cards;
  final int due;
}

List<_Deck> _decks(List<Flashcard> cards) {
  final today = dateKey(DateTime.now());
  final by = <String, List<Flashcard>>{};
  for (final c in cards) {
    by.putIfAbsent(c.deck, () => []).add(c);
  }
  final names = by.keys.toList()..sort();
  return [
    for (final n in names)
      _Deck(
          n,
          by[n]!,
          by[n]!.where((c) => c.due.compareTo(today) <= 0).length),
  ];
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(
      {required this.title, required this.actionLabel, required this.onAction});
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(
              child: Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700))),
          TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add, size: 18),
              label: Text(actionLabel)),
        ]),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.dueCount, required this.total});
  final int dueCount;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              dueCount == 0
                  ? (total == 0 ? 'No cards yet' : 'All caught up')
                  : '$dueCount ${dueCount == 1 ? 'card' : 'cards'} to review',
              style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer)),
          const SizedBox(height: 4),
          Text(
              dueCount == 0
                  ? (total == 0
                      ? 'Add your first flashcard below.'
                      : 'Nothing is due today. Come back tomorrow.')
                  : 'A few minutes a day beats a long cram.',
              style: TextStyle(color: scheme.onPrimaryContainer)),
          if (dueCount > 0) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const ReviewScreen())),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Start review'),
            ),
          ],
        ]),
      ),
    );
  }
}

class _DeckTile extends StatelessWidget {
  const _DeckTile({required this.deck});
  final _Deck deck;

  @override
  Widget build(BuildContext context) {
    final name = deck.name.isEmpty ? 'General' : deck.name;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.style_outlined),
        title: Text(name),
        subtitle: Text(deck.due == 0
            ? '${deck.cards.length} cards'
            : '${deck.cards.length} cards · ${deck.due} due'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => DeckScreen(deck: deck.name))),
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.entry});
  final ExamEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = entry.goal;
    final p = entry.plan;
    final done = (g.targetValue - p.remainingMinutes).clamp(0, g.targetValue);
    final fraction = g.targetValue == 0 ? 0.0 : done / g.targetValue;
    final color = entry.habit == null
        ? theme.colorScheme.primary
        : habitColor(entry.habit!.color);

    final (label, chipColor) = switch (p.status) {
      ExamStatus.done => ('Ready', Colors.green),
      ExamStatus.onTrack => ('On track', theme.colorScheme.primary),
      ExamStatus.behind => ('Behind', Colors.orange),
      ExamStatus.passed => ('Passed', Colors.grey),
    };
    final when = p.daysLeft < 0
        ? '${-p.daysLeft} days ago'
        : p.daysLeft == 0
            ? 'Today'
            : p.daysLeft == 1
                ? 'Tomorrow'
                : 'in ${p.daysLeft} days';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ExamFormScreen(exam: g))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(g.title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: chipColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(label,
                    style: TextStyle(
                        color: chipColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 2),
            Text('${g.deadline} · $when', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                  minHeight: 10,
                  value: fraction.toDouble(),
                  color: color,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest),
            ),
            const SizedBox(height: 8),
            Text('${_hm(done)} of ${_hm(g.targetValue)} studied'),
            if (p.status == ExamStatus.onTrack || p.status == ExamStatus.behind)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    'Today\'s target: ${_hm(p.dailyMinutes)}'
                    '${entry.habit == null ? '' : ' of ${entry.habit!.name}'}',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ),
    );
  }
}

String _hm(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

// ---------------------------------------------------------------- exam form

class ExamFormScreen extends ConsumerStatefulWidget {
  const ExamFormScreen({super.key, this.exam});
  final Goal? exam;

  @override
  ConsumerState<ExamFormScreen> createState() => _ExamFormScreenState();
}

class _ExamFormScreenState extends ConsumerState<ExamFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.exam?.title);
  late final _hours = TextEditingController(
      text: widget.exam == null ? '' : '${widget.exam!.targetValue / 60}'
          .replaceAll(RegExp(r'\.0$'), ''));
  late String? _date = widget.exam?.deadline;
  late String? _habitId = widget.exam?.habitId;

  @override
  void dispose() {
    _title.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate:
          _date == null ? now.add(const Duration(days: 14)) : parseDateKey(_date!),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) setState(() => _date = dateKey(d));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_date == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pick the exam date.')));
      return;
    }
    final repo = ref.read(habitRepositoryProvider);
    var habitId = _habitId;
    // A plan needs a "minutes" habit to read study time from; make one if none.
    if (habitId == null) {
      final habits = ref.read(habitsProvider).value ?? const <Habit>[];
      final existing = habits.where((h) => h.kind == HabitKind.duration);
      habitId = existing.isNotEmpty
          ? existing.first.id
          : (await repo.createHabit(
                  name: 'Study',
                  kind: HabitKind.duration,
                  target: 30,
                  unit: 'min',
                  category: 'Study',
                  icon: '📚'))
              .id;
    }
    final minutes = (double.parse(_hours.text.replaceAll(',', '.')) * 60).round();
    final e = widget.exam;
    if (e == null) {
      await repo.createGoal(
          title: _title.text,
          habitId: habitId,
          unit: examUnit,
          targetValue: minutes,
          deadline: _date);
    } else {
      await repo.updateGoal(e.copyWith(
          title: _title.text,
          targetValue: minutes,
          habitId: habitId,
          deadline: _date));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final habits = (ref.watch(habitsProvider).value ?? const <Habit>[])
        .where((h) => h.kind == HabitKind.duration)
        .toList();
    final editing = widget.exam != null;
    if (_habitId != null && habits.every((h) => h.id != _habitId)) _habitId = null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit exam' : 'New exam'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final repo = ref.read(habitRepositoryProvider);
                  await repo.deleteGoal(widget.exam!.id);
                  if (context.mounted) Navigator.of(context).pop();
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
                labelText: 'Exam', hintText: 'Organic chemistry final'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(_date ?? 'Exam date'),
            subtitle: const Text('Tap to choose'),
            onTap: _pickDate,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _hours,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Hours you want to study in total', suffixText: 'h'),
            validator: (v) {
              final n = double.tryParse((v ?? '').replaceAll(',', '.'));
              return (n == null || n <= 0 || n > 2000) ? 'Enter hours' : null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: _habitId,
            decoration: const InputDecoration(
                labelText: 'Count study time from',
                helperText:
                    'Minutes you log on this habit count towards the exam.'),
            items: [
              const DropdownMenuItem(
                  value: null, child: Text('My first minutes habit')),
              for (final h in habits)
                DropdownMenuItem(value: h.id, child: Text(h.name)),
            ],
            onChanged: (v) => setState(() => _habitId = v),
          ),
          const SizedBox(height: 28),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- cards

class DeckScreen extends ConsumerWidget {
  const DeckScreen({super.key, required this.deck});
  final String deck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateKey(DateTime.now());
    final cards = [
      for (final c in ref.watch(cardsProvider).value ?? const <Flashcard>[])
        if (c.deck == deck) c
    ];
    return Scaffold(
      appBar: AppBar(title: Text(deck.isEmpty ? 'General' : deck)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => CardFormScreen(deck: deck))),
        icon: const Icon(Icons.add),
        label: const Text('Add card'),
      ),
      body: cards.isEmpty
          ? const Center(child: Text('No cards in this deck.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final c = cards[i];
                final isDue = c.due.compareTo(today) <= 0;
                return Card(
                  child: ListTile(
                    title: Text(c.front, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(c.back, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(isDue ? 'Due' : 'in ${_until(c.due, today)}',
                        style: TextStyle(
                            color: isDue
                                ? Theme.of(context).colorScheme.primary
                                : null,
                            fontWeight: isDue ? FontWeight.w600 : null)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => CardFormScreen(card: c))),
                  ),
                );
              }),
    );
  }

  static String _until(String due, String today) => shortInterval(
      parseDateKey(due).difference(parseDateKey(today)).inDays.clamp(1, 36500));
}

class CardFormScreen extends ConsumerStatefulWidget {
  const CardFormScreen({super.key, this.card, this.deck = ''});
  final Flashcard? card;
  final String deck;

  @override
  ConsumerState<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends ConsumerState<CardFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _front = TextEditingController(text: widget.card?.front);
  late final _back = TextEditingController(text: widget.card?.back);
  late final _deck = TextEditingController(text: widget.card?.deck ?? widget.deck);

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    _deck.dispose();
    super.dispose();
  }

  Future<void> _save({bool another = false}) async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(habitRepositoryProvider);
    final c = widget.card;
    if (c == null) {
      await repo.createCard(
          front: _front.text, back: _back.text, deck: _deck.text);
    } else {
      await repo.updateCard(
          c.copyWith(front: _front.text, back: _back.text, deck: _deck.text));
    }
    if (!mounted) return;
    if (another) {
      _front.clear();
      _back.clear();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Card added')));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.card != null;
    final decks = {
      for (final c in ref.watch(cardsProvider).value ?? const <Flashcard>[])
        if (c.deck.isNotEmpty) c.deck
    }.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit card' : 'New card'),
        actions: [
          if (editing)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(habitRepositoryProvider).deleteCard(widget.card!.id);
                  if (context.mounted) Navigator.of(context).pop();
                }),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          TextFormField(
            controller: _deck,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Deck (subject)', hintText: 'Biology'),
          ),
          if (decks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                for (final d in decks)
                  ActionChip(
                      label: Text(d), onPressed: () => setState(() => _deck.text = d)),
              ]),
            ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _front,
            minLines: 2,
            maxLines: 6,
            maxLength: 4000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Front (question)', alignLabelWithHint: true),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter the question' : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _back,
            minLines: 2,
            maxLines: 6,
            maxLength: 4000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Back (answer)', alignLabelWithHint: true),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter the answer' : null,
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => _save(), child: const Text('Save')),
          if (!editing) ...[
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: () => _save(another: true),
                child: const Text('Save and add another')),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- review

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  /// Snapshot of today's queue; "Again" cards are re-queued at the end.
  late final List<String> _queue = [
    for (final c in ref.read(dueCardsProvider)) c.id
  ];
  late final int _initial = _queue.length;
  var _answered = 0;
  var _revealed = false;

  Flashcard? _current() {
    if (_queue.isEmpty) return null;
    final cards = ref.read(cardsProvider).value ?? const <Flashcard>[];
    for (final c in cards) {
      if (c.id == _queue.first) return c;
    }
    return null;
  }

  Future<void> _answer(Flashcard card, Grade grade) async {
    await ref.read(habitRepositoryProvider).reviewCard(card.id, grade);
    setState(() {
      final id = _queue.removeAt(0);
      _answered++;
      if (grade == Grade.again) _queue.add(id);
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when the card list changes (e.g. a card deleted elsewhere).
    ref.watch(cardsProvider);
    while (_queue.isNotEmpty && _current() == null) {
      _queue.removeAt(0);
    }
    final theme = Theme.of(context);
    final card = _current();

    if (card == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Review')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.check_circle_rounded,
                  size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Session complete',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(_initial == 0
                  ? 'Nothing was due.'
                  : 'You reviewed $_initial ${_initial == 1 ? 'card' : 'cards'}.'),
              const SizedBox(height: 24),
              FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done')),
            ]),
          ),
        ),
      );
    }

    final preview = previewDays(
        CardSchedule(
            ease: card.ease,
            intervalDays: card.intervalDays,
            reps: card.reps,
            lapses: card.lapses,
            due: card.due),
        dateKey(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: Text(card.deck.isEmpty ? 'Review' : card.deck),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
              value: _initial == 0 ? 1 : _answered / (_answered + _queue.length)),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Expanded(
              child: Card(
                child: SizedBox.expand(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _revealed = true),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(card.front,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall),
                            if (_revealed) ...[
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Divider()),
                              Text(card.back,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                      color: theme.colorScheme.primary)),
                            ] else
                              Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: Text('Tap to show the answer',
                                    style: theme.textTheme.bodySmall),
                              ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!_revealed)
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () => setState(() => _revealed = true),
                      child: const Text('Show answer')))
            else
              Row(children: [
                for (final g in Grade.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FilledButton.tonal(
                        onPressed: () => _answer(card, g),
                        style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12)),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(switch (g) {
                            Grade.again => 'Again',
                            Grade.hard => 'Hard',
                            Grade.good => 'Good',
                            Grade.easy => 'Easy',
                          }),
                          Text(shortInterval(preview[g]!),
                              style: theme.textTheme.labelSmall),
                        ]),
                      ),
                    ),
                  ),
              ]),
          ]),
        ),
      ),
    );
  }
}
