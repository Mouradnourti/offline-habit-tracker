import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Archived habits keep their history; restore them any time.
class ArchiveScreen extends ConsumerWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(archivedHabitsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Archived habits')),
      body: items.isEmpty
          ? const Center(child: Text('Nothing archived.'))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final h in items)
                Card(
                  child: ListTile(
                    leading: Text(h.icon.isEmpty ? '•' : h.icon,
                        style: const TextStyle(fontSize: 22)),
                    title: Text(h.name),
                    subtitle: h.category.isEmpty ? null : Text(h.category),
                    trailing: TextButton(
                      onPressed: () => ref
                          .read(habitRepositoryProvider)
                          .setArchived(h.id, false),
                      child: const Text('Restore'),
                    ),
                  ),
                ),
            ]),
    );
  }
}
