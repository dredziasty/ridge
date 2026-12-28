import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';
import 'package:ridge_mobile/features/auth/state/auth_controller.dart';
import 'package:ridge_mobile/features/photos/api/photos_api.dart';
import 'package:ridge_mobile/features/photos/model/photo_models.dart';
import 'package:ridge_mobile/features/photos/state/photo_upload_queue.dart';
import 'package:ridge_mobile/features/photos/state/route_photos_controller.dart';
import 'package:ridge_mobile/features/routes/state/routes_list_controller.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';
import 'package:ridge_mobile/shared/db/app_database.dart';
import 'package:ridge_mobile/shared/platform/connectivity_adapter.dart';
import 'package:ridge_mobile/shared/platform/photo_picker_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthController extends AuthController {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    connectionMode: ConnectionMode.online,
  );
}

class _TestRoutesListController extends RoutesListController {
  @override
  RoutesListState build() => const RoutesListState(isInitialLoading: false);

  @override
  Future<void> refresh({bool silent = false}) async {}
}

class _FakeConnectivityAdapter implements ConnectivityAdapter {
  NetworkTransport transport = NetworkTransport.wifi;
  Duration transportDelay = Duration.zero;
  final StreamController<NetworkTransport> _ctrl =
      StreamController<NetworkTransport>.broadcast();

  void emit(NetworkTransport next) {
    transport = next;
    _ctrl.add(next);
  }

  @override
  Future<NetworkTransport> currentTransport() async {
    if (transportDelay > Duration.zero) {
      await Future<void>.delayed(transportDelay);
    }
    return transport;
  }

  @override
  Stream<NetworkTransport> watchTransport() => _ctrl.stream;

  Future<void> dispose() => _ctrl.close();
}

class _FakePhotoPickerAdapter implements PhotoPickerAdapter {
  final List<String> deletedPaths = <String>[];
  List<PickedPhotoFile> galleryFiles = const <PickedPhotoFile>[];

  @override
  Future<PickedPhotoFile?> captureFromCamera() async => null;

  @override
  Future<List<PickedPhotoFile>> pickFromGallery() async => galleryFiles;

  @override
  Future<void> deleteLocalFile(String path) async {
    deletedPaths.add(path);
  }
}

class _FakePhotosApi extends PhotosApi {
  _FakePhotosApi()
    : super(
        RidgeApiClient(
          readBaseUrl: () => 'https://ridge.example.com/api',
          readToken: () => 'tok-1',
        ),
      );

  ApiError? uploadError;
  Duration uploadDelay = Duration.zero;
  Future<void> Function(String filename)? onBeforeUpload;
  final List<({String routeId, String filename, double? lon, double? lat})>
  uploaded = [];
  List<RoutePhoto> fetchedPhotos = const <RoutePhoto>[];

  @override
  Future<List<RoutePhoto>> fetchRoutePhotos(String routeId) async =>
      fetchedPhotos;

  @override
  Future<RoutePhoto> uploadRoutePhoto({
    required String routeId,
    required String filePath,
    required String filename,
    required int tzOffsetMinutes,
    double? lon,
    double? lat,
    String? takenAt,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    if (onBeforeUpload != null) {
      await onBeforeUpload!(filename);
    }
    if (uploadDelay > Duration.zero) {
      await Future<void>.delayed(uploadDelay);
    }
    if (uploadError != null) throw uploadError!;
    uploaded.add((routeId: routeId, filename: filename, lon: lon, lat: lat));
    onSendProgress?.call(100, 100);
    return RoutePhoto(
      id: 'srv-ph-${uploaded.length}',
      routeId: routeId,
      originalFilename: filename,
      status: PhotoProcessingStatus.pending,
      lon: lon,
      lat: lat,
      locationSource: lon != null
          ? PhotoLocationSource.exif
          : PhotoLocationSource.none,
      createdAt: '2026-08-15T12:00:00Z',
    );
  }
}

class _FakeRealtimeSocket implements RealtimeSocket {
  final StreamController<Object?> controller =
      StreamController<Object?>.broadcast();

  @override
  Stream<Object?> get messages => controller.stream;

  @override
  void sendText(String data) {}

