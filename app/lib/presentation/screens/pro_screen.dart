import '../../l10n/extra.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/pro.dart';
import '../providers.dart';

/// What Pro includes. Purchases are not wired up yet, so this screen only
/// describes the plan; see lib/domain/pro.dart.
class ProScreen extends ConsumerWidget {
  const ProScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPro = ref.watch(proProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Habit Tracker Pro'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
                colors: [scheme.primary, scheme.tertiary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.workspace_premium_rounded,
                size: 40, color: scheme.onPrimary),
            const SizedBox(height: 12),
            Text(isPro ? 'You have Pro' : 'Go further with Pro',
                style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onPrimary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Your data always stays yours: free or Pro, everything works offline.',
                style: TextStyle(color: scheme.onPrimary)),
          ]),
        ),
        const SizedBox(height: 20),
        for (final b in proBenefits.values)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.check_circle, color: scheme.primary),
            title: Text(b),
          ),
        const SizedBox(height: 16),
        if (!isPro)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Pro is not on sale yet. Everything in this app is currently '
                  'free to use, with no limits.'),
            ),
          ),
        if (kDebugMode) ...[
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Developer: simulate Pro'),
            subtitle: const Text('Debug builds only'),
            value: isPro,
            onChanged: (v) => ref.read(proProvider.notifier).set(v),
          ),
        ],
      ]),
    );
  }
}

/// Opens the paywall; used wherever a free limit is hit.
Future<void> showPaywall(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const ProScreen()));
