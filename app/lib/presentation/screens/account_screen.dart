import '../../l10n/extra.dart';
import '../../domain/achievements.dart' show unlockedCount;
import 'homework_screens.dart';
import 'pro_screen.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/remote/api_client.dart';
import '../../domain/export.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/sync/sync_ports.dart';
import '../providers.dart';
import '../theme.dart';

/// Optional sign-in. The app is fully usable without it (local-only).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final email = _email.text.trim();
      final token = _register
          ? await api.register(email, _password.text)
          : await api.login(email, _password.text);
      await ref.read(sessionProvider.notifier).signIn(token);
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } on NetworkSyncException {
      setState(() => _error = 'Cannot reach the server. You can keep using the app offline.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setLock(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(appLockProvider.notifier);
    if (on) {
      // Prove it works before enabling, so the user cannot lock themselves out.
      final auth = LocalAuthentication();
      try {
        if (!await auth.isDeviceSupported()) {
          messenger.showSnackBar(const SnackBar(
              content: Text('Set a screen lock on this device first.')));
          return;
        }
        if (!await auth.authenticate(localizedReason: 'Confirm to turn on app lock')) {
          return;
        }
      } on PlatformException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message ?? 'Failed')));
        return;
      }
    }
    notifier.set(on);
  }

  Future<void> _restore() async {
    final repo = ref.read(habitRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    final json = await showDialog<String>(
        context: context, builder: (_) => _RestoreDialog(initial: clip));
    if (json == null) return;
    try {
      final r = await repo.importBackup(json);
      messenger.showSnackBar(SnackBar(
          content: Text('Restored ${r.habits} habits, ${r.logs} entries, '
              '${r.goals} goals and ${r.cards} cards.')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _forgotPassword() async {
    final api = ref.read(apiClientProvider);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<_ResetInput>(
        context: context, builder: (_) => _ResetDialog(initialEmail: _email.text));
    if (result == null) return;
    try {
      if (result.token.isEmpty) {
        await api.requestPasswordReset(result.email);
        messenger.showSnackBar(const SnackBar(
            content: Text('If the account exists, a reset token was issued '
                '(see the server log). Open this dialog again to enter it.')));
      } else {
        await api.confirmPasswordReset(result.token, result.newPassword);
        messenger.showSnackBar(
            const SnackBar(content: Text('Password changed. You can sign in now.')));
      }
    } on AuthException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkSyncException {
      messenger.showSnackBar(
          const SnackBar(content: Text('Cannot reach the server.')));
    }
  }

  Future<void> _deleteAccount() async {
    final api = ref.read(apiClientProvider);
    final messenger = ScaffoldMessenger.of(context);
    final password = await showDialog<String>(
        context: context, builder: (_) => const _DeleteAccountDialog());
    if (password == null) return;
    try {
      await api.deleteAccount(password);
      await ref.read(sessionProvider.notifier).signOut();
      messenger.showSnackBar(const SnackBar(
          content: Text('Server account deleted. Your data stays on this device.')));
    } on AuthException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on NetworkSyncException {
      messenger.showSnackBar(
          const SnackBar(content: Text('Cannot reach the server.')));
    }
  }

  Future<void> _share(String name, String mime, String content) async {
    if (kIsWeb) {
      // No file sharing in a browser: copy so it can be pasted anywhere.
      await Clipboard.setData(ClipboardData(text: content));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Copied to the clipboard.')));
      }
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsString(content);
    await SharePlus.instance
        .share(ShareParams(files: [XFile(file.path, mimeType: mime)]));
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(sessionProvider);
    final l = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.account)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (signedIn == true) ...[
          ListTile(
            leading: const Icon(Icons.cloud_done_outlined),
            title: Text(l.syncIsOn),
            subtitle: Text(l.syncIsOnBody),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () async {
              await ref.read(sessionProvider.notifier).signOut();
            },
            child: Text(l.signOutKeep),
          ),
          TextButton(
            onPressed: _deleteAccount,
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete my server account'),
          ),
        ] else ...[
          Text(
            _register ? l.createAccount : l.signInToSync,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(l.optionalAccount),
          const SizedBox(height: 20),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: l.email),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(labelText: l.password),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_register ? l.createAccount : l.signIn),
          ),
          if (!_register)
            TextButton(
                onPressed: _forgotPassword, child: const Text('Forgot password?')),
          TextButton(
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? l.alreadyHaveAccount : l.createAccount),
          ),
        ],
        const SizedBox(height: 24),
        const Divider(),
        Text(l.appearance, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        SegmentedButton<ThemeMode>(
          segments: [
            ButtonSegment(value: ThemeMode.system, label: Text(l.themeSystem)),
            ButtonSegment(value: ThemeMode.light, label: Text(l.themeLight)),
            ButtonSegment(value: ThemeMode.dark, label: Text(l.themeDark)),
          ],
          selected: {ref.watch(themeModeProvider)},
          onSelectionChanged: (s) =>
              ref.read(themeModeProvider.notifier).set(s.first),
        ),
        const SizedBox(height: 16),
        Text('Accent colour', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(spacing: 10, children: [
          for (var i = 0; i < habitPalette.length; i++)
            Semantics(
              label: 'Accent colour ${i + 1}',
              button: true,
              selected: ref.watch(accentProvider) == i,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => ref.read(accentProvider.notifier).set(i),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: habitPalette[i],
                  child: ref.watch(accentProvider) == i
                      ? const Icon(Icons.check, color: Colors.white, size: 18)
                      : null,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.emoji_events_outlined),
          title: Text(tr(context, 'Achievements')),
          subtitle: Builder(builder: (_) {
            final a = ref.watch(achievementsProvider);
            return Text('${unlockedCount(a)} of ${a.length} unlocked');
          }),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const AchievementsScreen())),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.workspace_premium_outlined),
          title: Text(tr(context, 'Habit Tracker Pro')),
          subtitle: Text(ref.watch(proProvider) ? 'Active' : 'See what is planned'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showPaywall(context),
        ),
        if (!kIsWeb)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr(context, 'Streak reminder')),
            subtitle: const Text('At 20:00 if habits are still open'),
            value: ref.watch(streakNudgeProvider),
            onChanged: (v) async {
              if (v) {
                final ok =
                    await ref.read(reminderServiceProvider).requestPermission();
                if (!ok) return;
              }
              ref.read(streakNudgeProvider.notifier).set(v);
            },
          ),
        if (!kIsWeb)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr(context, 'Weekly summary')),
            subtitle: Text(tr(context, 'A reminder on Sunday evenings')),
            value: ref.watch(weeklySummaryProvider),
            onChanged: (v) async {
              if (v) {
                final ok =
                    await ref.read(reminderServiceProvider).requestPermission();
                if (!ok) return;
              }
              ref.read(weeklySummaryProvider.notifier).set(v);
            },
          ),
        if (!kIsWeb)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('App lock'),
          subtitle: const Text('Ask for fingerprint, face or screen lock on open'),
          value: ref.watch(appLockProvider),
          onChanged: _setLock,
        ),
        const SizedBox(height: 8),
        Text(l.language, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            const ButtonSegment(value: 'en', label: Text('English')),
            const ButtonSegment(value: 'fr', label: Text('Français')),
            const ButtonSegment(value: 'ar', label: Text('العربية')),
          ],
          selected: {locale?.languageCode ?? 'en'},
          onSelectionChanged: (s) => ref
              .read(localeProvider.notifier)
              .set(Locale(s.first)),
        ),
        const SizedBox(height: 20),
        Text(l.yourData, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy_all_outlined),
          label: Text(l.copyJson),
          onPressed: () async {
            await Clipboard.setData(
                ClipboardData(text: ref.read(exportJsonProvider)));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l.copiedToClipboard)));
            }
          },
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.ios_share_outlined),
              label: Text(l.shareJson),
              onPressed: () => _share('habit-tracker.json', 'application/json',
                  ref.read(exportJsonProvider)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.table_chart_outlined),
              label: Text(l.shareCsv),
              onPressed: () {
                final habits = ref.read(habitsProvider).value ?? const [];
                final logs = ref.read(logsProvider).value ?? const [];
                _share(
                    'habit-log.csv',
                    'text/csv',
                    logsToCsv(logs, {for (final h in habits) h.id: h.name}));
              },
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.style_outlined),
              label: Text(tr(context, 'Export flashcards')),
              onPressed: () => _share(
                  'flashcards.tsv',
                  'text/tab-separated-values',
                  cardsToTsv(ref.read(cardsProvider).value ?? const [])),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.grade_outlined),
              label: Text(tr(context, 'Export grades')),
              onPressed: () => _share('grades.csv', 'text/csv',
                  marksToCsv(ref.read(marksProvider).value ?? const [])),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(Icons.restore_outlined),
          label: const Text('Restore from backup (paste JSON)'),
          onPressed: _restore,
        ),
        const SizedBox(height: 24),
        Text('Server: $apiBaseUrl',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}


