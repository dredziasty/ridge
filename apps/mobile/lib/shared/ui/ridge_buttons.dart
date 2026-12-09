import 'package:material_ui/material_ui.dart';

import 'ridge_tokens.dart';

/// Primary field-ready CTA button (56 dp height for reliable outdoor/gloved taps).
class RidgePrimaryButton extends StatelessWidget {
  const RidgePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final effectivePressed = isLoading ? null : onPressed;

    return FilledButton(
      onPressed: effectivePressed,
      style: FilledButton.styleFrom(
        minimumSize: Size(fullWidth ? double.infinity : 48, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        backgroundColor: tokens.accent,
        foregroundColor: tokens.onAccent,
        disabledBackgroundColor: isLoading
            ? tokens.accent
            : tokens.accent.withValues(alpha: 0.4),
        disabledForegroundColor: isLoading
            ? tokens.onAccent
            : tokens.onAccent.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      child: _ButtonContent(
        label: label,
        icon: icon,
        isLoading: isLoading,
        spinnerColor: tokens.onAccent,
      ),
    );
  }
}

/// Secondary tonal button (>= 48 dp touch target) with 1px hairline border.
class RidgeSecondaryButton extends StatelessWidget {
  const RidgeSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final effectivePressed = isLoading ? null : onPressed;

    return OutlinedButton(
      onPressed: effectivePressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(fullWidth ? double.infinity : 48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: tokens.elevated,
        foregroundColor: tokens.ink,
        disabledForegroundColor: isLoading ? tokens.ink : tokens.inkMuted,
        side: BorderSide(color: tokens.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      child: _ButtonContent(
        label: label,
        icon: icon,
        isLoading: isLoading,
        spinnerColor: tokens.ink,
      ),
    );
  }
}

/// Destructive button (>= 48 dp touch target) using soft wash or solid danger fill.
class RidgeDangerButton extends StatelessWidget {
  const RidgeDangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.solid = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool solid;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final effectivePressed = isLoading ? null : onPressed;
    final bg = solid ? tokens.dangerSolid : tokens.dangerSoft;
    final fg = solid ? Colors.white : tokens.danger;

    return OutlinedButton(
      onPressed: effectivePressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(fullWidth ? double.infinity : 48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: bg,
        foregroundColor: fg,
        disabledForegroundColor: isLoading ? fg : fg.withValues(alpha: 0.45),
        side: BorderSide(
          color: solid
              ? tokens.dangerSolid
              : tokens.danger.withValues(alpha: 0.35),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      child: _ButtonContent(
        label: label,
        icon: icon,
        isLoading: isLoading,
        spinnerColor: fg,
      ),
    );
  }
}

/// Low-emphasis ghost action enforcing a 48x48 dp minimum touch target.
class RidgeGhostButton extends StatelessWidget {
  const RidgeGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        foregroundColor: tokens.inkSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      child: _ButtonContent(
        label: label,
        icon: icon,
        isLoading: false,
        spinnerColor: tokens.inkSecondary,
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.isLoading,
    required this.spinnerColor,
  });

  final String label;
  final IconData? icon;
  final bool isLoading;
  final Color spinnerColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
            ),
          ),
          const SizedBox(width: 10),
        ] else if (icon != null) ...[
          Icon(icon, size: 18),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(label, textAlign: TextAlign.center, softWrap: true),
        ),
      ],
    );
  }
}
