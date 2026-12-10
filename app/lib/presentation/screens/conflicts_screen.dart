import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/conflict_repository.dart';
import '../providers.dart';

/// Shows edits that lost last-write-wins to a newer change from another device
/// and lets the user keep the server's version or restore their own.
class ConflictsScreen extends ConsumerWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(conflictsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Sync conflicts')),
      body: items.isEmpty
          ? const Center(child: Text('No conflicts. Everything is in agreement.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'These edits were made offline, but a newer change from another '
                  'device won. The newer version is already applied. Keep it, or '
                  'restore yours.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                for (final c in items) ...[
                  _ConflictCard(item: c),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _ConflictCard extends ConsumerWidget {
  const _ConflictCard({required this.item});
  final ConflictItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(conflictRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final diffs = item.fields.where((f) => f.differs).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (final f in diffs) ...[
            Text(f.label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _Side('Yours', f.mine, scheme.tertiaryContainer)),
              const SizedBox(width: 8),
              Expanded(child: _Side('Newer', f.server, scheme.primaryContainer)),
            ]),
            const SizedBox(height: 10),
          ],
          if (diffs.isEmpty)
            const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('Only the edit time differed.')),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
              onPressed: () => repo.keepServer(item),
              child: const Text('Keep newer'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                await repo.keepMine(item);
                ref.read(syncCoordinatorProvider).requestSync();
              },
              child: const Text('Restore mine'),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(value.isEmpty ? '(empty)' : value),
        ]),
      );
}
