import 'package:flutter/foundation.dart';

import '../model/photo_models.dart';

const Object _photosSentinel = Object();

/// Immutable state owned by `RoutePhotosController` for a single route.
@immutable
class RoutePhotosState {
  const RoutePhotosState({
    required this.routeId,
    this.photos = const <RoutePhoto>[],
    this.isLoading = true,
    this.isMatchingGpx = false,
    this.isMutating = false,
    this.errorMessage,
    this.imageHeaders = const <String, String>{},
  });

  final String routeId;
  final List<RoutePhoto> photos;
  final bool isLoading;
  final bool isMatchingGpx;
  final bool isMutating;
  final String? errorMessage;
  final Map<String, String> imageHeaders;

  List<RoutePhoto> get geotaggedPhotos =>
      photos.where((p) => p.hasLocation).toList(growable: false);

  int get unpinnedWithTimestampCount => photos
      .where(
        (p) => !p.hasLocation && p.takenAt != null && p.takenAt!.isNotEmpty,
      )
      .length;

  bool get hasAnyTimestampedPhoto =>
      photos.any((p) => p.takenAt != null && p.takenAt!.isNotEmpty);

  RoutePhotosState copyWith({
    List<RoutePhoto>? photos,
    bool? isLoading,
    bool? isMatchingGpx,
    bool? isMutating,
    Object? errorMessage = _photosSentinel,
    Map<String, String>? imageHeaders,
  }) {
    return RoutePhotosState(
      routeId: routeId,
      photos: photos ?? this.photos,
      isLoading: isLoading ?? this.isLoading,
      isMatchingGpx: isMatchingGpx ?? this.isMatchingGpx,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: identical(errorMessage, _photosSentinel)
          ? this.errorMessage
          : errorMessage as String?,
      imageHeaders: imageHeaders ?? this.imageHeaders,
    );
  }
}
