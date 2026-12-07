import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';

import 'support/fakes.dart';

class Device {
  Device(FakeServer server, {int batchSize = 100})
      : store = InMemoryStore(),
        cursor = MemoryCursor() {
    engine = SyncEngine(
        store: store, remote: server, cursor: cursor, batchSize: batchSize);
  }
  final InMemoryStore store;
  final MemoryCursor cursor;
  late final SyncEngine engine;
}

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());
  test('pushes pending rows and marks them synced', () async {
    final d = Device(server);
    d.store.habits['h1'] = habit('h1');
    d.store.logs['l1'] = log('l1', 'h1');
    final report = await d.engine.run();
    expect(report.pushed, 2);
    expect(d.store.habits['h1']!.syncStatus, SyncStatus.synced);
    expect(d.store.logs['l1']!.syncStatus, SyncStatus.synced);
    expect(server.habits.containsKey('h1'), isTrue);
    expect(d.cursor.value, isNotNull);
  });

  test('network failure keeps every local row pending (nothing lost)', () async {
    final d = Device(server);
    d.store.habits['h1'] = habit('h1');
    server.failNextPush = NetworkSyncException('offline');
    await expectLater(d.engine.run(), throwsA(isA<NetworkSyncException>()));
    expect(d.store.habits['h1']!.syncStatus, SyncStatus.pending);
    await d.engine.run(); // next attempt succeeds
    expect(d.store.habits['h1']!.syncStatus, SyncStatus.synced);
  });

  test('edit made while push is in flight stays pending', () async {
    final d = Device(server);
    d.store.habits['h1'] = habit('h1', name: 'v1', updated: 1);
    server.onPush = () {
      d.store.habits['h1'] =
          habit('h1', name: 'v2', updated: 5); // user edits mid-sync
      server.onPush = null;
    };
    await d.engine.run();
    expect(d.store.habits['h1']!.name, 'v2');
    expect(d.store.habits['h1']!.syncStatus, SyncStatus.pending);
    await d.engine.run();
    expect(server.habits['h1']!.name, 'v2');
    expect(d.store.habits['h1']!.syncStatus, SyncStatus.synced);
  });

  test('push order: oldest first, habits before logs, chunked', () async {
    final d = Device(server, batchSize: 2);
    d.store.logs['l1'] = log('l1', 'h1', updated: 1);
    d.store.habits['h2'] = habit('h2', updated: 3);
    d.store.habits['h1'] = habit('h1', updated: 2);
    d.store.habits['h3'] = habit('h3', updated: 4);
    await d.engine.run();
    final order = [
      for (final r in server.pushLog) ...[
        ...r.habits.map((h) => h.id),
        ...r.logs.map((l) => l.id),
      ]
    ];
    expect(order, ['h1', 'h2', 'h3', 'l1']);
    expect(server.pushLog.length, 3); // 2 habit chunks + 1 log chunk
  });

  test('stale local edit loses LWW and is marked conflict', () async {
    final a = Device(server);
    final b = Device(server);
    a.store.habits['h1'] = habit('h1', name: 'A', updated: 10);
    await a.engine.run();
    await b.engine.run(); // b has A's version, synced
    // offline concurrent edits
    b.store.habits['h1'] = habit('h1', name: 'B-older', updated: 20);
    a.store.habits['h1'] = habit('h1', name: 'A-newer', updated: 30);
    await a.engine.run();
    final report = await b.engine.run();
    expect(server.habits['h1']!.name, 'A-newer');
    expect(b.store.habits['h1']!.name, 'A-newer');
    expect(b.store.habits['h1']!.syncStatus, SyncStatus.conflict);
    expect(report.overwrittenLocalEdits, 1);
  });

  test('newer local edit wins and reaches the other device', () async {
    final a = Device(server);
    final b = Device(server);
    a.store.habits['h1'] = habit('h1', name: 'A', updated: 10);
    await a.engine.run();
    await b.engine.run();
    b.store.habits['h1'] = habit('h1', name: 'B-newer', updated: 50);
    await b.engine.run();
    await a.engine.run();
    expect(a.store.habits['h1']!.name, 'B-newer');
    expect(a.store.habits['h1']!.syncStatus, SyncStatus.synced);
  });

  test('soft delete propagates to the other device', () async {
    final a = Device(server);
    final b = Device(server);
    a.store.habits['h1'] = habit('h1', updated: 1);
    await a.engine.run();
    await b.engine.run();
    a.store.habits['h1'] = habit('h1', updated: 9, deletedAt: t(9));
    await a.engine.run();
    await b.engine.run();
    expect(b.store.habits['h1']!.isDeleted, isTrue);
  });

  test('failed pull does not advance the cursor', () async {
    final d = Device(server);
    server.seedHabit(habit('h9'));
    server.failNextPull = NetworkSyncException('offline');
    await expectLater(d.engine.run(), throwsA(isA<NetworkSyncException>()));
    expect(d.cursor.value, isNull);
    await d.engine.run();
    expect(d.store.habits.containsKey('h9'), isTrue);
  });

  test('second sync with nothing new pulls nothing', () async {
    final d = Device(server);
    d.store.habits['h1'] = habit('h1');
    await d.engine.run();
    final r = await d.engine.run();
    expect(r.pushed, 0);
    expect(r.pulled, 0);
  });

  test('server rejection leaves the row pending and is reported', () async {
    final d = Device(server);
    d.store.logs['l1'] = log('l1', 'ghost'); // habit never existed
    final r = await d.engine.run();
    expect(r.rejected, 1);
    expect(d.store.logs['l1']!.syncStatus, SyncStatus.pending);
  });
}


