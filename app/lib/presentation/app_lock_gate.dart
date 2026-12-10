import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';

/// Covers the app with a lock screen while app lock is on and the user has not
/// authenticated. Re-locks after the app spends time in the background.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  final _auth = LocalAuthentication();
  bool _unlocked = false;
  bool _busy = false;
  DateTime? _pausedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && _pausedAt != null) {
      // The auth prompt itself pauses the app briefly; only re-lock after a real absence.
      final away = DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      if (!_busy && away > const Duration(seconds: 15)) {
        setState(() => _unlocked = false);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (!ref.read(appLockProvider) || _unlocked || _busy) return;
    _busy = true;
    try {
      final ok = await _auth.authenticate(
          localizedReason: 'Unlock your habits',
          persistAcrossBackgrounding: true);
      if (mounted) setState(() { _unlocked = ok; _error = ok ? null : 'Not unlocked'; });
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Authentication failed');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(appLockProvider);
    if (!enabled || _unlocked) return widget.child;
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 56),
          const SizedBox(height: 16),
          const Text('Habit Tracker is locked'),
          if (_error != null) Padding(
              padding: const EdgeInsets.only(top: 8), child: Text(_error!)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _unlock, child: const Text('Unlock')),
        ]),
      ),
    );
  }
}
