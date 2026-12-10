/// Ready-made habits offered when creating a habit or on an empty home screen.
library;

import 'models.dart';

class HabitTemplate {
  const HabitTemplate({
    required this.name,
    required this.icon,
    this.kind = HabitKind.check,
    this.target = 1,
    this.unit = '',
    this.category = '',
    this.frequency = 'daily',
    this.color = 0,
  });
  final String name;
  final String icon;
  final String kind;
  final int target;
  final String unit;
  final String category;
  final String frequency;
  final int color;
}

const habitTemplates = <HabitTemplate>[
  HabitTemplate(
      name: 'Study session', icon: '📚', kind: HabitKind.duration, target: 25,
      category: 'Study', color: 0),
  HabitTemplate(
      name: 'Read', icon: '📖', kind: HabitKind.count, target: 10, unit: 'pages',
      category: 'Study', color: 4),
  HabitTemplate(
      name: 'Practice problems', icon: '🧮', kind: HabitKind.count, target: 5,
      unit: 'problems', category: 'Study', frequency: 'weekdays', color: 6),
  HabitTemplate(
      name: 'Drink water', icon: '💧', kind: HabitKind.count, target: 8,
      unit: 'glasses', category: 'Health', color: 6),
  HabitTemplate(
      name: 'Exercise', icon: '🏃', frequency: 'weekly:3', category: 'Health',
      color: 5),
  HabitTemplate(
      name: 'Meditate', icon: '🧘', kind: HabitKind.duration, target: 10,
      category: 'Health', color: 1),
  HabitTemplate(
      name: 'Sleep before midnight', icon: '😴', category: 'Health', color: 4),
  HabitTemplate(
      name: 'Plan tomorrow', icon: '📝', category: 'Life', frequency: 'weekdays',
      color: 2),
];
