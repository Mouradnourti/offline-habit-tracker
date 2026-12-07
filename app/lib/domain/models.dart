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

class Habit implements SyncRecord {
  const Habit({
    required this.id,
    required this.name,
    this.description = '',
    this.frequency = 'daily',
    this.color = 0,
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
  final DateTime createdAt;
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;

  Habit copyWith({
    String? name,
    String? description,
    String? frequency,
    int? color,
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
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'name': name,
        'description': description,
        'frequency': frequency,
        'color': color,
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
  @override
  final DateTime updatedAt;
  final DateTime? deletedAt;
  @override
  final SyncStatus syncStatus;

  bool get isDeleted => deletedAt != null;

  HabitLog copyWith({
    bool? completed,
    String? note,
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
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt;

  Map<String, Object?> toWire() => {
        'id': id,
        'habit_id': habitId,
        'date': date,
        'completed': completed,
        'note': note,
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };

  factory HabitLog.fromWire(Map<String, dynamic> j) => HabitLog(
        id: j['id'] as String,
        habitId: j['habit_id'] as String,
        date: j['date'] as String,
        completed: j['completed'] as bool,
        note: (j['note'] as String?) ?? '',
        updatedAt: _parseUtc(j['updated_at'])!,
        deletedAt: _parseUtc(j['deleted_at']),
        syncStatus: SyncStatus.synced,
      );
}
