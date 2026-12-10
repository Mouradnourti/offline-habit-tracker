/// Domain models. Pure Dart: no Flutter, Drift or HTTP imports.
library;

enum SyncStatus {
  /// Matches the server's version as of the last sync.
  synced,

  /// Changed locally; waiting to be pushed.
  pending,

  /// A local edit lost last-write-wins and was overwritten by a newer server
  /// version. The row is already consistent with the server.
  conflict,
}

/// Anything that participates in sync.
abstract interface class SyncRecord {
  String get id;
  DateTime get updatedAt;
  SyncStatus get syncStatus;

  /// True if every synced field (everything except [syncStatus]) is equal.
  bool sameContentAs(SyncRecord other);
}

DateTime? _parseUtc(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toUtc();

class HabitKind {
  static const check = 'check';
  static const count = 'count';
  static const duration = 'duration';
}

class Habit implements SyncRecord {
  const Habit({
    required this.id,
    required this.name,
    this.description = '',
    this.frequency = 'daily',
    this.color = 0,
    this.kind = HabitKind.check,
    this.target = 1,
    this.unit = '',
    this.category = '',
    this.icon = '',
    this.sortOrder = 0,
    this.archivedAt,
    this.afterHabitId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  @override
  final String id;
  final String name;
  final String description;

  /// 'daily' or 'weekdays'.
  final String frequency;

  /// Index into the app's colour palette.
  final int color;

  /// 'check' (done / not done), 'count' or 'duration' (minutes).
  final String kind;

  /// Daily amount that counts as done, for count/duration habits.
  final int target;
  final String unit;
  final String category;

  /// A single emoji, or empty.
  final String icon;
  final int sortOrder;
  final DateTime? archivedAt;

  /// Habit stacking: "do this after the anchor habit".
  final String? afterHabitId;
  final DateTime createdAt;
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;
  bool get isArchived => archivedAt != null;
  bool get isMeasured => kind != HabitKind.check;

  Habit copyWith({
    String? name,
    String? description,
    String? frequency,
    int? color,
    String? kind,
    int? target,
    String? unit,
    String? category,
    String? icon,
    int? sortOrder,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
    String? afterHabitId,
    bool clearAfter = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
  }) =>
      Habit(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        frequency: frequency ?? this.frequency,
        color: color ?? this.color,
        kind: kind ?? this.kind,
        target: target ?? this.target,
        unit: unit ?? this.unit,
        category: category ?? this.category,
        icon: icon ?? this.icon,
        sortOrder: sortOrder ?? this.sortOrder,
        archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
        afterHabitId: clearAfter ? null : (afterHabitId ?? this.afterHabitId),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  @override
  bool sameContentAs(SyncRecord other) =>
      other is Habit &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.frequency == frequency &&
      other.color == color &&
      other.kind == kind &&
      other.target == target &&
      other.unit == unit &&
      other.category == category &&
      other.icon == icon &&
      other.sortOrder == sortOrder &&
      other.archivedAt == archivedAt &&
      other.afterHabitId == afterHabitId &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'name': name,
        'description': description,
        'frequency': frequency,
        'color': color,
        'kind': kind,
        'target': target,
        'unit': unit,
        'category': category,
        'icon': icon,
        'sort_order': sortOrder,
        'archived_at': archivedAt?.toUtc().toIso8601String(),
        'after_habit_id': afterHabitId,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };

  /// Records that come from the server are by definition [SyncStatus.synced].
  factory Habit.fromWire(Map<String, dynamic> j) => Habit(
        id: j['id'] as String,
        name: j['name'] as String,
        description: (j['description'] as String?) ?? '',
        frequency: (j['frequency'] as String?) ?? 'daily',
        color: (j['color'] as num?)?.toInt() ?? 0,
        kind: (j['kind'] as String?) ?? HabitKind.check,
        target: (j['target'] as num?)?.toInt() ?? 1,
        unit: (j['unit'] as String?) ?? '',
        category: (j['category'] as String?) ?? '',
        icon: (j['icon'] as String?) ?? '',
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        archivedAt: _parseUtc(j['archived_at']),
        afterHabitId: j['after_habit_id'] as String?,
        createdAt: _parseUtc(j['created_at'])!,
        updatedAt: _parseUtc(j['updated_at'])!,
        deletedAt: _parseUtc(j['deleted_at']),
        syncStatus: SyncStatus.synced,
      );
}

class HabitLog implements SyncRecord {
  const HabitLog({
    required this.id,
    required this.habitId,
    required this.date,
    required this.completed,
    this.note = '',
    this.value = 0,
    this.skipped = false,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  @override
  final String id;
  final String habitId;

  /// Calendar day as 'yyyy-MM-dd' (no time zone, so it never shifts).
  final String date;
  final bool completed;
  final String note;

  /// Amount logged for count/duration habits (0 for plain check habits).
  final int value;

  /// An excused day: it neither counts as done nor breaks a streak.
  final bool skipped;
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;

  HabitLog copyWith({
    bool? completed,
    String? note,
    int? value,
    bool? skipped,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
  }) =>
      HabitLog(
        id: id,
        habitId: habitId,
        date: date,
        completed: completed ?? this.completed,
        note: note ?? this.note,
        value: value ?? this.value,
        skipped: skipped ?? this.skipped,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  @override
  bool sameContentAs(SyncRecord other) =>
      other is HabitLog &&
      other.id == id &&
      other.habitId == habitId &&
      other.date == date &&
      other.completed == completed &&
      other.note == note &&
      other.value == value &&
      other.skipped == skipped &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'habit_id': habitId,
        'date': date,
        'completed': completed,
        'note': note,
        'value': value,
        'skipped': skipped,
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };

  factory HabitLog.fromWire(Map<String, dynamic> j) => HabitLog(
        id: j['id'] as String,
        habitId: j['habit_id'] as String,
        date: j['date'] as String,
        completed: j['completed'] as bool,
        note: (j['note'] as String?) ?? '',
        value: (j['value'] as num?)?.toInt() ?? 0,
        skipped: (j['skipped'] as bool?) ?? false,
        updatedAt: _parseUtc(j['updated_at'])!,
        deletedAt: _parseUtc(j['deleted_at']),
        syncStatus: SyncStatus.synced,
      );
}

/// A longer-term target, e.g. "Read 20 chapters by 31 March". When [habitId] is
/// set, progress is summed from that habit's logs since the goal was created.
class Goal implements SyncRecord {
  const Goal({
    required this.id,
    this.habitId,
    required this.title,
    this.unit = '',
    this.targetValue = 1,
    this.deadline,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  @override
  final String id;
  final String? habitId;
  final String title;
  final String unit;
  final int targetValue;

  /// Calendar day 'yyyy-MM-dd' (no time zone), or null.
  final String? deadline;
  final DateTime createdAt;
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;

  Goal copyWith({
    String? title,
    String? unit,
    int? targetValue,
    String? deadline,
    bool clearDeadline = false,
    String? habitId,
    bool clearHabit = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
  }) =>
      Goal(
        id: id,
        habitId: clearHabit ? null : (habitId ?? this.habitId),
        title: title ?? this.title,
        unit: unit ?? this.unit,
        targetValue: targetValue ?? this.targetValue,
        deadline: clearDeadline ? null : (deadline ?? this.deadline),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  @override
  bool sameContentAs(SyncRecord other) =>
      other is Goal &&
      other.id == id &&
      other.habitId == habitId &&
      other.title == title &&
      other.unit == unit &&
      other.targetValue == targetValue &&
      other.deadline == deadline &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'habit_id': habitId,
        'title': title,
        'unit': unit,
        'target_value': targetValue,
        'deadline': deadline,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };

  factory Goal.fromWire(Map<String, dynamic> j) => Goal(
        id: j['id'] as String,
        habitId: j['habit_id'] as String?,
        title: j['title'] as String,
        unit: (j['unit'] as String?) ?? '',
        targetValue: (j['target_value'] as num?)?.toInt() ?? 1,
        deadline: j['deadline'] as String?,
        createdAt: _parseUtc(j['created_at'])!,
        updatedAt: _parseUtc(j['updated_at'])!,
        deletedAt: _parseUtc(j['deleted_at']),
        syncStatus: SyncStatus.synced,
      );
}

/// A flashcard with its spaced-repetition state. Synced like any other record.
class Flashcard implements SyncRecord {
  const Flashcard({
    required this.id,
    this.deck = '',
    required this.front,
    required this.back,
    this.ease = 250,
    this.intervalDays = 0,
    this.reps = 0,
    this.lapses = 0,
    required this.due,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  @override
  final String id;

  /// Subject / deck name; empty means "no deck".
  final String deck;
  final String front;
  final String back;
  final int ease;
  final int intervalDays;
  final int reps;
  final int lapses;

  /// Next review day 'yyyy-MM-dd' (no time zone).
  final String due;
  final DateTime createdAt;
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;

  Flashcard copyWith({
    String? deck,
    String? front,
    String? back,
    int? ease,
    int? intervalDays,
    int? reps,
    int? lapses,
    String? due,
    DateTime? updatedAt,
    DateTime? deletedAt,
    SyncStatus? syncStatus,
  }) =>
      Flashcard(
        id: id,
        deck: deck ?? this.deck,
        front: front ?? this.front,
        back: back ?? this.back,
        ease: ease ?? this.ease,
        intervalDays: intervalDays ?? this.intervalDays,
        reps: reps ?? this.reps,
        lapses: lapses ?? this.lapses,
        due: due ?? this.due,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  @override
  bool sameContentAs(SyncRecord other) =>
      other is Flashcard &&
      other.id == id &&
      other.deck == deck &&
      other.front == front &&
      other.back == back &&
      other.ease == ease &&
      other.intervalDays == intervalDays &&
      other.reps == reps &&
      other.lapses == lapses &&
      other.due == due &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'deck': deck,
        'front': front,
        'back': back,
        'ease': ease,
        'interval_days': intervalDays,
        'reps': reps,
        'lapses': lapses,
        'due': due,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };

  factory Flashcard.fromWire(Map<String, dynamic> j) => Flashcard(
        id: j['id'] as String,
        deck: (j['deck'] as String?) ?? '',
        front: j['front'] as String,
        back: j['back'] as String,
        ease: (j['ease'] as num?)?.toInt() ?? 250,
        intervalDays: (j['interval_days'] as num?)?.toInt() ?? 0,
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        lapses: (j['lapses'] as num?)?.toInt() ?? 0,
        due: j['due'] as String,
        createdAt: _parseUtc(j['created_at'])!,
        updatedAt: _parseUtc(j['updated_at'])!,
        deletedAt: _parseUtc(j['deleted_at']),
        syncStatus: SyncStatus.synced,
      );
}
