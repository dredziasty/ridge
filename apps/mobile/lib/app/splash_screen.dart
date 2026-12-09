import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/ui/ui.dart';

/// Boot screen matching the native Android 12+ Midnight Basalt SplashScreen.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.statusText});

  final String? statusText;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: RidgeTheme.systemOverlayStyle(Brightness.dark),
      child: Scaffold(
        backgroundColor: RidgePalette.darkCanvas,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RidgeLogo(
                    variant: RidgeLogoVariant.tile,
                    size: 76,
                    decorative: false,
                    label: 'Ridge',
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Ridge',
                    style: TextStyle(
                      fontFamily: RidgeTokens.sansFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: RidgePalette.darkInk,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        value: disableMotion ? 0.5 : null,
                        backgroundColor: RidgePalette.darkElevated,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          RidgePalette.darkAccent,
                        ),
                      ),
                    ),
                  ),
                  if (statusText != null && statusText!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      statusText!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: RidgeTokens.sansFamily,
                        fontSize: 13,
                        color: RidgePalette.darkInkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
