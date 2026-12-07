import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/remote/api_client.dart';
import '../../domain/sync/sync_ports.dart';
import '../providers.dart';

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

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (signedIn == true) ...[
          const ListTile(
            leading: Icon(Icons.cloud_done_outlined),
            title: Text('Sync is on'),
            subtitle: Text('Your habits are backed up and shared across your devices.'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () async {
              await ref.read(sessionProvider.notifier).signOut();
            },
            child: const Text('Sign out (keeps data on this device)'),
          ),
        ] else ...[
          Text(
            _register ? 'Create an account' : 'Sign in to sync',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          const Text('Optional. Everything works offline without an account.'),
          const SizedBox(height: 20),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password (min 8 characters)'),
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
                : Text(_register ? 'Create account' : 'Sign in'),
          ),
          TextButton(
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? 'I already have an account' : 'Create an account'),
          ),
        ],
        const SizedBox(height: 24),
        Text('Server: $apiBaseUrl',
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}
