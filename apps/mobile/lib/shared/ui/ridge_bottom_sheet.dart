import 'package:material_ui/material_ui.dart';

import 'ridge_tokens.dart';

/// Pure Material 3 modal bottom sheet shell following "The Alpine Instrument" flat surface rules.
class RidgeBottomSheetShell extends StatelessWidget {
  const RidgeBottomSheetShell({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.maxHeightFactor = 0.85,
    this.includeKeyboardInset = false,
    this.showCloseButton = true,
    this.showDragHandle = true,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final double maxHeightFactor;
  final bool includeKeyboardInset;
  final bool showCloseButton;
  final bool showDragHandle;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final viewInsets = includeKeyboardInset
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(RidgeTokens.radiusLg),
            ),
            border: Border(top: BorderSide(color: tokens.line)),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: viewInsets),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showDragHandle) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: tokens.lineStrong,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
                Padding(
                  padding: showCloseButton
                      ? EdgeInsets.fromLTRB(20, showDragHandle ? 6 : 12, 8, 6)
                      : EdgeInsets.fromLTRB(
                          20,
                          showDragHandle ? 10 : 16,
                          20,
                          12,
                        ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: textTheme.titleLarge),
                            if (subtitle != null && subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: tokens.inkMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (showCloseButton)
                        IconButton(
                          tooltip: 'Zamknij',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed:
                              onClose ?? () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: tokens.inkSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, color: tokens.lineSubtle),
                Flexible(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
