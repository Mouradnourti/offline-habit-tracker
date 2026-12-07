import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../theme.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(summariesProvider).value ?? const [];
    final rates = [for (final s in items) s.rate(_days)].whereType<double>().toList();
    final overall = rates.isEmpty ? null : rates.reduce((a, b) => a + b) / rates.length;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Stats')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('Last 7 days')),
            ButtonSegment(value: 30, label: Text('Last 30 days')),
          ],
          selected: {_days},
          onSelectionChanged: (s) => setState(() => _days = s.first),
        ),
        const SizedBox(height: 16),
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Text(overall == null ? '–' : '${(overall * 100).round()}%',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer)),
              const SizedBox(width: 16),
              Expanded(
                child: Text('overall completion over the last $_days days',
                    style: TextStyle(color: scheme.onPrimaryContainer)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        if (items.isEmpty)
          const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('Add a habit to see stats.'))),
        for (final s in items) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.habit.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: s.rate(_days) ?? 0,
                    color: habitColor(s.habit.color),
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(s.rate(_days) == null
                      ? 'No scheduled days yet'
                      : '${(s.rate(_days)! * 100).round()}% completed'),
                  Text('🔥 ${s.streak} now · ${s.longest} best'),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}