  @override
  Future<void> close() => controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('computePhotoRetryBackoff escalates exponentially and caps at 300s', () {
    expect(computePhotoRetryBackoff(1), const Duration(seconds: 5));
    expect(computePhotoRetryBackoff(2), const Duration(seconds: 20));
    expect(computePhotoRetryBackoff(3), const Duration(seconds: 60));
    expect(computePhotoRetryBackoff(4), const Duration(seconds: 180));
    expect(computePhotoRetryBackoff(5), const Duration(seconds: 300));
    expect(computePhotoRetryBackoff(9), const Duration(seconds: 300));
  });

  test('RoutePhotoDto maps fields, resolves URLs, and round-trips cache', () {
    final dto = RoutePhotoDto.fromJson(const <String, dynamic>{
      'id': 'p-1',
      'route_id': 'r-1',
      'uploader_display_name': 'Anna',
      'original_filename': 'rysy.jpg',
      'status': 'ready',
      'width': 1600,
      'height': 1200,
      'size_bytes': 420000,
      'taken_at': '2026-08-14T09:30:00Z',
      'lon': 20.088,
      'lat': 49.179,
      'location_source': 'gpx_time',
      'url': '/routes/r-1/photos/p-1/file',
      'thumb_url': '/routes/r-1/photos/p-1/thumb',
      'created_at': '2026-08-14T12:00:00Z',
    });
    final domain = dto.toDomain(
      resolveUrl: (path) => 'https://ridge.example.com/api$path',
    );
    expect(domain.isReady, isTrue);
    expect(domain.locationSource, PhotoLocationSource.gpxTime);
    expect(
      domain.url,
      'https://ridge.example.com/api/routes/r-1/photos/p-1/file',
    );
    expect(domain.coord?.lat, closeTo(49.179, 1e-6));

    final decoded = tryDecodeRoutePhotoCache(encodeRoutePhotoCache(domain));
    expect(decoded?.id, 'p-1');
    expect(decoded?.locationSource, PhotoLocationSource.gpxTime);
  });

