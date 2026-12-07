import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/stats.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/sync_indicator.dart';
import 'account_screen.dart';
import 'daily_log_screen.dart';
import 'habit_form_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A local write triggers a sync attempt (single-flight inside the coordinator).
    ref.listen(pendingCountProvider, (prev, next) {
      final n = next.value ?? 0;
      if (n > 0 && n != (prev?.value ?? 0)) {
        ref.read(syncCoordinatorProvider).requestSync();
      }
    });

    final summaries = ref.watch(summariesProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Today'),
        actions: [
          const SyncIndicator(),
          IconButton(
            tooltip: 'Daily log',
            icon: const Icon(Icons.edit_calendar_outlined),
            onPressed: () => _push(context, const DailyLogScreen()),
          ),
          IconButton(
            tooltip: 'Stats',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => _push(context, const StatsScreen()),
          ),
          IconButton(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => _push(context, const AccountScreen()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _push(context, const HabitFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('New habit'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(syncCoordinatorProvider).requestSync();
        },
        child: summaries.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(children: [
            Padding(padding: const EdgeInsets.all(24), child: Text('Error: $e'))
          ]),
          data: (items) {
            if (items.isEmpty) return const _EmptyState();
            final done = items.where((s) => s.doneToday).length;
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: items.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      '${_weekday(now)}, ${now.day}/${now.month}  ·  $done of ${items.length} done',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  );
                }
                return _HabitCard(summary: items[i - 1]);
              },
            );
          },
        ),
      ),
    );
  }

  static void _push(BuildContext c, Widget w) =>
      Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

  static String _weekday(DateTime d) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
}

class _HabitCard extends ConsumerWidget {
  const _HabitCard({required this.summary});
  final HabitSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = summary.habit;
    final color = habitColor(h.color);
    final done = summary.doneToday;
    final scheduled = isScheduled(h.frequency, summary.today);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => HabitFormScreen(habit: h))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(children: [
            Container(
                width: 6,
                height: 44,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(children: [
                  Icon(Icons.local_fire_department_rounded,
                      size: 16,
                      color: summary.streak > 0 ? Colors.orange : Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                      '${summary.streak} day streak'
                      '${h.frequency == 'weekdays' ? '  ·  weekdays' : ''}',
                      style: Theme.of(context).textTheme.bodySmall),
                ]),
              ]),
            ),
            IconButton.filledTonal(
              tooltip: done ? 'Mark not done' : 'Mark done',
              isSelected: done,
              style: IconButton.styleFrom(
                backgroundColor: done ? color : null,
                foregroundColor: done ? Colors.white : null,
              ),
              icon: Icon(done ? Icons.check_rounded : Icons.circle_outlined),
              onPressed: scheduled || done
                  ? () => ref.read(habitRepositoryProvider).setLog(
                      habitId: h.id,
                      date: dateKey(summary.today),
                      completed: !done)
                  : null,
            ),
          ]),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // ListView so pull-to-refresh still works on an empty list.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.spa_outlined, size: 72, color: scheme.primary),
                const SizedBox(height: 16),
                Text('No habits yet',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Add your first habit or study goal.\nIt is saved on this device, even offline.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

