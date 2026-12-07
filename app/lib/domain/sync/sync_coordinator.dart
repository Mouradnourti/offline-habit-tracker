import 'dart:async';
import 'dart:math';

import 'sync_engine.dart';
import 'sync_ports.dart';

enum SyncPhase { idle, syncing, offline, error, signedOut }

class SyncState {
  const SyncState({
    this.phase = SyncPhase.idle,
    this.lastSyncedAt,
    this.lastReport,
    this.error,
    this.retryAttempt = 0,
  });

  final SyncPhase phase;
  final DateTime? lastSyncedAt;
  final SyncReport? lastReport;
  final Object? error;
  final int retryAttempt;

  SyncState copyWith({
    SyncPhase? phase,
    DateTime? lastSyncedAt,
    SyncReport? lastReport,
    Object? error,
    bool clearError = false,
    int? retryAttempt,
  }) =>
      SyncState(
        phase: phase ?? this.phase,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastReport: lastReport ?? this.lastReport,
        error: clearError ? null : (error ?? this.error),
        retryAttempt: retryAttempt ?? this.retryAttempt,
      );
}

/// Schedules a callback; returns a function that cancels it. Injectable so
/// tests control time.
typedef Schedule = void Function() Function(Duration, void Function());

void Function() timerSchedule(Duration d, void Function() cb) {
  final t = Timer(d, cb);
  return t.cancel;
}

/// Exponential backoff: base * 2^attempt, capped.
Duration backoffDelay(
  int attempt, {
  Duration base = const Duration(seconds: 2),
  Duration cap = const Duration(minutes: 5),
}) {
  final ms = base.inMilliseconds * pow(2, min(attempt, 20)).toInt();
  return Duration(milliseconds: min(ms, cap.inMilliseconds));
}

/// Decides *when* to run the [SyncEngine] and exposes the state for the UI.
///
///  * Triggers: app start, connectivity regained, manual pull-to-refresh,
///    and a local write (via [requestSync]).
///  * Single-flight: overlapping triggers coalesce into one extra run.
///  * Failures: network/other errors retry with exponential backoff; the
///    local data is untouched. Auth errors stop retrying until the user signs
///    in again.
class SyncCoordinator {
  SyncCoordinator({
    required this.engine,
    required this.hasSession,
    this._connectivity,
    this.schedule = timerSchedule,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final SyncEngine engine;
  final Future<bool> Function() hasSession;
  final Schedule schedule;
  final DateTime Function() _now;
  final Stream<bool>? _connectivity;

  final _controller = StreamController<SyncState>.broadcast();
  SyncState _state = const SyncState();
  StreamSubscription<bool>? _connSub;
  void Function()? _cancelRetry;
  Future<SyncReport?>? _inFlight;
  bool _rerun = false;
  bool _disposed = false;
  bool _online = true;

  SyncState get state => _state;
  Stream<SyncState> get states => _controller.stream;

  void start() {
    _connSub = _connectivity?.listen((online) {
      final wasOffline = !_online;
      _online = online;
      if (!online) {
        _emit(_state.copyWith(phase: SyncPhase.offline));
      } else if (wasOffline) {
        _cancelRetry?.call();
        _state = _state.copyWith(retryAttempt: 0);
        requestSync();
      }
    });
    requestSync();
  }

  /// Ask for a sync. Safe to call at any time and as often as you like.
  Future<SyncReport?> requestSync() {
    if (_disposed) return Future.value(null);
    if (_inFlight != null) {
      _rerun = true;
      return _inFlight!;
    }
    return _inFlight = _loop().whenComplete(() => _inFlight = null);
  }

  Future<SyncReport?> _loop() async {
    SyncReport? last;
    do {
      _rerun = false;
      last = await _runOnce() ?? last;
    } while (_rerun && !_disposed);
    return last;
  }

  Future<SyncReport?> _runOnce() async {
    _cancelRetry?.call();
    if (!await hasSession()) {
      _emit(_state.copyWith(phase: SyncPhase.signedOut, clearError: true));
      return null;
    }
    if (!_online) {
      _emit(_state.copyWith(phase: SyncPhase.offline));
      return null;
    }
    _emit(_state.copyWith(phase: SyncPhase.syncing, clearError: true));
    try {
      final report = await engine.run();
      _emit(_state.copyWith(
        phase: SyncPhase.idle,
        lastSyncedAt: _now(),
        lastReport: report,
        retryAttempt: 0,
        clearError: true,
      ));
      return report;
    } on AuthSyncException catch (e) {
      _emit(_state.copyWith(phase: SyncPhase.signedOut, error: e));
    } on NetworkSyncException catch (e) {
      _emit(_state.copyWith(phase: SyncPhase.offline, error: e));
      _scheduleRetry();
    } catch (e) {
      _emit(_state.copyWith(phase: SyncPhase.error, error: e));
      _scheduleRetry();
    }
    return null;
  }

  void _scheduleRetry() {
    final delay = backoffDelay(_state.retryAttempt);
    _state = _state.copyWith(retryAttempt: _state.retryAttempt + 1);
    _cancelRetry = schedule(delay, () {
      if (!_disposed) requestSync();
    });
  }

  void _emit(SyncState s) {
    _state = s;
    if (!_disposed) _controller.add(s);
  }

  Future<void> dispose() async {
    _disposed = true;
    _cancelRetry?.call();
    await _connSub?.cancel();
    await _controller.close();
  }
}
