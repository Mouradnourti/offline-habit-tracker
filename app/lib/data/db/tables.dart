import 'package:drift/drift.dart';

import '../../domain/models.dart';

@DataClassName('HabitRow')
class Habits extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get frequency => text().withDefault(const Constant('daily'))();
  IntColumn get color => integer().withDefault(const Constant(0))();
  TextColumn get kind => text().withDefault(const Constant('check'))();
  IntColumn get target => integer().withDefault(const Constant(1))();
  TextColumn get unit => text().withDefault(const Constant(''))();
  TextColumn get category => text().withDefault(const Constant(''))();
  TextColumn get icon => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  TextColumn get afterHabitId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('HabitLogRow')
class HabitLogs extends Table {
  TextColumn get id => text()();
  TextColumn get habitId => text().references(Habits, #id)();
  TextColumn get date => text()(); // 'yyyy-MM-dd'
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get value => integer().withDefault(const Constant(0))();
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
  // No (habitId, date) unique key: the log id is a UUIDv5 of habit+date, which
  // already makes the pair unique without letting a stray remote row crash a pull.
}

/// The local version that lost last-write-wins, kept so the user can restore it.
/// Local-only: never synced.
@DataClassName('ConflictBackupRow')
class ConflictBackups extends Table {
  /// Of the form 'habit:ID' or 'log:ID'.
  TextColumn get key => text()();
  TextColumn get kind => text()(); // 'habit' | 'log'
  TextColumn get recordId => text()();
  TextColumn get localJson => text()(); // wire format of the losing local row
  DateTimeColumn get detectedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('GoalRow')
class Goals extends Table {
  TextColumn get id => text()();
  TextColumn get habitId => text().nullable().references(Habits, #id)();
  TextColumn get title => text()();
  TextColumn get unit => text().withDefault(const Constant(''))();
  IntColumn get targetValue => integer().withDefault(const Constant(1))();
  TextColumn get deadline => text().nullable()(); // 'yyyy-MM-dd'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CardRow')
class Cards extends Table {
  TextColumn get id => text()();
  TextColumn get deck => text().withDefault(const Constant(''))();
  TextColumn get front => text()();
  TextColumn get back => text()();
  IntColumn get ease => integer().withDefault(const Constant(250))();
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  IntColumn get lapses => integer().withDefault(const Constant(0))();
  TextColumn get due => text()(); // 'yyyy-MM-dd'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MarkRow')
class Marks extends Table {
  TextColumn get id => text()();
  TextColumn get subject => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  RealColumn get score => real()();
  RealColumn get maxScore => real().withDefault(const Constant(100))();
  IntColumn get weight => integer().withDefault(const Constant(1))();
  TextColumn get date => text()(); // 'yyyy-MM-dd'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LessonRow')
class Lessons extends Table {
  TextColumn get id => text()();
  TextColumn get subject => text()();
  IntColumn get weekday => integer()();
  IntColumn get startMin => integer()();
  IntColumn get endMin => integer()();
  TextColumn get room => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();

  @override
  Set<Column> get primaryKey => {id};
}
