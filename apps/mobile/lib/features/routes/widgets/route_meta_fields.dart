import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';

/// Tappable trip-date field with optional 48x48dp clear button for `RouteMetaSheet`.
class RouteDatePickerField extends StatelessWidget {
  const RouteDatePickerField({
    super.key,
    required this.tripDate,
    required this.enabled,
    required this.onPickDate,
    required this.onClearDate,
  });

  final String? tripDate;
  final bool enabled;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Data wycieczki',
          style: textTheme.labelMedium?.copyWith(color: tokens.inkSecondary),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Material(
                color: tokens.elevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                  side: BorderSide(color: tokens.line),
                ),
                child: InkWell(
                  onTap: enabled ? onPickDate : null,
                  borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: tokens.inkMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              tripDate != null
                                  ? formatTripDatePolish(tripDate!)
                                  : 'Brak daty',
                              style: tripDate != null
                                  ? tokens.telemetryStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: tokens.ink,
                                    )
                                  : textTheme.bodyLarge?.copyWith(
                                      color: tokens.inkMuted,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (enabled && tripDate != null) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Wyczyść datę wycieczki',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onClearDate,
                icon: Icon(Icons.close_rounded, color: tokens.inkSecondary),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Tag chips editor with inline add field and Polish mountain tag suggestions.
class RouteTagEditor extends StatelessWidget {
  const RouteTagEditor({
    super.key,
    required this.tags,
    required this.tagController,
    required this.canEdit,
    required this.isBusy,
    required this.onAddTag,
    required this.onRemoveTag,
  });

  final List<String> tags;
  final TextEditingController tagController;
  final bool canEdit;
  final bool isBusy;
  final ValueChanged<String> onAddTag;
  final ValueChanged<String> onRemoveTag;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final existingLower = tags.map((t) => t.toLowerCase()).toSet();
    final suggestions = suggestedRouteTags
        .where((s) => !existingLower.contains(s.toLowerCase()))
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tagi',
          style: textTheme.labelMedium?.copyWith(color: tokens.inkSecondary),
        ),
        const SizedBox(height: 8),
        if (tags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in tags)
                InputChip(
                  label: Text(tag),
                  onDeleted: canEdit && !isBusy ? () => onRemoveTag(tag) : null,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  backgroundColor: tokens.accentSoft,
                  side: BorderSide(color: tokens.accent.withValues(alpha: 0.4)),
                  labelStyle: textTheme.labelMedium?.copyWith(
                    color: tokens.accent,
                  ),
                  deleteIconColor: tokens.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ] else if (!canEdit)
          Text(
            'Brak tagów',
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
        if (canEdit) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: tagController,
                  enabled: !isBusy,
                  textInputAction: TextInputAction.done,
                  onSubmitted: onAddTag,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    hintText: 'Dodaj tag (np. Tatry, KGP)...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RidgeSecondaryButton(
                label: 'Dodaj',
                onPressed: isBusy ? null : () => onAddTag(tagController.text),
              ),
            ],
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final sugg in suggestions)
                  ActionChip(
                    avatar: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: tokens.inkSecondary,
                    ),
                    label: Text(sugg),
                    onPressed: isBusy ? null : () => onAddTag(sugg),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    backgroundColor: tokens.elevated,
                    side: BorderSide(color: tokens.lineSubtle),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: tokens.inkSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
