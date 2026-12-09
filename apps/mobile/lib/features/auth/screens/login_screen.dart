import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme_mode_provider.dart';
import '../../../shared/api/server_config.dart';
import '../../../shared/ui/ui.dart';
import '../model/auth_models.dart';
import '../state/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _urlController;
  bool _hydratedUrl = false;

  @override
  void initState() {
    super.initState();
    final lockedUrl = ref.read(lockedServerUrlProvider);
    final savedUrl = ref.read(authControllerProvider).serverConfig?.displayUrl;
    final initialUrl = lockedUrl ?? savedUrl ?? '';
    _urlController = TextEditingController(text: initialUrl);
    _hydratedUrl = initialUrl.isNotEmpty;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final next = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    ref.read(themeModeProvider.notifier).setThemeMode(next);
  }

  Future<void> _onSignIn() async {
    FocusScope.of(context).unfocus();
    final targetUrl = ref.read(lockedServerUrlProvider) ?? _urlController.text;
    await ref.read(authControllerProvider.notifier).signInWithSso(targetUrl);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final lockedServerUrl = ref.watch(lockedServerUrlProvider);
    final isServerLocked = lockedServerUrl != null;
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    if (!isServerLocked && !_hydratedUrl && auth.serverConfig != null) {
      _hydratedUrl = true;
      final saved = auth.serverConfig!.displayUrl;
      if (saved.isNotEmpty && _urlController.text.isEmpty) {
        _urlController.text = saved;
      }
    }

    final isBusy = auth.status == AuthStatus.authenticating;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: RidgeTheme.systemOverlayStyle(brightness),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, right: 12),
                  child: IconButton(
                    onPressed: _toggleTheme,
                    tooltip: isDark ? 'Tryb jasny' : 'Tryb ciemny',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      isDark
                          ? Icons.wb_sunny_outlined
                          : Icons.dark_mode_outlined,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: RidgeSectionSurface(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Center(
                              child: RidgeLogo(
                                variant: RidgeLogoVariant.tile,
                                size: 56,
                                decorative: false,
                                label: 'Ridge',
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Ridge',
                              style: textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Planer tras górskich i studio modeli 3D.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: tokens.inkMuted,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            if (!isServerLocked) ...[
                              const SizedBox(height: 24),
                              RidgeTextField(
                                label: 'Adres serwera',
                                controller: _urlController,
                                hintText: 'https://ridge.twojadomena.pl',
                                keyboardType: TextInputType.url,
                                textInputAction: TextInputAction.done,
                                monospace: true,
                                enabled: !isBusy,
                                prefixIcon: Icon(
                                  Icons.dns_outlined,
                                  size: 20,
                                  color: tokens.inkMuted,
                                ),
                                onChanged: (_) {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearMessages();
                                },
                                onSubmitted: (_) => _onSignIn(),
                              ),
                            ],
                            if (auth.errorMessage != null) ...[
                              const SizedBox(height: 16),
                              RidgeInlineBanner(
                                message: auth.errorMessage!,
                                tone: RidgeTone.danger,
                              ),
                            ] else if (auth.noticeMessage != null) ...[
                              const SizedBox(height: 16),
                              RidgeInlineBanner(
                                message: auth.noticeMessage!,
                                tone: RidgeTone.info,
                              ),
                            ],
                            const SizedBox(height: 20),
                            RidgePrimaryButton(
                              label: 'Zaloguj się przez SSO',
                              icon: Icons.key_rounded,
                              isLoading: isBusy,
                              onPressed: isBusy ? null : _onSignIn,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
