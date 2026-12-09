import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/ui/ui.dart';
import 'router.dart';
import 'theme_mode_provider.dart';

class RidgeApp extends ConsumerWidget {
  const RidgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Ridge',
      debugShowCheckedModeBanner: false,
      theme: RidgeTheme.light(),
      darkTheme: RidgeTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
