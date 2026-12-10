import 'dart:io' show File;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/review.dart';
import '../providers.dart';

/// "This week vs last week" with the strongest and weakest habit.
class WeeklyReviewScreen extends ConsumerStatefulWidget {
  const WeeklyReviewScreen({super.key});

  @override
  ConsumerState<WeeklyReviewScreen> createState() => _WeeklyReviewScreenState();
}

class _WeeklyReviewScreenState extends ConsumerState<WeeklyReviewScreen> {
  final _cardKey = GlobalKey();

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    if (kIsWeb) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Sharing the image works in the phone app.')));
      return;
    }
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3); // 1080 x 1350
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/my-week.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'My week on Habit Tracker'));
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not create the image.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(weekReviewProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final up = r.delta > 0, same = r.delta == 0;
    final line = r.thisWeek == 0 && r.lastWeek == 0
        ? 'Log a few habits and your review will appear here.'
        : same
            ? 'Same as last week. Steady.'
            : up
                ? 'Up ${r.delta} on last week. Nice momentum.'
                : 'Down ${-r.delta} on last week. A small restart is enough.';

    Widget habitTile(String label, HabitWeek? w, IconData icon, Color c) => w == null
        ? const SizedBox.shrink()
        : Card(
            child: ListTile(
              leading: Icon(icon, color: c),
              title: Text(w.name),
              subtitle: Text('$label · ${w.done} of ${w.possible} so far'),
              trailing: Text('${(w.rate * 100).round()}%',
                  style: theme.textTheme.titleMedium),
            ),
          );

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly review'), actions: [
        IconButton(
            tooltip: 'Share as image',
            icon: const Icon(Icons.ios_share),
            onPressed: _share),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${r.thisWeek}',
                    style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.onPrimaryContainer)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text('completions this week\n(${r.lastWeek} last week)',
                        style: TextStyle(color: scheme.onPrimaryContainer))),
                Icon(
                    same
                        ? Icons.trending_flat
                        : up
                            ? Icons.trending_up
                            : Icons.trending_down,
                    size: 36,
                    color: scheme.onPrimaryContainer),
              ]),
              const SizedBox(height: 12),
              Text(line, style: TextStyle(color: scheme.onPrimaryContainer)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        habitTile('Strongest', r.best, Icons.local_fire_department_rounded,
            Colors.orange),
        habitTile('Needs attention', r.worst, Icons.flag_outlined, scheme.error),
        const SizedBox(height: 16),
        Text('Share your week', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Center(
          child: RepaintBoundary(
            key: _cardKey,
            child: _ReportCard(review: r, streak: ref.watch(bestStreakNowProvider)),
          ),
        ),
      ]),
    );
  }
}

/// The image people share. Fixed 360x450 logical size (4:5), captured at 3x.
class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.review, required this.streak});
  final WeekReview review;
  final int streak;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final up = review.delta > 0;
    return Container(
      width: 360,
      height: 450,
      padding: const EdgeInsets.all(28),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [Color(0xFF5B6CFF), Color(0xFF9B5BFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('MY WEEK',
            style: TextStyle(
                color: white, letterSpacing: 3, fontWeight: FontWeight.w700)),
        const Spacer(),
        Text('${review.thisWeek}',
            style: const TextStyle(
                color: white, fontSize: 96, fontWeight: FontWeight.w800, height: 1)),
        const Text('check-ins completed',
            style: TextStyle(color: white, fontSize: 18)),
        const SizedBox(height: 20),
        if (review.thisWeek > 0 || review.lastWeek > 0)
          Text(
              review.delta == 0
                  ? 'Same as last week'
                  : up
                      ? '+${review.delta} vs last week'
                      : '${review.delta} vs last week',
              style: const TextStyle(
                  color: white, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (streak > 0)
          Text('🔥 $streak day streak',
              style: const TextStyle(color: white, fontSize: 18)),
        if (review.best != null)
          Text('⭐ Strongest: ${review.best!.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: white, fontSize: 18)),
        const Spacer(),
        const Text('Habit Tracker',
            style: TextStyle(color: white, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
