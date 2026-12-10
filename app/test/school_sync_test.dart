import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/db/app_database.dart';
import 'package:habit_tracker/data/repositories/habit_repository.dart';
import 'package:habit_tracker/data/repositories/local_sync_store.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/sync/sync_engine.dart';

import 'support/fakes.dart';

SyncEngine engineFor(InMemoryStore s, FakeServer r) =>
    SyncEngine(store: s, remote: r, cursor: MemoryCursor());

void main() {
  group('marks and lessons through the sync engine', () {
    test('both kinds are pushed and reach another device', () async {
      final server = FakeServer();
      final a = InMemoryStore()
        ..marks['m1'] = mark('m1', score: 17)
        ..lessons['l1'] = lesson('l1');
      final b = InMemoryStore();
      final report = await engineFor(a, server).run();
      expect(report.pushed, 2);
      expect(a.marks['m1']!.syncStatus, SyncStatus.synced);
      await engineFor(b, server).run();
      expect(b.marks['m1']!.score, 17);
      expect(b.lessons['l1']!.weekday, 1);
    });

    test('newest edit wins on both devices', () async {
      final server = FakeServer();
      final a = InMemoryStore()..marks['m1'] = mark('m1', updated: 1);
      final b = InMemoryStore();
      final ea = engineFor(a, server), eb = engineFor(b, server);
      await ea.run();
      await eb.run();
      a.marks['m1'] = a.marks['m1']!
          .copyWith(score: 10, updatedAt: t(5), syncStatus: SyncStatus.pending);
      b.marks['m1'] = b.marks['m1']!
          .copyWith(score: 19, updatedAt: t(9), syncStatus: SyncStatus.pending);
      await ea.run();
      await eb.run();
      await ea.run();
      expect(a.marks['m1']!.score, 19);
      expect(server.marks['m1']!.score, 19);
    });

    test('deleted lesson disappears on the other device', () async {
      final server = FakeServer();
      final a = InMemoryStore()..lessons['l1'] = lesson('l1');
      final b = InMemoryStore();
      await engineFor(a, server).run();
      await engineFor(b, server).run();
      a.lessons['l1'] = a.lessons['l1']!
          .copyWith(deletedAt: t(3), updatedAt: t(3), syncStatus: SyncStatus.pending);
      await engineFor(a, server).run();
      await engineFor(b, server).run();
      expect(b.lessons['l1']!.isDeleted, isTrue);
    });

    test('wire round trip', () {
      final m = mark('m1', score: 12.5).copyWith(title: 'Quiz', weight: 3);
      expect(Mark.fromWire(m.toWire()).sameContentAs(m), isTrue);
      final l = lesson('l1').copyWith(room: 'A1');
      expect(Lesson.fromWire(l.toWire()).sameContentAs(l), isTrue);
    });
  });

  group('repository', () {
    late AppDatabase db;
    late HabitRepository repo;
    var clock = DateTime.utc(2026, 1, 1, 12);
    DateTime tick() => clock = clock.add(const Duration(seconds: 1));

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = HabitRepository(db, now: tick);
    });
    tearDown(() => db.close());

    test('marks are stored, clamped and soft deleted', () async {
      final m = await repo.createMark(
          subject: ' Math ', score: 17, maxScore: 20, weight: 500, date: '2026-01-05');
      final got = (await repo.watchMarks().first).single;
      expect(got.subject, 'Math');
      expect(got.weight, 100);
      expect(got.percent, closeTo(85, 1e-9));
      await repo.deleteMark(m.id);
      expect(await repo.watchMarks().first, isEmpty);
      expect((await LocalSyncStore(db).pendingMarks()).single.isDeleted, isTrue);
    });

    test('a class cannot overlap another on the same day, nor end before it starts',
        () async {
      await repo.createLesson(subject: 'Math', weekday: 1, startMin: 540, endMin: 630);
      expect(
          () => repo.createLesson(subject: 'Bio', weekday: 1, startMin: 600, endMin: 700),
          throwsArgumentError);
      expect(
          () => repo.createLesson(subject: 'Bio', weekday: 1, startMin: 700, endMin: 700),
          throwsArgumentError);
      // back to back and another day are fine
      await repo.createLesson(subject: 'Bio', weekday: 1, startMin: 630, endMin: 700);
      await repo.createLesson(subject: 'Art', weekday: 2, startMin: 540, endMin: 630);
      expect((await repo.watchLessons().first).length, 3);
    });

    test('editing a class does not clash with itself', () async {
      final l = await repo.createLesson(
          subject: 'Math', weekday: 1, startMin: 540, endMin: 630);
      await repo.updateLesson(l.copyWith(endMin: 640, room: ' B2 '));
      final got = (await repo.watchLessons().first).single;
      expect(got.endMin, 640);
      expect(got.room, 'B2');
    });

    test('marks and lessons sync through the real store', () async {
      final server = FakeServer();
      await repo.createMark(subject: 'Math', score: 8, maxScore: 10, date: '2026-01-05');
      await repo.createLesson(subject: 'Math', weekday: 3, startMin: 480, endMin: 540);
      await SyncEngine(
              store: LocalSyncStore(db), remote: server, cursor: MemoryCursor())
          .run();
      expect(server.marks.length, 1);
      expect(server.lessons.length, 1);
      expect(await repo.watchPendingCount().first, 0);
    });
  });
}
