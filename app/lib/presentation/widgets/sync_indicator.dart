import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/sync/sync_coordinator.dart';
import '../providers.dart';

/// Always-visible sync state: Synced / Syncing / Offline (+ pending count).
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncStateProvider).value ?? const SyncState();
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    final scheme = Theme.of(context).colorScheme;

    late final String label;
    late final IconData icon;
    late final Color color;
    var spinning = false;

    switch (state.phase) {
      case SyncPhase.syncing:
        label = 'Syncing';
        icon = Icons.sync;
        color = scheme.primary;
        spinning = true;
      case SyncPhase.offline:
        label = pending > 0 ? 'Offline · $pending pending' : 'Offline';
        icon = Icons.cloud_off_outlined;
        color = scheme.outline;
      case SyncPhase.error:
        label = 'Sync failed · retrying';
        icon = Icons.error_outline;
        color = scheme.error;
      case SyncPhase.signedOut:
        label = 'Local only';
        icon = Icons.phone_android;
        color = scheme.outline;
      case SyncPhase.idle:
        label = pending > 0 ? '$pending pending' : 'Synced';
        icon = pending > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined;
        color = pending > 0 ? scheme.tertiary : const Color(0xFF3FA34D);
    }

    return Tooltip(
      message: 'Tap to sync now',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => ref.read(syncCoordinatorProvider).requestSync(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            spinning
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: color))
                : Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ]),
        ),
      ),
    );
  }
}
