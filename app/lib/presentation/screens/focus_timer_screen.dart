import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ambient_sound.dart';
import '../../domain/models.dart';
import '../../domain/pomodoro.dart';
import '../../domain/stats.dart';
import '../providers.dart';

/// Pomodoro timer: focus, short break, and a long break every 4th session.
/// Finished (or stopped) focus minutes are added to a Minutes habit, so they
/// sync like any other log. Works fully offline.
class FocusTimerScreen extends ConsumerStatefulWidget {
  const FocusTimerScreen({super.key});

  @override
  ConsumerState<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends ConsumerState<FocusTimerScreen> {
  PomodoroConfig _config = const PomodoroConfig();
  PomodoroPhase _phase = PomodoroPhase.focus;
  int _sessionsDone = 0;
  String? _habitId;
  Timer? _ticker;
  DateTime? _endsAt;
  DateTime? _startedAt;
  Duration _left = Duration.zero;
  final _ambient = AmbientPlayer();

  bool get _running => _endsAt != null;
  int get _phaseMinutes => _config.minutesFor(_phase);

  @override
  void dispose() {
    _ticker?.cancel();
    _ambient.dispose();
    super.dispose();
  }

  void _start() {
    final now = DateTime.now();
    setState(() {
      _startedAt = now;
      _endsAt = now.add(Duration(minutes: _phaseMinutes));
      _left = Duration(minutes: _phaseMinutes);
    });
    if (_phase == PomodoroPhase.focus) _ambient.play();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final left = _endsAt!.difference(DateTime.now());
      if (left <= Duration.zero) {
        _finish(_phaseMinutes, completed: true);
      } else {
        setState(() => _left = left);
      }
    });
  }

  /// Ends the running phase. Focus minutes are logged; then the next phase is
  /// queued (not auto-started) when the phase ran to completion.
  Future<void> _finish(int minutes, {required bool completed}) async {
    _ticker?.cancel();
    _ambient.stop();
    final id = _habitId;
    final wasFocus = _phase == PomodoroPhase.focus;
    setState(() {
      _endsAt = null;
      _startedAt = null;
      if (completed) {
        if (wasFocus) _sessionsDone++;
        _phase = nextPhase(_phase, _sessionsDone, _config);
      }
    });
    if (wasFocus && id != null && minutes > 0) {
      final n = DateTime.now();
      await ref.read(habitRepositoryProvider).addValue(
          habitId: id,
          date: dateKey(DateTime(n.year, n.month, n.day)),
          delta: minutes);
    }
  }

  void _stopEarly() {
    final elapsed = DateTime.now().difference(_startedAt!).inMinutes;
    _finish(elapsed.clamp(0, _phaseMinutes), completed: _phase != PomodoroPhase.focus);
  }

  void _skipPhase() => setState(() {
        _phase = nextPhase(_phase, _sessionsDone, _config);
      });

  String get _phaseLabel => switch (_phase) {
        PomodoroPhase.focus => 'Focus',
        PomodoroPhase.shortBreak => 'Short break',
        PomodoroPhase.longBreak => 'Long break',
      };

  @override
  Widget build(BuildContext context) {
    final habits = [
      for (final h in ref.watch(habitsProvider).value ?? const <Habit>[])
        if (h.kind == HabitKind.duration) h
    ];
    if (_habitId == null || !habits.any((h) => h.id == _habitId)) {
      _habitId = habits.isEmpty ? null : habits.first.id;
    }
    final scheme = Theme.of(context).colorScheme;
    final total = Duration(minutes: _phaseMinutes);
    final progress =
        _running ? 1 - _left.inMilliseconds / total.inMilliseconds : 0.0;
    final shown = _running ? _left : total;
    final mm = shown.inMinutes.toString().padLeft(2, '0');
    final ss = (shown.inSeconds % 60).toString().padLeft(2, '0');
    final isBreak = _phase != PomodoroPhase.focus;

    return Scaffold(
      appBar: AppBar(title: const Text('Focus timer')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Center(
          child: Chip(
            avatar: Icon(isBreak ? Icons.coffee_outlined : Icons.school_outlined,
                size: 18),
            label: Text(_phaseLabel),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: _running ? progress : 0,
                  strokeWidth: 10,
                  color: isBreak ? Colors.teal : scheme.primary,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              Text('$mm:$ss',
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < _config.sessionsBeforeLongBreak; i++)
            Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                  i < _sessionsDone % _config.sessionsBeforeLongBreak ||
                          (_sessionsDone > 0 &&
                              _sessionsDone % _config.sessionsBeforeLongBreak == 0 &&
                              _phase == PomodoroPhase.longBreak)
                      ? Icons.circle
                      : Icons.circle_outlined,
                  size: 14,
                  color: scheme.primary),
            ),
        ]),
        Center(
            child: Text('$_sessionsDone focus sessions today',
                style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(height: 16),
        if (!_running) ...[
          if (_phase == PomodoroPhase.focus)
            Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
              for (final m in const [15, 25, 45, 60])
                ChoiceChip(
                  label: Text('$m min'),
                  selected: _config.focusMinutes == m,
                  onSelected: (_) => setState(() => _config = PomodoroConfig(
                      focusMinutes: m,
                      shortBreakMinutes: _config.shortBreakMinutes,
                      longBreakMinutes: _config.longBreakMinutes)),
                ),
            ]),
          const SizedBox(height: 16),
          if (habits.isEmpty)
            const Text(
                'Tip: create a habit tracked in Minutes and finished focus sessions are added to it automatically.',
                textAlign: TextAlign.center)
          else
            DropdownButtonFormField<String>(
              initialValue: _habitId,
              decoration: const InputDecoration(labelText: 'Log minutes to'),
              items: [
                for (final h in habits)
                  DropdownMenuItem(value: h.id, child: Text(h.name)),
              ],
              onChanged: (v) => setState(() => _habitId = v),
            ),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final a in AmbientSound.values)
              ChoiceChip(
                avatar: Icon(a == AmbientSound.off ? Icons.volume_off : Icons.graphic_eq, size: 16),
                label: Text(a.label),
                selected: _ambient.current == a,
                onSelected: (_) async {
                  await _ambient.select(a);
                  if (mounted) setState(() {});
                },
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(isBreak ? 'Start break' : 'Start focus')),
          if (isBreak)
            TextButton(onPressed: _skipPhase, child: const Text('Skip break')),
        ] else ...[
          OutlinedButton.icon(
              onPressed: _stopEarly,
              icon: const Icon(Icons.stop_rounded),
              label: Text(isBreak
                  ? 'End break'
                  : 'Stop (logs full minutes so far)')),
          const SizedBox(height: 12),
          const Text('Keep the app open while the timer runs.',
              textAlign: TextAlign.center),
        ],
      ]),
    );
  }
}
