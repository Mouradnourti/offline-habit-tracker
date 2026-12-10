import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/cards_csv.dart';
import 'package:habit_tracker/domain/cloze.dart';
import 'package:habit_tracker/domain/daily_plan.dart';
import 'package:habit_tracker/domain/export.dart';
import 'package:habit_tracker/domain/models.dart';
import 'package:habit_tracker/domain/nudge.dart';
import 'package:habit_tracker/domain/quick_add.dart';
import 'package:habit_tracker/domain/school.dart';

LessonSlot lesson(int s, int e, [String name = 'Math']) =>
    LessonSlot(id: '$s', subject: name, weekday: 1, startMin: s, endMin: e);

void main() {
  group('daily plan', () {
    test('study blocks go into the gaps between classes, never over a class', () {
      final p = planDay(
        lessons: [lesson(9 * 60, 11 * 60), lesson(13 * 60, 15 * 60)],
        tasks: [const PlanTask('Exam prep', 60, 5, PlanKind.exam)],
        nowMin: 8 * 60,
      );
      final study = p.blocks.where((b) => b.kind != PlanKind.lesson).toList();
      expect(study.fold<int>(0, (a, b) => a + b.minutes), 60);
      for (final s in study) {
        for (final l in p.blocks.where((b) => b.kind == PlanKind.lesson)) {
          expect(s.startMin < l.endMin && l.startMin < s.endMin, isFalse,
              reason: '${s.title} overlaps ${l.title}');
        }
      }
      expect(p.unplaced, isEmpty);
      // sorted by time
      for (var i = 1; i < p.blocks.length; i++) {
        expect(p.blocks[i].startMin >= p.blocks[i - 1].startMin, isTrue);
      }
    });

    test('nothing is planned in the past; priority decides order', () {
      final p = planDay(
        lessons: [],
        tasks: [
          const PlanTask('low', 30, 1, PlanKind.homework),
          const PlanTask('high', 30, 9, PlanKind.exam),
        ],
        nowMin: 17 * 60 + 2,
      );
      expect(p.blocks.first.title, 'high');
      expect(p.blocks.first.startMin, 17 * 60 + 5); // rounded up to 5 min
    });

    test('long tasks are split into blocks of at most 50 minutes', () {
      final p = planDay(
          lessons: [],
          tasks: [const PlanTask('Read', 120, 1, PlanKind.habit)],
          nowMin: 9 * 60);
      expect(p.blocks.every((b) => b.minutes <= 50), isTrue);
      expect(p.blocks.fold<int>(0, (a, b) => a + b.minutes), 120);
      expect(p.blocks.every((b) => b.minutes >= 15), isTrue);
    });

    test('what does not fit is reported, not silently dropped', () {
      final p = planDay(
        lessons: [lesson(8 * 60, 21 * 60 + 30)], // only 30 free minutes left
        tasks: [const PlanTask('Big', 200, 1, PlanKind.exam)],
        nowMin: 8 * 60,
      );
      final placed = p.blocks
          .where((b) => b.kind == PlanKind.exam)
          .fold<int>(0, (a, b) => a + b.minutes);
      final left = p.unplaced.fold<int>(0, (a, t) => a + t.minutes);
      expect(placed + left, 200);
      expect(placed, lessThanOrEqualTo(30));
    });

    test('a late evening leaves no room and returns everything unplaced', () {
      final p = planDay(
          lessons: [],
          tasks: [const PlanTask('x', 30, 1, PlanKind.homework)],
          nowMin: 21 * 60 + 55);
      expect(p.blocks, isEmpty);
      expect(p.unplaced.single.minutes, 30);
      expect(p.freeMinutes, lessThan(15));
    });

    test('a class running now blocks the current gap', () {
      final p = planDay(
          lessons: [lesson(9 * 60, 12 * 60)],
          tasks: [const PlanTask('x', 30, 1, PlanKind.homework)],
          nowMin: 10 * 60);
      expect(p.blocks.where((b) => b.kind == PlanKind.homework).first.startMin,
          greaterThanOrEqualTo(12 * 60));
    });
  });

  group('quick add', () {
    const today = '2026-03-10'; // a Tuesday

    test('full sentence', () {
      final q = parseQuickTask('Math sheet 4 friday !high #Maths', today)!;
      expect((q.task, q.subject, q.due, q.priority),
          ('Math sheet 4', 'Maths', '2026-03-13', 3));
    });

    test('relative dates', () {
      expect(parseQuickTask('essay tomorrow', today)!.due, '2026-03-11');
      expect(parseQuickTask('essay today', today)!.due, '2026-03-10');
      expect(parseQuickTask('essay next week', today)!.due, '2026-03-17');
      expect(parseQuickTask('essay in 3 days', today)!.due, '2026-03-13');
      expect(parseQuickTask('essay 2026-04-01', today)!.due, '2026-04-01');
    });

    test('a weekday is the next one, never today', () {
      expect(parseQuickTask('essay tuesday', today)!.due, '2026-03-17');
      expect(parseQuickTask('essay monday', today)!.due, '2026-03-16');
    });

    test('defaults: tomorrow, medium priority, no subject', () {
      final q = parseQuickTask('Read chapter 3', today)!;
      expect((q.due, q.priority, q.subject), ('2026-03-11', 2, ''));
      expect(q.task, 'Read chapter 3');
    });

    test('priority forms and subject underscores', () {
      expect(parseQuickTask('x !low', today)!.priority, 1);
      expect(parseQuickTask('x !3', today)!.priority, 3);
      expect(parseQuickTask('x !med', today)!.priority, 2);
      expect(parseQuickTask('x #Deep_Learning', today)!.subject, 'Deep Learning');
      expect(parseQuickTask('x !bogus', today)!.task, 'x !bogus'); // unknown stays text
    });

    test('nothing left to do is null', () {
      expect(parseQuickTask('', today), isNull);
      expect(parseQuickTask('tomorrow !high #Math', today), isNull);
    });
  });

  group('cloze', () {
    test('hides and reveals', () {
      const t = 'The {{c1::heart}} pumps {{blood::what?}}.';
      expect(hasCloze(t), isTrue);
      expect(clozeFront(t), 'The […] pumps [what?].');
      expect(clozeBack(t), 'The heart pumps blood.');
    });

    test('plain text is untouched', () {
      expect(hasCloze('What is 2+2?'), isFalse);
      expect(clozeFront('What is 2+2?'), 'What is 2+2?');
      expect(hasCloze('{{}}'), isFalse);
    });

    test('works across lines', () {
      expect(clozeBack('a {{b\nc}} d'), 'a b\nc d');
    });
  });

  group('nudge', () {
    test('only when habits are left and it is still before the time', () {
      expect(nudgeFor(incomplete: 0, atRiskStreak: 5, nowMin: 600), isNull);
      expect(nudgeFor(incomplete: 2, atRiskStreak: 0, nowMin: 21 * 60), isNull);
      final n = nudgeFor(incomplete: 2, atRiskStreak: 0, nowMin: 600)!;
      expect(n.minutes, 20 * 60);
      expect(n.body, contains('2 habits'));
    });

    test('mentions a streak that is at risk', () {
      final n = nudgeFor(incomplete: 1, atRiskStreak: 12, nowMin: 600)!;
      expect(n.body, contains('12-day streak'));
      expect(n.body, contains('1 habit left'));
      expect(nudgeFor(incomplete: 1, atRiskStreak: 2, nowMin: 600)!.body,
          isNot(contains('streak')));
    });
  });

  group('exports', () {
    test('cards export round-trips through the importer', () {
      final cards = [
        Flashcard(
            id: '1', deck: 'Bio', front: 'Q "one"', back: 'line1\nline2\twith tab',
            due: '2026-03-10', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026)),
        Flashcard(
            id: '2', deck: '', front: 'Plain', back: 'Answer',
            due: '2026-03-10', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026)),
      ];
      final r = parseCardsCsv(cardsToTsv(cards));
      expect(r.skipped, 0);
      expect(r.cards.length, 2);
      expect((r.cards[0].deck, r.cards[0].front, r.cards[0].back),
          ('Bio', 'Q "one"', 'line1\nline2\twith tab'));
      expect(r.cards[1].front, 'Plain');
    });

    test('marks csv has a header, percent and escaping', () {
      final csv = marksToCsv([
        Mark(
            id: 'm', subject: 'Math, adv', title: 'Quiz', score: 15, maxScore: 20,
            weight: 2, date: '2026-03-02', createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026)),
      ]);
      final lines = csv.trim().split('\r\n');
      expect(lines.first, 'date,subject,title,score,max_score,percent,weight');
      expect(lines[1], '2026-03-02,"Math, adv",Quiz,15.0,20.0,75.0,2');
    });
  });
}
