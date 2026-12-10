import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';

import 'support/fakes.dart';

SyncEngine engineFor(InMemoryStore s, FakeServer r) =>
    SyncEngine(store: s, remote: r, cursor: MemoryCursor());

void main() {
  test('a pending card is pushed and marked synced', () async {
    final server = FakeServer();
    final a = InMemoryStore()..cards['c1'] = card('c1');
    final report = await engineFor(a, server).run();
    expect(report.pushed, 1);
    expect(a.cards['c1']!.syncStatus, SyncStatus.synced);
    expect(server.cards.containsKey('c1'), isTrue);
  });

  test('a card created on one device reaches another', () async {
    final server = FakeServer();
    final a = InMemoryStore()..cards['c1'] = card('c1', front: 'Capital of France');
    final b = InMemoryStore();
    await engineFor(a, server).run();
    await engineFor(b, server).run();
    expect(b.cards['c1']!.front, 'Capital of France');
  });

  test('the newer review wins; the older device converges', () async {
    final server = FakeServer();
    final a = InMemoryStore()..cards['c1'] = card('c1', updated: 1);
    final b = InMemoryStore();
    final ea = engineFor(a, server), eb = engineFor(b, server);
    await ea.run();
    await eb.run();

    // b reviews later than a does.
    a.cards['c1'] = a.cards['c1']!
        .copyWith(due: '2026-01-05', updatedAt: t(5), syncStatus: SyncStatus.pending);
    b.cards['c1'] = b.cards['c1']!
        .copyWith(due: '2026-01-09', updatedAt: t(9), syncStatus: SyncStatus.pending);
    await ea.run();
    await eb.run();
    await ea.run();

    expect(a.cards['c1']!.due, '2026-01-09');
    expect(b.cards['c1']!.due, '2026-01-09');
    expect(server.cards['c1']!.due, '2026-01-09');
  });

  test('deleting a card syncs as a soft delete', () async {
    final server = FakeServer();
    final a = InMemoryStore()..cards['c1'] = card('c1');
    final b = InMemoryStore();
    await engineFor(a, server).run();
    await engineFor(b, server).run();
    a.cards['c1'] = a.cards['c1']!
        .copyWith(deletedAt: t(7), updatedAt: t(7), syncStatus: SyncStatus.pending);
    await engineFor(a, server).run();
    await engineFor(b, server).run();
    expect(b.cards['c1']!.isDeleted, isTrue);
  });

  test('wire round trip keeps every field', () {
    final c = card('c1', front: 'f', back: 'b').copyWith(
        deck: 'Bio', ease: 210, intervalDays: 6, reps: 3, lapses: 1, due: '2026-02-02');
    final back = Flashcard.fromWire(c.toWire());
    expect(back.sameContentAs(c), isTrue);
    expect(back.syncStatus, SyncStatus.synced);
  });
}