  test(
    'PhotoUploadQueue respects Wi-Fi-only gating and flushes on Wi-Fi switch',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()
        ..transport = NetworkTransport.cellular;
      final picker = _FakePhotoPickerAdapter();
      final api = _FakePhotosApi();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final queue = container.read(photoUploadQueueProvider.notifier);
      await queue.setWifiOnly(true);
      await queue.enqueuePhoto(
        file: const PickedPhotoFile(
          localPath: '/tmp/field_1.jpg',
          filename: 'field_1.jpg',
        ),
        routeId: 'r-10',
        lon: 20.05,
        lat: 49.21,
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      // Blocked on cellular when Wi-Fi-only is enabled.
      expect(api.uploaded, isEmpty);
      expect(container.read(photoUploadQueueProvider).pendingCount, 1);
      expect(container.read(photoUploadQueueProvider).isWaitingForWifi, isTrue);

      // Switching to Wi-Fi triggers automatic flush and cleans up local file.
      net.emit(NetworkTransport.wifi);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(api.uploaded.length, 1);
      expect(api.uploaded.first.routeId, 'r-10');
      expect(picker.deletedPaths, contains('/tmp/field_1.jpg'));
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );

  test(
    'PhotoUploadQueue links offline recording photos to newly created server route_id and handles backoff',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()..transport = NetworkTransport.wifi;
      final picker = _FakePhotoPickerAdapter();
      final api = _FakePhotosApi();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final queue = container.read(photoUploadQueueProvider.notifier);
      await queue.enqueuePhoto(
        file: const PickedPhotoFile(
          localPath: '/tmp/rec_ph.jpg',
          filename: 'rec_ph.jpg',
        ),
        localRecordingId: 'rec_abc',
        lon: 20.09,
        lat: 49.18,
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      // Not uploaded until bound to server route_id; local map pin is immediately available.
      expect(api.uploaded, isEmpty);
      expect(
        container.read(photoUploadQueueProvider).pinsForRecording('rec_abc'),
        hasLength(1),
      );

      // Transient network error schedules backoff, keeping row queued.
      api.uploadError = const NetworkApiError(message: 'timeout');
      final bound = await queue.bindRecordingPhotosToRoute(
        localRecordingId: 'rec_abc',
        routeId: 'srv-route-99',
      );
      expect(bound, 1);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(api.uploaded, isEmpty);
      final itemsAfterErr = container.read(photoUploadQueueProvider).items;
      expect(itemsAfterErr.single.routeId, 'srv-route-99');
      expect(itemsAfterErr.single.nextRetryAt, isNotNull);

      // Explicit retry clears backoff and uploads cleanly.
      api.uploadError = null;
      await queue.retryUpload(itemsAfterErr.single.id);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(api.uploaded.length, 1);
      expect(api.uploaded.first.routeId, 'srv-route-99');
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );

  test(
    'RoutePhotosController swaps pending photo to ready and marks failed via live WS events',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final fakeSocket = _FakeRealtimeSocket();
      final realtime = RealtimeClient(
        clientId: 'mob_test',
        connector: (_, _) async => fakeSocket,
      );
      realtime.start(
        apiBaseUrl: 'https://ridge.example.com/api',
        bearerToken: 'tok-1',
      );
      final api = _FakePhotosApi()
        ..fetchedPhotos = const [
          RoutePhoto(
            id: 'ph-1',
            routeId: 'r-1',
            originalFilename: 'a.jpg',
            status: PhotoProcessingStatus.pending,
            createdAt: '2026-08-15T10:00:00Z',
          ),
          RoutePhoto(
            id: 'ph-2',
            routeId: 'r-1',
            originalFilename: 'b.jpg',
            status: PhotoProcessingStatus.processing,
            createdAt: '2026-08-15T10:01:00Z',
          ),
        ];

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          realtimeClientProvider.overrideWithValue(realtime),
          photosApiProvider.overrideWithValue(api),
          connectivityAdapterProvider.overrideWithValue(
            _FakeConnectivityAdapter(),
          ),
          photoPickerAdapterProvider.overrideWithValue(
            _FakePhotoPickerAdapter(),
          ),
        ],
      );
      addTearDown(() async {
        container.dispose();
        realtime.dispose();
        await db.close();
      });

      final sub = container.listen(
        routePhotosControllerProvider('r-1'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(
        container
            .read(routePhotosControllerProvider('r-1'))
            .photos
            .first
            .isProcessing,
        isTrue,
      );

      // Emit photo_ready for ph-1 and photo_failed for ph-2.
      fakeSocket.controller.add(
        jsonEncode({
          'type': 'photo_ready',
          'route_id': 'r-1',
          'photo': {
            'id': 'ph-1',
            'route_id': 'r-1',
            'original_filename': 'a.jpg',
            'status': 'ready',
            'width': 1200,
            'height': 800,
            'size_bytes': 123456,
            'location_source': 'exif',
            'lon': 20.08,
            'lat': 49.19,
            'url': '/routes/r-1/photos/ph-1/file',
            'thumb_url': '/routes/r-1/photos/ph-1/thumb',
            'created_at': '2026-08-15T10:00:00Z',
          },
        }),
      );
      fakeSocket.controller.add(
        jsonEncode({
          'type': 'photo_failed',
          'route_id': 'r-1',
          'photo_id': 'ph-2',
          'error': 'Uszkodzony plik obrazu',
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final updated = container
          .read(routePhotosControllerProvider('r-1'))
          .photos;
      expect(updated[0].isReady, isTrue);
      expect(
        updated[0].thumbUrl,
        'https://ridge.example.com/api/routes/r-1/photos/ph-1/thumb',
      );
      expect(updated[1].isFailed, isTrue);
      expect(updated[1].processingError, 'Uszkodzony plik obrazu');
    },
  );

  test(
    'PhotoUploadQueue deduplicates concurrent flushPending calls without duplicate uploads',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()
        ..transport = NetworkTransport.offline
        ..transportDelay = const Duration(milliseconds: 15);
      final picker = _FakePhotoPickerAdapter();
      final api = _FakePhotosApi()
        ..uploadDelay = const Duration(milliseconds: 20);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final queue = container.read(photoUploadQueueProvider.notifier);
      await queue.enqueuePhoto(
        file: const PickedPhotoFile(
          localPath: '/tmp/concurrent_1.jpg',
          filename: 'concurrent_1.jpg',
        ),
        routeId: 'r-42',
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(api.uploaded, isEmpty);

      // Simulate returning online while two flushPending() triggers fire simultaneously.
      net.transport = NetworkTransport.wifi;
      await Future.wait([queue.flushPending(), queue.flushPending()]);

      expect(api.uploaded.map((e) => e.filename).toList(), [
        'concurrent_1.jpg',
      ]);
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );

  test(
    'RoutePhotosController.pickFromGallery uploads multi-photo selection exactly once each',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()
        ..transport = NetworkTransport.wifi
        ..transportDelay = const Duration(milliseconds: 15);
      final picker = _FakePhotoPickerAdapter()
        ..galleryFiles = const [
          PickedPhotoFile(localPath: '/tmp/gal_1.jpg', filename: 'gal_1.jpg'),
          PickedPhotoFile(localPath: '/tmp/gal_2.jpg', filename: 'gal_2.jpg'),
          PickedPhotoFile(localPath: '/tmp/gal_3.jpg', filename: 'gal_3.jpg'),
        ];
      final api = _FakePhotosApi()
        ..uploadDelay = const Duration(milliseconds: 15);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final sub = container.listen(
        routePhotosControllerProvider('r-batch'),
        (_, _) {},
      );
      addTearDown(sub.close);

      final added = await container
          .read(routePhotosControllerProvider('r-batch').notifier)
          .pickFromGallery();
      expect(added, 3);

      await Future<void>.delayed(const Duration(milliseconds: 180));

      expect(api.uploaded.map((e) => e.filename).toList(), [
        'gal_1.jpg',
        'gal_2.jpg',
        'gal_3.jpg',
      ]);
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );

  test(
    'PhotoUploadQueue drains photos enqueued while another upload is already in flight',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()..transport = NetworkTransport.wifi;
      final picker = _FakePhotoPickerAdapter();
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      final api = _FakePhotosApi()
        ..onBeforeUpload = (filename) async {
          if (filename == 'first.jpg' && !firstStarted.isCompleted) {
            firstStarted.complete();
            await releaseFirst.future;
          }
        };
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        if (!releaseFirst.isCompleted) releaseFirst.complete();
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final queue = container.read(photoUploadQueueProvider.notifier);
      await queue.enqueuePhoto(
        file: const PickedPhotoFile(
          localPath: '/tmp/first.jpg',
          filename: 'first.jpg',
        ),
        routeId: 'r-mid',
      );
      await firstStarted.future;

      // Enqueue a second photo while first.jpg is actively uploading.
      await queue.enqueuePhoto(
        file: const PickedPhotoFile(
          localPath: '/tmp/second.jpg',
          filename: 'second.jpg',
        ),
        routeId: 'r-mid',
      );
      releaseFirst.complete();

      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(api.uploaded.map((e) => e.filename).toList(), [
        'first.jpg',
        'second.jpg',
      ]);
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );

  test(
    'PhotoUploadQueue skips a queued photo cancelled while an earlier photo is uploading',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final net = _FakeConnectivityAdapter()..transport = NetworkTransport.wifi;
      final picker = _FakePhotoPickerAdapter();
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      final api = _FakePhotosApi()
        ..onBeforeUpload = (filename) async {
          if (filename == 'keep.jpg' && !firstStarted.isCompleted) {
            firstStarted.complete();
            await releaseFirst.future;
          }
        };
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authControllerProvider.overrideWith(_TestAuthController.new),
          routesListControllerProvider.overrideWith(
            _TestRoutesListController.new,
          ),
          connectivityAdapterProvider.overrideWithValue(net),
          photoPickerAdapterProvider.overrideWithValue(picker),
          photosApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(() async {
        if (!releaseFirst.isCompleted) releaseFirst.complete();
        container.dispose();
        await net.dispose();
        await db.close();
      });

      final queue = container.read(photoUploadQueueProvider.notifier);
      final batch = await queue.enqueuePhotos(
        files: const [
          PickedPhotoFile(localPath: '/tmp/keep.jpg', filename: 'keep.jpg'),
          PickedPhotoFile(localPath: '/tmp/cancel.jpg', filename: 'cancel.jpg'),
        ],
        routeId: 'r-cancel',
      );
      await firstStarted.future;

      await queue.cancelUpload(batch[1].id);
      releaseFirst.complete();

      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(api.uploaded.map((e) => e.filename).toList(), ['keep.jpg']);
      expect(picker.deletedPaths, contains('/tmp/cancel.jpg'));
      expect(container.read(photoUploadQueueProvider).pendingCount, 0);
    },
  );
}
