import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/sync/sync_coordinator.dart';
import '../providers.dart';

/// Detailed sync state with a manual "sync now".
class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncStateProvider).value ?? const SyncState();
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    final conflicts = ref.watch(conflictsProvider).value?.length ?? 0;
    final signedIn = ref.watch(sessionProvider) == true;
    final report = state.lastReport;

    String when(DateTime? t) => t == null
        ? 'never'
        : t.toLocal().toString().split('.').first;

    Widget row(String k, String v) => ListTile(
        dense: true,
        title: Text(k),
        trailing: Text(v, style: Theme.of(context).textTheme.bodyMedium));

    return Scaffold(
      appBar: AppBar(title: const Text('Sync status')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Column(children: [
            row('State', switch (state.phase) {
              SyncPhase.idle => 'Up to date',
              SyncPhase.syncing => 'Syncing…',
              SyncPhase.offline => 'Offline (will retry)',
              SyncPhase.error => 'Error (retrying)',
              SyncPhase.signedOut => 'Local only',
            }),
            row('Account', signedIn ? 'Signed in' : 'Not signed in'),
            row('Last sync', when(state.lastSyncedAt)),
            row('Waiting to upload', '$pending'),
            row('Conflicts to review', '$conflicts'),
            if (report != null) ...[
              row('Last run: uploaded', '${report.pushed}'),
              row('Last run: downloaded', '${report.pulled}'),
              row('Last run: overwritten', '${report.overwrittenLocalEdits}'),
              row('Last run: rejected', '${report.rejected}'),
            ],
            if (state.retryAttempt > 0) row('Retry attempt', '${state.retryAttempt}'),
          ]),
        ),
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Last error: ${state.error}'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: signedIn
              ? () => ref.read(syncCoordinatorProvider).requestSync()
              : null,
          icon: const Icon(Icons.sync),
          label: Text(signedIn ? 'Sync now' : 'Sign in to sync'),
        ),
      ]),
    );
  }
}
