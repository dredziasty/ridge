import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';
import '../state/place_search_controller.dart';
import 'place_result_row.dart';

/// Material 3 modal sheet for searching peaks, huts, and saddles (`/places/search` & `/places/recent`).
class PlaceSearchSheet extends ConsumerStatefulWidget {
  const PlaceSearchSheet({super.key, required this.onSelectPlace});

  final ValueChanged<PlaceResult> onSelectPlace;

  @override
  ConsumerState<PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends ConsumerState<PlaceSearchSheet> {
  late final TextEditingController _inputController;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(placeSearchControllerProvider).query;
    _inputController = TextEditingController(text: initialQuery);
    Future.microtask(() {
      ref.read(placeSearchControllerProvider.notifier).loadRecent();
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _pickPlace(PlaceResult place) {
    ref.read(placeSearchControllerProvider.notifier).upsertLocalRecent(place);
    widget.onSelectPlace(place);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(placeSearchControllerProvider);
    final notifier = ref.read(placeSearchControllerProvider.notifier);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final viewportHeight = MediaQuery.sizeOf(context).height;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: viewportHeight > 0
                ? viewportHeight * 0.82
                : double.infinity,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(RidgeTokens.radiusLg),
              ),
              border: Border(top: BorderSide(color: tokens.line)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    decoration: BoxDecoration(
                      color: tokens.lineStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inputController,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: notifier.updateQuery,
                          style: textTheme.bodyLarge,
                          decoration: InputDecoration(
                            hintText:
                                'Szukaj szczytu, schroniska, przełęczy...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: tokens.inkMuted,
                            ),
                            suffixIcon: search.isLoading
                                ? Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: tokens.accent,
                                      ),
                                    ),
                                  )
                                : search.query.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Wyczyść',
                                    onPressed: () {
                                      _inputController.clear();
                                      notifier.clearQuery();
                                    },
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: tokens.inkSecondary,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Zamknij',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          Icons.close_rounded,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(color: tokens.lineSubtle),
                if (search.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: RidgeInlineBanner(
                      message: search.errorMessage!,
                      tone: RidgeTone.warning,
                    ),
                  ),
                if (search.showingRecent && search.recent.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 16,
                          color: tokens.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'OSTATNIE WYSZUKIWANIA',
                            style: textTheme.labelSmall?.copyWith(
                              color: tokens.inkMuted,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        RidgeGhostButton(
                          label: 'Wyczyść',
                          onPressed: notifier.clearRecent,
                        ),
                      ],
                    ),
                  ),
                Flexible(child: _buildBody(search, notifier)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(PlaceSearchState search, PlaceSearchController notifier) {
    if (search.showingRecent &&
        search.isLoadingRecent &&
        search.recent.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RidgeSkeletonBox(height: 52),
            SizedBox(height: 8),
            RidgeSkeletonBox(height: 52),
          ],
        ),
      );
    }

    if (!search.showingRecent && !search.indexed) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: RidgeEmptyState(
          icon: Icons.terrain_outlined,
          title: 'Baza miejsc jest pusta',
          description:
              'Zaimportuj szczyty i schroniska na serwerze Ridge (just import-places).',
        ),
      );
    }

    final items = search.visibleItems;
    if (items.isEmpty) {
      if (search.showingRecent) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: RidgeEmptyState(
            icon: Icons.search_rounded,
            title: 'Wyszukaj miejsce w górach',
            description:
                'Wpisz co najmniej 2 znaki, aby znaleźć szczyt, schronisko, przełęcz lub parking.',
          ),
        );
      }
      if (search.isLoading) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RidgeSkeletonBox(height: 52),
              SizedBox(height: 8),
              RidgeSkeletonBox(height: 52),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: RidgeEmptyState(
          icon: Icons.search_off_rounded,
          title: 'Brak wyników',
          description:
              'Nie znaleziono miejsc pasujących do „${search.trimmedQuery}”.',
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final place = items[index];
        return PlaceResultRow(
          place: place,
          showRemove: search.showingRecent,
          onTap: () => _pickPlace(place),
          onRemove: () => notifier.removeRecent(place.id),
        );
      },
    );
  }
}
