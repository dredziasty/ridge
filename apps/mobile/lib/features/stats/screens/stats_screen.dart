import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const RidgeAppBarTitle('Statystyki')),
      body: const SafeArea(
        top: false,
        child: RidgeEmptyState(
          icon: Icons.bar_chart_rounded,
          title: 'Statystyki w przygotowaniu',
          description: 'Dystans, podejścia i punkty GOT pojawią się wkrótce.',
        ),
      ),
    );
  }
}
