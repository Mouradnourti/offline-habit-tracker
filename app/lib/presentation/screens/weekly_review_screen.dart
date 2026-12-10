import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/review.dart';
import '../providers.dart';

/// "This week vs last week" with the strongest and weakest habit.
class WeeklyReviewScreen extends ConsumerWidget {
  const WeeklyReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(weekReviewProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final up = r.delta > 0, same = r.delta == 0;
    final line = r.thisWeek == 0 && r.lastWeek == 0
        ? 'Log a few habits and your review will appear here.'
        : same
            ? 'Same as last week. Steady.'
            : up
                ? 'Up ${r.delta} on last week. Nice momentum.'
                : 'Down ${-r.delta} on last week. A small restart is enough.';

    Widget habitTile(String label, HabitWeek? w, IconData icon, Color c) => w == null
        ? const SizedBox.shrink()
        : Card(
            child: ListTile(
              leading: Icon(icon, color: c),
              title: Text(w.name),
              subtitle: Text('$label · ${w.done} of ${w.possible} so far'),
              trailing: Text('${(w.rate * 100).round()}%',
                  style: theme.textTheme.titleMedium),
            ),
          );

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly review')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${r.thisWeek}',
                    style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.onPrimaryContainer)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text('completions this week\n(${r.lastWeek} last week)',
                        style: TextStyle(color: scheme.onPrimaryContainer))),
                Icon(
                    same
                        ? Icons.trending_flat
                        : up
                            ? Icons.trending_up
                            : Icons.trending_down,
                    size: 36,
                    color: scheme.onPrimaryContainer),
              ]),
              const SizedBox(height: 12),
              Text(line, style: TextStyle(color: scheme.onPrimaryContainer)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        habitTile('Strongest', r.best, Icons.local_fire_department_rounded,
            Colors.orange),
        habitTile('Needs attention', r.worst, Icons.flag_outlined, scheme.error),
      ]),
    );
  }
}
