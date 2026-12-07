import '../models.dart';

enum Resolution {
  /// Local row is newer: leave it (it stays pending and will be pushed).
  keepLocal,

  /// Remote row wins; store it as synced.
  takeRemote,

  /// Remote row wins and it replaced an unsynced local edit with different
  /// content; store it with [SyncStatus.conflict] so the loss is visible.
  takeRemoteAsConflict,
}

/// Last-write-wins on `updatedAt`. Ties go to the remote (the server is the
/// arbiter, and this matches what the server decides on push).
///
/// This is the single source of truth for local conflict handling: the Drift
/// store and the in-memory test store both call it.
Resolution resolveLww({required SyncRecord? local, required SyncRecord remote}) {
  if (local == null) return Resolution.takeRemote;
  if (local.updatedAt.isAfter(remote.updatedAt)) return Resolution.keepLocal;
  // Already identical and nothing to push: nothing to do. This also preserves
  // a `conflict` marker when the same server version arrives again (push
  // response, then pull) within one sync cycle.
  if (local.syncStatus != SyncStatus.pending && local.sameContentAs(remote)) {
    return Resolution.keepLocal;
  }
  if (local.syncStatus == SyncStatus.pending && !local.sameContentAs(remote)) {
    return Resolution.takeRemoteAsConflict;
  }
  return Resolution.takeRemote;
}
