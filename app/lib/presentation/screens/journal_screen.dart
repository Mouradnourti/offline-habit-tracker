import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Every daily note, newest first.
class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = [
      for (final l in ref.watch(logsProvider).value ?? const [])
        if (l.note.trim().isNotEmpty) l
    ]..sort((a, b) => b.date.compareTo(a.date));
    final names = {
      for (final h in ref.watch(habitsProvider).value ?? const []) h.id: h.name
    };
    final shown = logs.where((l) => names.containsKey(l.habitId)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Journal')),
      body: shown.isEmpty
          ? const Center(
              child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                      'No notes yet. Add one from the daily log (the note icon).',
                      textAlign: TextAlign.center)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: shown.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final l = shown[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${l.date} · ${names[l.habitId]}',
                          style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 6),
                      Text(l.note),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