class _ResetInput {
  _ResetInput(this.email, this.token, this.newPassword);
  final String email, token, newPassword;
}

class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.initialEmail});
  final String initialEmail;

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _token = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Reset password'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            const Text('Already have a reset token? Paste it with a new password.'),
            const SizedBox(height: 8),
            TextField(
                controller: _token,
                decoration: const InputDecoration(labelText: 'Reset token')),
            const SizedBox(height: 12),
            TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr(context, 'Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(
                  context,
                  _ResetInput(_email.text.trim(), _token.text.trim(), _password.text)),
              child: Text(_token.text.isEmpty ? 'Request token' : 'Change password')),
        ],
      );
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Delete server account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('This permanently deletes your account and all synced data '
              'on the server. Data on this device is kept.'),
          const SizedBox(height: 12),
          TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr(context, 'Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(context, _password.text),
              child: const Text('Delete')),
        ],
      );
}


class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog({required this.initial});
  final String initial;

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  late final _c = TextEditingController(
      text: widget.initial.contains('"habits"') ? widget.initial : '');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Restore backup'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Paste a backup made with "Copy JSON". Existing items on '
              'this device are kept; only missing ones are added.'),
          const SizedBox(height: 12),
          TextField(controller: _c, maxLines: 6, minLines: 3),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr(context, 'Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(context, _c.text),
              child: const Text('Restore')),
        ],
      );
}
