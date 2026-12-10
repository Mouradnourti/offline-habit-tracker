import '../../l10n/extra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/challenges.dart';
import '../providers.dart';
import '../theme.dart';

/// Active challenges and a catalog to join new ones.
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(challengesProvider);
    final active = [for (final e in entries) if (!e.progress.over || !e.progress.finished) e];
    final activeTitles = {for (final e in entries) if (!e.progress.over) e.goal.title};

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Challenges'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        if (active.isNotEmpty) ...[
          Text('Your challenges',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final e in active) ...[
            _ActiveCard(entry: e),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),
        ],
        Text('Join a challenge',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final t in challengeCatalog)
          Card(
            child: ListTile(
              leading: Text(t.emoji, style: const TextStyle(fontSize: 28)),
              title: Text(t.title),
              subtitle: Text(t.blurb),
              trailing: activeTitles.contains(t.title)
                  ? const Chip(label: Text('Joined'))
                  : FilledButton.tonal(
                      onPressed: () => _join(context, ref, t),
                      child: Text(tr(context, 'Start'))),
            ),
          ),
      ]),
    );
  }

  Future<void> _join(
      BuildContext context, WidgetRef ref, ChallengeTemplate t) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(habitRepositoryProvider).startChallenge(t);
    messenger.showSnackBar(SnackBar(
        content: Text('Challenge started. "${t.habitName}" is on your Today list.')));
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.entry});
  final ChallengeEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = entry.progress;
    final color = entry.habit == null
        ? theme.colorScheme.primary
        : habitColor(entry.habit!.color);
    final status = p.finished
        ? ('Complete! 🎉', Colors.green)
        : p.over
            ? ('Ended', Colors.grey)
            : !p.reachable
                ? ('Out of reach, keep going anyway', Colors.orange)
                : p.missed > 0
                    ? ('${p.missed} missed, still on', theme.colorScheme.primary)
                    : ('Perfect so far', theme.colorScheme.primary);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry.goal.title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
                minHeight: 10,
                value: p.fraction,
                color: color,
                backgroundColor: theme.colorScheme.surfaceContainerHighest),
          ),
          const SizedBox(height: 8),
          Text('${p.done} of ${p.total} days'
              '${p.finished || p.over ? '' : '  ·  ${p.daysLeft + 1} days left'}'),
          Text(status.$1,
              style: TextStyle(color: status.$2, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
