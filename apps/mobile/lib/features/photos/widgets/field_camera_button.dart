import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../map/widgets/map_search_pill.dart';

/// 56x56 dp glove-ready frosted field camera button for 1-tap photo capture during
/// active navigation or GPS recording.
class FieldCameraButton extends StatelessWidget {
  const FieldCameraButton({
    super.key,
    required this.onPressed,
    this.isBusy = false,
  });

  final VoidCallback onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: 'Zrób zdjęcie',
      child: Semantics(
        button: true,
        label: 'Zrób zdjęcie',
        child: FrostedHudFrame(
          radius: RidgeTokens.radiusMd,
          fillColor: tokens.surface.withValues(
            alpha: disableAnimations ? 0.96 : 0.84,
          ),
          borderColor: tokens.line,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: isBusy ? null : onPressed,
              borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Center(
                  child: isBusy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: tokens.accent,
                          ),
                        )
                      : Icon(
                          Icons.photo_camera_outlined,
                          size: 24,
                          color: tokens.ink,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
