import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const RidgeAppBarTitle('Mapa')),
      body: const SafeArea(
        top: false,
        child: RidgeEmptyState(
          icon: Icons.terrain_outlined,
          title: 'Mapa w przygotowaniu',
          description: 'Szlaki i nawigacja pojawią się wkrótce.',
        ),
      ),
    );
  }
}
