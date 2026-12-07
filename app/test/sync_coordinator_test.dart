import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/sync/sync_coordinator.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';

import 'support/fakes.dart';

class ManualScheduler {
  final delays = <Duration>[];
  void Function()? pending;

  void Function() call(Duration d, void Function() cb) {
    delays.add(d);
    pending = cb;
    return () {
      if (pending == cb) pending = null;
    };
  }

  void fire() {
    final cb = pending;
    pending = null;
    cb?.call();
  }
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeServer server;
  late InMemoryStore store;
  late ManualScheduler sched;
  late StreamController<bool> conn;
  var signedIn = true;

  SyncCoordinator make() => SyncCoordinator(
        engine: SyncEngine(
            store: store, remote: server, cursor: MemoryCursor()),
        hasSession: () async => signedIn,
        connectivity: conn.stream,
        schedule: sched.call,
      );

  setUp(() {
    server = FakeServer();
    store = InMemoryStore();
    sched = ManualScheduler();
    conn = StreamController<bool>.broadcast();
    signedIn = true;
  });

  test('backoff doubles and is capped', () {
    expect(backoffDelay(0), const Duration(seconds: 2));
    expect(backoffDelay(1), const Duration(seconds: 4));
    expect(backoffDelay(3), const Duration(seconds: 16));
    expect(backoffDelay(30), const Duration(minutes: 5));
  });

  test('syncs on start and ends idle with a timestamp', () async {
    store.habits['h1'] = habit('h1');
    final c = make()..start();
    await settle();
    await c.requestSync();
    expect(c.state.phase, SyncPhase.idle);
    expect(c.state.lastSyncedAt, isNotNull);
    expect(server.habits.containsKey('h1'), isTrue);
  });

  test('network failure -> offline, retries with growing backoff', () async {
    store.habits['h1'] = habit('h1');
    server.failNextPush = NetworkSyncException('x');
    final c = make();
    await c.requestSync();
    expect(c.state.phase, SyncPhase.offline);
    expect(sched.delays, [const Duration(seconds: 2)]);

    server.failNextPush = NetworkSyncException('x');
    sched.fire();
    await settle();
    await c.requestSync();
    expect(sched.delays.last, const Duration(seconds: 4));

    sched.fire(); // succeeds now
    await settle();
    await c.requestSync();
    expect(c.state.phase, SyncPhase.idle);
    expect(c.state.retryAttempt, 0);
    expect(store.habits['h1']!.syncStatus.name, 'synced');
  });

  test('regaining connectivity syncs immediately', () async {
    final c = make();
    c.start();
    await settle();
    conn.add(false);
    await settle();
    expect(c.state.phase, SyncPhase.offline);
    store.habits['h1'] = habit('h1');
    conn.add(true);
    await settle();
    await c.requestSync();
    expect(server.habits.containsKey('h1'), isTrue);
    expect(c.state.phase, SyncPhase.idle);
  });

  test('overlapping requests coalesce into a single extra run', () async {
    final c = make();
    final f1 = c.requestSync();
    final f2 = c.requestSync();
    final f3 = c.requestSync();
    await Future.wait([f1, f2, f3]);
    // 3 overlapping requests -> 1 run + 1 re-run, never 3.
    expect(server.pullCount, 2);
    expect(c.state.phase, SyncPhase.idle);
  });

  test('auth failure stops retrying', () async {
    store.habits['h1'] = habit('h1');
    server.failNextPush = AuthSyncException();
    final c = make();
    await c.requestSync();
    expect(c.state.phase, SyncPhase.signedOut);
    expect(sched.delays, isEmpty);
    expect(store.habits['h1']!.syncStatus.name, 'pending');
  });

  test('no session -> signedOut without touching the server', () async {
    signedIn = false;
    store.habits['h1'] = habit('h1');
    final c = make();
    await c.requestSync();
    expect(c.state.phase, SyncPhase.signedOut);
    expect(server.pushLog, isEmpty);
  });
}
