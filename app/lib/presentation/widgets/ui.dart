import 'package:material_ui/material_ui.dart';

/// A rounded square holding an icon or an emoji, tinted with [color].
class IconTile extends StatelessWidget {
  const IconTile(
      {super.key, this.icon, this.emoji, this.letter, required this.color, this.size = 44});
  final IconData? icon;
  final String? emoji;

  /// A single letter drawn in [color] when there is no icon or emoji.
  final String? letter;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: emoji != null && emoji!.isNotEmpty
          ? Text(emoji!, style: TextStyle(fontSize: size * 0.5))
          : (letter != null && icon == null)
              ? Text(letter!,
                  style: TextStyle(
                      color: color, fontSize: size * 0.46, fontWeight: FontWeight.w800))
              : Icon(icon ?? Icons.circle, color: color, size: size * 0.52),
    );
  }
}

/// Small bold heading above a group of cards.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(children: [
        Expanded(
          child: Text(text,
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: theme.colorScheme.onSurfaceVariant)),
        ),
        ?trailing,
      ]),
    );
  }
}

/// A heading plus one card whose rows are separated by hairlines.
class GroupCard extends StatelessWidget {
  const GroupCard(
      {super.key, this.title, required this.children, this.padding, this.dividers = true});
  final String? title;
  final List<Widget> children;
  final EdgeInsets? padding;

  /// Hairlines between the rows.
  final bool dividers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (title != null) SectionLabel(title!),
      Card(
        child: Padding(
          padding: padding ?? const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0 && dividers)
                Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
              children[i],
            ],
          ]),
        ),
      ),
    ]);
  }
}

/// A dashboard tile: tinted icon, title and a one-line status.
class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconTile(icon: icon, color: color, size: 40),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ]),
              ]),
        ),
      ),
    );
  }
}

/// A full-width gradient banner with a decorative circle, used for the main
/// call to action of a screen.
class GradientBanner extends StatelessWidget {
  const GradientBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
    this.trailing,
  });
  final String title, subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = scheme.onPrimary;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.65)!],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Positioned(
                right: -30,
                top: -30,
                child: _Dot(110, on.withValues(alpha: 0.10))),
            Positioned(
                right: 40,
                bottom: -40,
                child: _Dot(80, on.withValues(alpha: 0.08))),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                      color: on.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: on),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        style: TextStyle(
                            color: on, fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(color: on.withValues(alpha: 0.85))),
                  ]),
                ),
                trailing ?? Icon(Icons.arrow_forward_rounded, color: on),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.size, this.color);
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// The round tick / progress button at the end of a habit row.
class CheckButton extends StatelessWidget {
  const CheckButton({
    super.key,
    required this.color,
    required this.done,
    required this.onTap,
    required this.tooltip,
    this.progress,
    this.idleIcon = Icons.check_rounded,
  });
  final Color color;
  final bool done;
  final VoidCallback? onTap;
  final String tooltip;

  /// 0..1 draws a progress ring (for measured habits); null = plain circle.
  final double? progress;
  final IconData idleIcon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        checked: done,
        label: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(alignment: Alignment.center, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? color : Colors.transparent,
                  border: Border.all(
                      color: done ? color : color.withValues(alpha: 0.45), width: 2),
                ),
                child: Icon(done ? Icons.check_rounded : idleIcon,
                    size: 22,
                    color: done ? Colors.white : color.withValues(alpha: onTap == null ? 0.3 : 0.9)),
              ),
              if (progress != null && !done)
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 3,
                    color: color,
                    backgroundColor: Colors.transparent,
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
