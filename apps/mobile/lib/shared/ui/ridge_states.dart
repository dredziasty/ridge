import 'package:material_ui/material_ui.dart';

import 'ridge_buttons.dart';
import 'ridge_tokens.dart';

enum RidgeTone { neutral, accent, info, success, warning, danger }

(Color ink, Color wash, Color border) _resolveToneColors(
  RidgeTokens tokens,
  RidgeTone tone,
) {
  return switch (tone) {
    RidgeTone.neutral => (tokens.inkSecondary, tokens.elevated, tokens.line),
    RidgeTone.accent => (
      tokens.accent,
      tokens.accentSoft,
      tokens.accent.withValues(alpha: 0.35),
    ),
    RidgeTone.info => (
      tokens.info,
      tokens.infoSoft,
      tokens.info.withValues(alpha: 0.35),
    ),
    RidgeTone.success => (
      tokens.success,
      tokens.successSoft,
      tokens.success.withValues(alpha: 0.35),
    ),
    RidgeTone.warning => (
      tokens.warning,
      tokens.warningSoft,
      tokens.warning.withValues(alpha: 0.35),
    ),
    RidgeTone.danger => (
      tokens.danger,
      tokens.dangerSoft,
      tokens.danger.withValues(alpha: 0.35),
    ),
  };
}

/// Shadowless tonal surface with 1px hairline border following Structural Float Rule.
class RidgeSectionSurface extends StatelessWidget {
  const RidgeSectionSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(RidgeTokens.spaceLg),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
        border: Border.all(color: tokens.line),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Quiet Status Wash inline banner for errors, offline notices, or confirmations.
class RidgeInlineBanner extends StatelessWidget {
  const RidgeInlineBanner({
    super.key,
    required this.message,
    this.tone = RidgeTone.danger,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.opaqueBackdrop = false,
  });

  final String message;
  final RidgeTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool opaqueBackdrop;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final (ink, wash, border) = _resolveToneColors(tokens, tone);
    final hasAction = actionLabel != null && onAction != null;
    final backgroundColor = opaqueBackdrop
        ? Color.alphaBlend(wash, tokens.surface)
        : wash;
    final resolvedIcon =
        icon ??
        switch (tone) {
          RidgeTone.danger => Icons.error_outline_rounded,
          RidgeTone.warning => Icons.warning_amber_rounded,
          RidgeTone.success => Icons.check_circle_outline_rounded,
          RidgeTone.info || RidgeTone.accent => Icons.info_outline_rounded,
          RidgeTone.neutral => Icons.circle_outlined,
        };

    return Semantics(
      liveRegion: tone == RidgeTone.danger || tone == RidgeTone.warning,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
          border: Border.all(
            color: opaqueBackdrop ? ink.withValues(alpha: 0.55) : border,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 14, hasAction ? 4 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(resolvedIcon, size: 18, color: ink),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
              if (hasAction) ...[
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: RidgeGhostButton(
                    label: actionLabel!,
                    onPressed: onAction,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact pill badge with semantic status dot (online, offline, cached session).
class RidgeStatusPill extends StatelessWidget {
  const RidgeStatusPill({
    super.key,
    required this.label,
    this.tone = RidgeTone.neutral,
    this.icon,
  });

  final String label;
  final RidgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final (ink, wash, border) = _resolveToneColors(tokens, tone);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: wash,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Icon(icon, size: 14, color: ink)
            else
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm instrument empty state that explains the surface rather than saying "nothing here".
class RidgeEmptyState extends StatelessWidget {
  const RidgeEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.statusLabel,
    this.statusTone = RidgeTone.neutral,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? statusLabel;
  final RidgeTone statusTone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(RidgeTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: tokens.elevated,
                  borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
                  border: Border.all(color: tokens.line),
                ),
                child: Icon(icon, size: 26, color: tokens.inkSecondary),
              ),
              const SizedBox(height: RidgeTokens.spaceLg),
              Text(
                title,
                style: textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: RidgeTokens.spaceSm),
              Text(
                description,
                style: textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (statusLabel != null) ...[
                const SizedBox(height: RidgeTokens.spaceLg),
                RidgeStatusPill(label: statusLabel!, tone: statusTone),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: RidgeTokens.spaceXl),
                RidgeSecondaryButton(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle tonal skeleton placeholder honoring system Reduce Motion settings.
class RidgeSkeletonBox extends StatefulWidget {
  const RidgeSkeletonBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.borderRadius = RidgeTokens.radiusSm,
  });

  final double height;
  final double width;
  final double borderRadius;

  @override
  State<RidgeSkeletonBox> createState() => _RidgeSkeletonBoxState();
}

class _RidgeSkeletonBoxState extends State<RidgeSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          tokens.elevated,
          tokens.hover,
          _controller.value,
        )!;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}
