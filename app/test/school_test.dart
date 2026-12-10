import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/school.dart';

void main() {
  group('marks', () {
    test('weighted average per subject', () {
      final r = subjectAverages(const [
        MarkInput('Math', 80, 100, 1),
        MarkInput('Math', 60, 100, 3), // final counts three times
        MarkInput('Bio', 18, 20, 1),
      ]);
      final math = r.firstWhere((s) => s.subject == 'Math');
      expect(math.percent, closeTo(65, 1e-9)); // (80 + 180) / 4
      expect(math.count, 2);
      expect(r.first.subject, 'Bio'); // 90 > 65, best first
    });

    test('different scales are normalised', () {
      final r = subjectAverages(const [
        MarkInput('A', 15, 20, 1), // 75%
        MarkInput('A', 90, 100, 1), // 90%
      ]);
      expect(r.single.percent, closeTo(82.5, 1e-9));
    });

    test('invalid rows are ignored', () {
      final r = subjectAverages(const [
        MarkInput('A', 5, 0, 1),
        MarkInput('A', 5, 10, 0),
      ]);
      expect(r, isEmpty);
      expect(overallAverage(r), isNull);
    });

    test('overall average counts each subject once', () {
      final s = [
        const SubjectAverage('A', 90, 5),
        const SubjectAverage('B', 70, 1),
      ];
      expect(overallAverage(s), 80);
    });

    test('score needed on the next assessment', () {
      final marks = const [MarkInput('A', 60, 100, 2)];
      // Reach 70 overall with a final of weight 2: (70*4 - 60*2)/2 = 80
      expect(neededOnNext(marks: marks, targetPercent: 70, nextWeight: 2),
          closeTo(80, 1e-9));
      // Impossible target shows > 100
      expect(neededOnNext(marks: marks, targetPercent: 95, nextWeight: 1)!,
          greaterThan(100));
      // Already safe shows <= 0
      expect(neededOnNext(marks: marks, targetPercent: 20, nextWeight: 2)!,
          lessThan(0));
      expect(neededOnNext(marks: const [], targetPercent: 70, nextWeight: 1), isNull);
      expect(neededOnNext(marks: marks, targetPercent: 70, nextWeight: 0), isNull);
    });
  });

  group('timetable', () {
    const math = LessonSlot(id: '1', subject: 'Math', weekday: 1, startMin: 540, endMin: 630);
    const bio = LessonSlot(id: '2', subject: 'Bio', weekday: 1, startMin: 600, endMin: 660);
    const art = LessonSlot(id: '3', subject: 'Art', weekday: 1, startMin: 780, endMin: 840);
    const tue = LessonSlot(id: '4', subject: 'Chem', weekday: 2, startMin: 540, endMin: 600);

    test('formatMinutes', () {
      expect(formatMinutes(540), '09:00');
      expect(formatMinutes(0), '00:00');
      expect(formatMinutes(1439), '23:59');
    });

    test('lessonsOn is filtered by weekday and sorted', () {
      final r = lessonsOn([art, tue, math], 1);
      expect(r.map((l) => l.id), ['1', '3']);
    });

    test('overlap detection', () {
      expect(slotsOverlap(math, bio), isTrue);
      expect(slotsOverlap(math, art), isFalse);
      expect(slotsOverlap(math, tue), isFalse); // other day
      // back to back is not an overlap
      const next = LessonSlot(id: '5', subject: 'X', weekday: 1, startMin: 630, endMin: 700);
      expect(slotsOverlap(math, next), isFalse);
    });

    test('next lesson today', () {
      final all = [math, art];
      expect(nextLessonToday(all, 1, 500)!.id, '1');
      expect(nextLessonToday(all, 1, 600)!.id, '1'); // still running
      expect(nextLessonToday(all, 1, 640)!.id, '3');
      expect(nextLessonToday(all, 1, 900), isNull);
      expect(nextLessonToday(all, 3, 0), isNull);
    });
  });
}
