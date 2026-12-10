import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';

import 'support/fakes.dart';

/// Randomized multi-device simulation. Devices make edits while "offline",
/// sync at random moments (some attempts fail), and at the end must all hold
/// exactly the server's state, which must equal the newest edit per record
/// (the LWW rule), for every seed.
void main() {
  for (final seed in [1, 2, 3, 7, 42, 99, 2024, 31337]) {
    test('3 devices converge to newest-edit-wins (seed $seed)', () async {
      final rnd = Random(seed);
      final server = FakeServer();
      final stores = [for (var i = 0; i < 3; i++) InMemoryStore()];
      final cursors = [for (var i = 0; i < 3; i++) MemoryCursor()];
      final engines = [
        for (var i = 0; i < 3; i++)
          SyncEngine(
              store: stores[i],
              remote: server,
              cursor: cursors[i],
              batchSize: 1 + rnd.nextInt(4))
      ];

      var clock = 0;
      final newest = <String, Habit>{}; // ground truth: newest edit per id
      const ids = ['a', 'b', 'c', 'd', 'e'];

      void edit(int dev) {
        final id = ids[rnd.nextInt(ids.length)];
        final store = stores[dev];
        final cur = store.habits[id];
        final now = ++clock;
        final deleting = cur != null && cur.deletedAt == null && rnd.nextInt(6) == 0;
        final h = habit(id,
            name: 'n$now-d$dev',
            updated: now,
            deletedAt: deleting ? t(now) : null);
        store.habits[id] = h;
        newest[id] = h;
      }

      for (var step = 0; step < 120; step++) {
        final dev = rnd.nextInt(3);
        final action = rnd.nextInt(10);
        if (action < 6) {
          edit(dev);
        } else {
          if (rnd.nextInt(4) == 0) {
            server.failNextPush = NetworkSyncException('flaky');
          } else if (rnd.nextInt(4) == 0) {
            server.failNextPull = NetworkSyncException('flaky');
          }
          try {
            await engines[dev].run();
          } on NetworkSyncException {
            // offline: rows stay pending, retried later
          }
        }
      }

      // Everyone comes online and syncs until quiet (two rounds suffice).
      for (var round = 0; round < 3; round++) {
        for (final e in engines) {
          await e.run();
        }
      }

      for (final id in newest.keys) {
        final want = newest[id]!;
        final onServer = server.habits[id]!;
        expect(onServer.name, want.name, reason: 'server $id');
        expect(onServer.deletedAt == null, want.deletedAt == null);
        for (var d = 0; d < 3; d++) {
          final got = stores[d].habits[id]!;
          expect(got.name, want.name, reason: 'device $d $id');
          expect(got.deletedAt == null, want.deletedAt == null,
              reason: 'device $d $id deleted flag');
          expect(got.syncStatus, isNot(SyncStatus.pending),
              reason: 'device $d $id still pending');
        }
      }
    });
  }
}
