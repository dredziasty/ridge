import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

class RoutesScreen extends StatelessWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const RidgeAppBarTitle('Trasy')),
      body: const SafeArea(
        top: false,
        child: RidgeEmptyState(
          icon: Icons.route_outlined,
          title: 'Trasy w przygotowaniu',
          description: 'Twoje zapisane trasy pojawią się wkrótce.',
        ),
      ),
    );
  }
}
