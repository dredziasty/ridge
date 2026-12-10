import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

/// Flush-left profile navigation entry card matching Ridge Mobile's quiet instrument style
/// (no leading tick icon, no redundant healthy-state pills).
class ProfileNavEntryCard extends StatelessWidget {
  const ProfileNavEntryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.monospaceSubtitle = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool monospaceSubtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusLg),
        side: BorderSide(color: tokens.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.all(RidgeTokens.spaceLg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: monospaceSubtitle
                            ? tokens.telemetryStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: tokens.inkSecondary,
                              )
                            : textTheme.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: tokens.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
