// End-to-end smoke test: real ApiClient + SyncEngine against a running backend.
//   dart run tool/e2e_smoke.dart http://127.0.0.1:8000
import 'dart:io';

import 'package:habit_tracker/data/remote/api_client.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';

import '../test/support/fakes.dart' show InMemoryStore, MemoryCursor;

void check(bool ok, String what) {
  stdout.writeln('${ok ? 'PASS' : 'FAIL'}  $what');
  if (!ok) exitCode = 1;
}

Future<void> main(List<String> args) async {
  final base = args.isEmpty ? 'http://127.0.0.1:8000' : args.first;
  String? token;
  final api = ApiClient(tokenReader: () async => token, baseUrl: base);
  token = await api.register('e2e${DateTime.now().microsecondsSinceEpoch}@example.com', 'password123');

  Device make() {
    final store = InMemoryStore();
    final cursor = MemoryCursor();
    return Device(store, cursor, SyncEngine(store: store, remote: api, cursor: cursor));
  }

  final a = make(), b = make();
  final now = DateTime.now().toUtc();
  const hid = '11111111-1111-4111-8111-111111111111';
  a.store.habits[hid] = Habit(id: hid, name: 'Read', createdAt: now, updatedAt: now);
  a.store.logs['l'] = HabitLog(
      id: '22222222-2222-4222-8222-222222222222', habitId: hid, date: '2026-01-02',
      completed: true, note: 'ch.1', updatedAt: now);

  final r1 = await a.engine.run();
  check(r1.pushed == 2, 'device A pushed 2 records (got ${r1.pushed})');
  check(a.store.habits[hid]!.syncStatus == SyncStatus.synced, 'A marked synced');

  final r2 = await b.engine.run();
  check(r2.pulled == 2, 'device B pulled 2 records (got ${r2.pulled})');
  check(b.store.habits[hid]?.name == 'Read', 'B has the habit');
  check(b.store.logs.values.single.note == 'ch.1', 'B has the log + note');

  // B edits later, A syncs it down.
  final later = now.add(const Duration(minutes: 1));
  b.store.habits[hid] = b.store.habits[hid]!.copyWith(name: 'Read more', updatedAt: later, syncStatus: SyncStatus.pending);
  await b.engine.run();
  await a.engine.run();
  check(a.store.habits[hid]!.name == 'Read more', 'edit on B reached A');

  // Soft delete.
  a.store.habits[hid] = a.store.habits[hid]!.copyWith(
      updatedAt: later.add(const Duration(minutes: 1)),
      deletedAt: later.add(const Duration(minutes: 1)),
      syncStatus: SyncStatus.pending);
  await a.engine.run();
  await b.engine.run();
  check(b.store.habits[hid]!.isDeleted, 'soft delete reached B');

  // Wrong token -> AuthSyncException.
  token = 'garbage';
  try {
    await a.engine.run();
    check(false, 'bad token should throw');
  } on AuthSyncException {
    check(true, 'bad token -> AuthSyncException');
  }
}

class Device {
  Device(this.store, this.cursor, this.engine);
  final InMemoryStore store;
  final MemoryCursor cursor;
  final SyncEngine engine;
}
