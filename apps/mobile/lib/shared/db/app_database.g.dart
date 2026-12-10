// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CachedRoutesTable extends CachedRoutes
    with TableInfo<$CachedRoutesTable, CachedRoute> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedRoutesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceKmMeta = const VerificationMeta(
    'distanceKm',
  );
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
    'distance_km',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ascentMMeta = const VerificationMeta(
    'ascentM',
  );
  @override
  late final GeneratedColumn<double> ascentM = GeneratedColumn<double>(
    'ascent_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tripDateMeta = const VerificationMeta(
    'tripDate',
  );
  @override
  late final GeneratedColumn<String> tripDate = GeneratedColumn<String>(
    'trip_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagsJsonMeta = const VerificationMeta(
    'tagsJson',
  );
  @override
  late final GeneratedColumn<String> tagsJson = GeneratedColumn<String>(
    'tags_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _plannedForPrintMeta = const VerificationMeta(
    'plannedForPrint',
  );
  @override
  late final GeneratedColumn<bool> plannedForPrint = GeneratedColumn<bool>(
    'planned_for_print',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("planned_for_print" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _excludeFromStatsMeta = const VerificationMeta(
    'excludeFromStats',
  );
  @override
  late final GeneratedColumn<bool> excludeFromStats = GeneratedColumn<bool>(
    'exclude_from_stats',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_from_stats" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _printCountMeta = const VerificationMeta(
    'printCount',
  );
  @override
  late final GeneratedColumn<int> printCount = GeneratedColumn<int>(
    'print_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _thumbnailPathMeta = const VerificationMeta(
    'thumbnailPath',
  );
  @override
  late final GeneratedColumn<String> thumbnailPath = GeneratedColumn<String>(
    'thumbnail_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accessRoleMeta = const VerificationMeta(
    'accessRole',
  );
  @override
  late final GeneratedColumn<String> accessRole = GeneratedColumn<String>(
    'access_role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('owner'),
  );
  static const VerificationMeta _ownerUsernameMeta = const VerificationMeta(
    'ownerUsername',
  );
  @override
  late final GeneratedColumn<String> ownerUsername = GeneratedColumn<String>(
    'owner_username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _ownerDisplayNameMeta = const VerificationMeta(
    'ownerDisplayName',
  );
  @override
  late final GeneratedColumn<String> ownerDisplayName = GeneratedColumn<String>(
    'owner_display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sharedWithCountMeta = const VerificationMeta(
    'sharedWithCount',
  );
  @override
  late final GeneratedColumn<int> sharedWithCount = GeneratedColumn<int>(
    'shared_with_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _photoCountMeta = const VerificationMeta(
    'photoCount',
  );
  @override
  late final GeneratedColumn<int> photoCount = GeneratedColumn<int>(
    'photo_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isOfflineReadyMeta = const VerificationMeta(
    'isOfflineReady',
  );
  @override
  late final GeneratedColumn<bool> isOfflineReady = GeneratedColumn<bool>(
    'is_offline_ready',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_offline_ready" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _geometryJsonMeta = const VerificationMeta(
    'geometryJson',
  );
  @override
  late final GeneratedColumn<String> geometryJson = GeneratedColumn<String>(
    'geometry_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _elevationProfileJsonMeta =
      const VerificationMeta('elevationProfileJson');
  @override
  late final GeneratedColumn<String> elevationProfileJson =
      GeneratedColumn<String>(
        'elevation_profile_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _syncedAtMeta = const VerificationMeta(
    'syncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
    'synced_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    distanceKm,
    ascentM,
    createdAt,
    tripDate,
    tagsJson,
    plannedForPrint,
    excludeFromStats,
    printCount,
    thumbnailPath,
    accessRole,
    ownerUsername,
    ownerDisplayName,
    sharedWithCount,
    photoCount,
    isOfflineReady,
    geometryJson,
    elevationProfileJson,
    syncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_routes';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedRoute> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('distance_km')) {
      context.handle(
        _distanceKmMeta,
        distanceKm.isAcceptableOrUnknown(data['distance_km']!, _distanceKmMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceKmMeta);
    }
    if (data.containsKey('ascent_m')) {
      context.handle(
        _ascentMMeta,
        ascentM.isAcceptableOrUnknown(data['ascent_m']!, _ascentMMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('trip_date')) {
      context.handle(
        _tripDateMeta,
        tripDate.isAcceptableOrUnknown(data['trip_date']!, _tripDateMeta),
      );
    }
    if (data.containsKey('tags_json')) {
      context.handle(
        _tagsJsonMeta,
        tagsJson.isAcceptableOrUnknown(data['tags_json']!, _tagsJsonMeta),
      );
    }
    if (data.containsKey('planned_for_print')) {
      context.handle(
        _plannedForPrintMeta,
        plannedForPrint.isAcceptableOrUnknown(
          data['planned_for_print']!,
          _plannedForPrintMeta,
        ),
      );
    }
    if (data.containsKey('exclude_from_stats')) {
      context.handle(
        _excludeFromStatsMeta,
        excludeFromStats.isAcceptableOrUnknown(
          data['exclude_from_stats']!,
          _excludeFromStatsMeta,
        ),
      );
    }
    if (data.containsKey('print_count')) {
      context.handle(
        _printCountMeta,
        printCount.isAcceptableOrUnknown(data['print_count']!, _printCountMeta),
      );
    }
    if (data.containsKey('thumbnail_path')) {
      context.handle(
        _thumbnailPathMeta,
        thumbnailPath.isAcceptableOrUnknown(
          data['thumbnail_path']!,
          _thumbnailPathMeta,
        ),
      );
    }
    if (data.containsKey('access_role')) {
      context.handle(
        _accessRoleMeta,
        accessRole.isAcceptableOrUnknown(data['access_role']!, _accessRoleMeta),
      );
    }
    if (data.containsKey('owner_username')) {
      context.handle(
        _ownerUsernameMeta,
        ownerUsername.isAcceptableOrUnknown(
          data['owner_username']!,
          _ownerUsernameMeta,
        ),
      );
    }
    if (data.containsKey('owner_display_name')) {
      context.handle(
        _ownerDisplayNameMeta,
        ownerDisplayName.isAcceptableOrUnknown(
          data['owner_display_name']!,
          _ownerDisplayNameMeta,
        ),
      );
    }
    if (data.containsKey('shared_with_count')) {
      context.handle(
        _sharedWithCountMeta,
        sharedWithCount.isAcceptableOrUnknown(
          data['shared_with_count']!,
          _sharedWithCountMeta,
        ),
      );
    }
    if (data.containsKey('photo_count')) {
      context.handle(
        _photoCountMeta,
        photoCount.isAcceptableOrUnknown(data['photo_count']!, _photoCountMeta),
      );
    }
    if (data.containsKey('is_offline_ready')) {
      context.handle(
        _isOfflineReadyMeta,
        isOfflineReady.isAcceptableOrUnknown(
          data['is_offline_ready']!,
          _isOfflineReadyMeta,
        ),
      );
    }
    if (data.containsKey('geometry_json')) {
      context.handle(
        _geometryJsonMeta,
        geometryJson.isAcceptableOrUnknown(
          data['geometry_json']!,
          _geometryJsonMeta,
        ),
      );
    }
    if (data.containsKey('elevation_profile_json')) {
      context.handle(
        _elevationProfileJsonMeta,
        elevationProfileJson.isAcceptableOrUnknown(
          data['elevation_profile_json']!,
          _elevationProfileJsonMeta,
        ),
      );
    }
    if (data.containsKey('synced_at')) {
      context.handle(
        _syncedAtMeta,
        syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CachedRoute map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedRoute(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      distanceKm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_km'],
      )!,
      ascentM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ascent_m'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      tripDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trip_date'],
      ),
      tagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags_json'],
      )!,
      plannedForPrint: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}planned_for_print'],
      )!,
      excludeFromStats: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_from_stats'],
      )!,
      printCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}print_count'],
      )!,
      thumbnailPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_path'],
      ),
      accessRole: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}access_role'],
      )!,
      ownerUsername: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_username'],
      )!,
      ownerDisplayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_display_name'],
      )!,
      sharedWithCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shared_with_count'],
      )!,
      photoCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}photo_count'],
      )!,
      isOfflineReady: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_offline_ready'],
      )!,
      geometryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}geometry_json'],
      ),
      elevationProfileJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}elevation_profile_json'],
      ),
      syncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}synced_at'],
      )!,
    );
  }

  @override
  $CachedRoutesTable createAlias(String alias) {
    return $CachedRoutesTable(attachedDatabase, alias);
  }
}

class CachedRoute extends DataClass implements Insertable<CachedRoute> {
  final String id;
  final String name;
  final double distanceKm;
  final double? ascentM;
  final String createdAt;
  final String? tripDate;
  final String tagsJson;
  final bool plannedForPrint;
  final bool excludeFromStats;
  final int printCount;
  final String? thumbnailPath;
  final String accessRole;
  final String ownerUsername;
  final String ownerDisplayName;
  final int sharedWithCount;
  final int photoCount;
  final bool isOfflineReady;
  final String? geometryJson;
  final String? elevationProfileJson;
  final DateTime syncedAt;
  const CachedRoute({
    required this.id,
    required this.name,
    required this.distanceKm,
    this.ascentM,
    required this.createdAt,
    this.tripDate,
    required this.tagsJson,
    required this.plannedForPrint,
    required this.excludeFromStats,
    required this.printCount,
    this.thumbnailPath,
    required this.accessRole,
    required this.ownerUsername,
    required this.ownerDisplayName,
    required this.sharedWithCount,
    required this.photoCount,
    required this.isOfflineReady,
    this.geometryJson,
    this.elevationProfileJson,
    required this.syncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['distance_km'] = Variable<double>(distanceKm);
    if (!nullToAbsent || ascentM != null) {
      map['ascent_m'] = Variable<double>(ascentM);
    }
    map['created_at'] = Variable<String>(createdAt);
    if (!nullToAbsent || tripDate != null) {
      map['trip_date'] = Variable<String>(tripDate);
    }
    map['tags_json'] = Variable<String>(tagsJson);
    map['planned_for_print'] = Variable<bool>(plannedForPrint);
    map['exclude_from_stats'] = Variable<bool>(excludeFromStats);
    map['print_count'] = Variable<int>(printCount);
    if (!nullToAbsent || thumbnailPath != null) {
      map['thumbnail_path'] = Variable<String>(thumbnailPath);
    }
    map['access_role'] = Variable<String>(accessRole);
    map['owner_username'] = Variable<String>(ownerUsername);
    map['owner_display_name'] = Variable<String>(ownerDisplayName);
    map['shared_with_count'] = Variable<int>(sharedWithCount);
    map['photo_count'] = Variable<int>(photoCount);
    map['is_offline_ready'] = Variable<bool>(isOfflineReady);
    if (!nullToAbsent || geometryJson != null) {
      map['geometry_json'] = Variable<String>(geometryJson);
    }
    if (!nullToAbsent || elevationProfileJson != null) {
      map['elevation_profile_json'] = Variable<String>(elevationProfileJson);
    }
    map['synced_at'] = Variable<DateTime>(syncedAt);
    return map;
  }

  CachedRoutesCompanion toCompanion(bool nullToAbsent) {
    return CachedRoutesCompanion(
      id: Value(id),
      name: Value(name),
      distanceKm: Value(distanceKm),
      ascentM: ascentM == null && nullToAbsent
          ? const Value.absent()
          : Value(ascentM),
      createdAt: Value(createdAt),
      tripDate: tripDate == null && nullToAbsent
          ? const Value.absent()
          : Value(tripDate),
      tagsJson: Value(tagsJson),
      plannedForPrint: Value(plannedForPrint),
      excludeFromStats: Value(excludeFromStats),
      printCount: Value(printCount),
      thumbnailPath: thumbnailPath == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailPath),
      accessRole: Value(accessRole),
      ownerUsername: Value(ownerUsername),
      ownerDisplayName: Value(ownerDisplayName),
      sharedWithCount: Value(sharedWithCount),
      photoCount: Value(photoCount),
      isOfflineReady: Value(isOfflineReady),
      geometryJson: geometryJson == null && nullToAbsent
          ? const Value.absent()
          : Value(geometryJson),
      elevationProfileJson: elevationProfileJson == null && nullToAbsent
          ? const Value.absent()
          : Value(elevationProfileJson),
      syncedAt: Value(syncedAt),
    );
  }

  factory CachedRoute.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedRoute(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      distanceKm: serializer.fromJson<double>(json['distanceKm']),
      ascentM: serializer.fromJson<double?>(json['ascentM']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      tripDate: serializer.fromJson<String?>(json['tripDate']),
      tagsJson: serializer.fromJson<String>(json['tagsJson']),
      plannedForPrint: serializer.fromJson<bool>(json['plannedForPrint']),
      excludeFromStats: serializer.fromJson<bool>(json['excludeFromStats']),
      printCount: serializer.fromJson<int>(json['printCount']),
      thumbnailPath: serializer.fromJson<String?>(json['thumbnailPath']),
      accessRole: serializer.fromJson<String>(json['accessRole']),
      ownerUsername: serializer.fromJson<String>(json['ownerUsername']),
      ownerDisplayName: serializer.fromJson<String>(json['ownerDisplayName']),
      sharedWithCount: serializer.fromJson<int>(json['sharedWithCount']),
      photoCount: serializer.fromJson<int>(json['photoCount']),
      isOfflineReady: serializer.fromJson<bool>(json['isOfflineReady']),
      geometryJson: serializer.fromJson<String?>(json['geometryJson']),
      elevationProfileJson: serializer.fromJson<String?>(
        json['elevationProfileJson'],
      ),
      syncedAt: serializer.fromJson<DateTime>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'distanceKm': serializer.toJson<double>(distanceKm),
      'ascentM': serializer.toJson<double?>(ascentM),
      'createdAt': serializer.toJson<String>(createdAt),
      'tripDate': serializer.toJson<String?>(tripDate),
      'tagsJson': serializer.toJson<String>(tagsJson),
      'plannedForPrint': serializer.toJson<bool>(plannedForPrint),
      'excludeFromStats': serializer.toJson<bool>(excludeFromStats),
      'printCount': serializer.toJson<int>(printCount),
      'thumbnailPath': serializer.toJson<String?>(thumbnailPath),
      'accessRole': serializer.toJson<String>(accessRole),
      'ownerUsername': serializer.toJson<String>(ownerUsername),
      'ownerDisplayName': serializer.toJson<String>(ownerDisplayName),
      'sharedWithCount': serializer.toJson<int>(sharedWithCount),
      'photoCount': serializer.toJson<int>(photoCount),
      'isOfflineReady': serializer.toJson<bool>(isOfflineReady),
      'geometryJson': serializer.toJson<String?>(geometryJson),
      'elevationProfileJson': serializer.toJson<String?>(elevationProfileJson),
      'syncedAt': serializer.toJson<DateTime>(syncedAt),
    };
  }

  CachedRoute copyWith({
    String? id,
    String? name,
    double? distanceKm,
    Value<double?> ascentM = const Value.absent(),
    String? createdAt,
    Value<String?> tripDate = const Value.absent(),
    String? tagsJson,
    bool? plannedForPrint,
    bool? excludeFromStats,
    int? printCount,
    Value<String?> thumbnailPath = const Value.absent(),
    String? accessRole,
    String? ownerUsername,
    String? ownerDisplayName,
    int? sharedWithCount,
    int? photoCount,
    bool? isOfflineReady,
    Value<String?> geometryJson = const Value.absent(),
    Value<String?> elevationProfileJson = const Value.absent(),
    DateTime? syncedAt,
  }) => CachedRoute(
    id: id ?? this.id,
    name: name ?? this.name,
    distanceKm: distanceKm ?? this.distanceKm,
    ascentM: ascentM.present ? ascentM.value : this.ascentM,
    createdAt: createdAt ?? this.createdAt,
    tripDate: tripDate.present ? tripDate.value : this.tripDate,
    tagsJson: tagsJson ?? this.tagsJson,
    plannedForPrint: plannedForPrint ?? this.plannedForPrint,
    excludeFromStats: excludeFromStats ?? this.excludeFromStats,
    printCount: printCount ?? this.printCount,
    thumbnailPath: thumbnailPath.present
        ? thumbnailPath.value
        : this.thumbnailPath,
    accessRole: accessRole ?? this.accessRole,
    ownerUsername: ownerUsername ?? this.ownerUsername,
    ownerDisplayName: ownerDisplayName ?? this.ownerDisplayName,
    sharedWithCount: sharedWithCount ?? this.sharedWithCount,
    photoCount: photoCount ?? this.photoCount,
    isOfflineReady: isOfflineReady ?? this.isOfflineReady,
    geometryJson: geometryJson.present ? geometryJson.value : this.geometryJson,
    elevationProfileJson: elevationProfileJson.present
        ? elevationProfileJson.value
        : this.elevationProfileJson,
    syncedAt: syncedAt ?? this.syncedAt,
  );
  CachedRoute copyWithCompanion(CachedRoutesCompanion data) {
    return CachedRoute(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      distanceKm: data.distanceKm.present
          ? data.distanceKm.value
          : this.distanceKm,
      ascentM: data.ascentM.present ? data.ascentM.value : this.ascentM,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      tripDate: data.tripDate.present ? data.tripDate.value : this.tripDate,
      tagsJson: data.tagsJson.present ? data.tagsJson.value : this.tagsJson,
      plannedForPrint: data.plannedForPrint.present
          ? data.plannedForPrint.value
          : this.plannedForPrint,
      excludeFromStats: data.excludeFromStats.present
          ? data.excludeFromStats.value
          : this.excludeFromStats,
      printCount: data.printCount.present
          ? data.printCount.value
          : this.printCount,
      thumbnailPath: data.thumbnailPath.present
          ? data.thumbnailPath.value
          : this.thumbnailPath,
      accessRole: data.accessRole.present
          ? data.accessRole.value
          : this.accessRole,
      ownerUsername: data.ownerUsername.present
          ? data.ownerUsername.value
          : this.ownerUsername,
      ownerDisplayName: data.ownerDisplayName.present
          ? data.ownerDisplayName.value
          : this.ownerDisplayName,
      sharedWithCount: data.sharedWithCount.present
          ? data.sharedWithCount.value
          : this.sharedWithCount,
      photoCount: data.photoCount.present
          ? data.photoCount.value
          : this.photoCount,
      isOfflineReady: data.isOfflineReady.present
          ? data.isOfflineReady.value
          : this.isOfflineReady,
      geometryJson: data.geometryJson.present
          ? data.geometryJson.value
          : this.geometryJson,
      elevationProfileJson: data.elevationProfileJson.present
          ? data.elevationProfileJson.value
          : this.elevationProfileJson,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedRoute(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('ascentM: $ascentM, ')
          ..write('createdAt: $createdAt, ')
          ..write('tripDate: $tripDate, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('plannedForPrint: $plannedForPrint, ')
          ..write('excludeFromStats: $excludeFromStats, ')
          ..write('printCount: $printCount, ')
          ..write('thumbnailPath: $thumbnailPath, ')
          ..write('accessRole: $accessRole, ')
          ..write('ownerUsername: $ownerUsername, ')
          ..write('ownerDisplayName: $ownerDisplayName, ')
          ..write('sharedWithCount: $sharedWithCount, ')
          ..write('photoCount: $photoCount, ')
          ..write('isOfflineReady: $isOfflineReady, ')
          ..write('geometryJson: $geometryJson, ')
          ..write('elevationProfileJson: $elevationProfileJson, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    distanceKm,
    ascentM,
    createdAt,
    tripDate,
    tagsJson,
    plannedForPrint,
    excludeFromStats,
    printCount,
    thumbnailPath,
    accessRole,
    ownerUsername,
    ownerDisplayName,
    sharedWithCount,
    photoCount,
    isOfflineReady,
    geometryJson,
    elevationProfileJson,
    syncedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedRoute &&
          other.id == this.id &&
          other.name == this.name &&
          other.distanceKm == this.distanceKm &&
          other.ascentM == this.ascentM &&
          other.createdAt == this.createdAt &&
          other.tripDate == this.tripDate &&
          other.tagsJson == this.tagsJson &&
          other.plannedForPrint == this.plannedForPrint &&
          other.excludeFromStats == this.excludeFromStats &&
          other.printCount == this.printCount &&
          other.thumbnailPath == this.thumbnailPath &&
          other.accessRole == this.accessRole &&
          other.ownerUsername == this.ownerUsername &&
          other.ownerDisplayName == this.ownerDisplayName &&
          other.sharedWithCount == this.sharedWithCount &&
          other.photoCount == this.photoCount &&
          other.isOfflineReady == this.isOfflineReady &&
          other.geometryJson == this.geometryJson &&
          other.elevationProfileJson == this.elevationProfileJson &&
          other.syncedAt == this.syncedAt);
}

class CachedRoutesCompanion extends UpdateCompanion<CachedRoute> {
  final Value<String> id;
  final Value<String> name;
  final Value<double> distanceKm;
  final Value<double?> ascentM;
  final Value<String> createdAt;
  final Value<String?> tripDate;
  final Value<String> tagsJson;
  final Value<bool> plannedForPrint;
  final Value<bool> excludeFromStats;
  final Value<int> printCount;
  final Value<String?> thumbnailPath;
  final Value<String> accessRole;
  final Value<String> ownerUsername;
  final Value<String> ownerDisplayName;
  final Value<int> sharedWithCount;
  final Value<int> photoCount;
  final Value<bool> isOfflineReady;
  final Value<String?> geometryJson;
  final Value<String?> elevationProfileJson;
  final Value<DateTime> syncedAt;
  final Value<int> rowid;
  const CachedRoutesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.ascentM = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.tripDate = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.plannedForPrint = const Value.absent(),
    this.excludeFromStats = const Value.absent(),
    this.printCount = const Value.absent(),
    this.thumbnailPath = const Value.absent(),
    this.accessRole = const Value.absent(),
    this.ownerUsername = const Value.absent(),
    this.ownerDisplayName = const Value.absent(),
    this.sharedWithCount = const Value.absent(),
    this.photoCount = const Value.absent(),
    this.isOfflineReady = const Value.absent(),
    this.geometryJson = const Value.absent(),
    this.elevationProfileJson = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedRoutesCompanion.insert({
    required String id,
    required String name,
    required double distanceKm,
    this.ascentM = const Value.absent(),
    required String createdAt,
    this.tripDate = const Value.absent(),
    this.tagsJson = const Value.absent(),
    this.plannedForPrint = const Value.absent(),
    this.excludeFromStats = const Value.absent(),
    this.printCount = const Value.absent(),
    this.thumbnailPath = const Value.absent(),
    this.accessRole = const Value.absent(),
    this.ownerUsername = const Value.absent(),
    this.ownerDisplayName = const Value.absent(),
    this.sharedWithCount = const Value.absent(),
    this.photoCount = const Value.absent(),
    this.isOfflineReady = const Value.absent(),
    this.geometryJson = const Value.absent(),
    this.elevationProfileJson = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       distanceKm = Value(distanceKm),
       createdAt = Value(createdAt);
  static Insertable<CachedRoute> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<double>? distanceKm,
    Expression<double>? ascentM,
    Expression<String>? createdAt,
    Expression<String>? tripDate,
    Expression<String>? tagsJson,
    Expression<bool>? plannedForPrint,
    Expression<bool>? excludeFromStats,
    Expression<int>? printCount,
    Expression<String>? thumbnailPath,
    Expression<String>? accessRole,
    Expression<String>? ownerUsername,
    Expression<String>? ownerDisplayName,
    Expression<int>? sharedWithCount,
    Expression<int>? photoCount,
    Expression<bool>? isOfflineReady,
    Expression<String>? geometryJson,
    Expression<String>? elevationProfileJson,
    Expression<DateTime>? syncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (ascentM != null) 'ascent_m': ascentM,
      if (createdAt != null) 'created_at': createdAt,
      if (tripDate != null) 'trip_date': tripDate,
      if (tagsJson != null) 'tags_json': tagsJson,
      if (plannedForPrint != null) 'planned_for_print': plannedForPrint,
      if (excludeFromStats != null) 'exclude_from_stats': excludeFromStats,
      if (printCount != null) 'print_count': printCount,
      if (thumbnailPath != null) 'thumbnail_path': thumbnailPath,
      if (accessRole != null) 'access_role': accessRole,
      if (ownerUsername != null) 'owner_username': ownerUsername,
      if (ownerDisplayName != null) 'owner_display_name': ownerDisplayName,
      if (sharedWithCount != null) 'shared_with_count': sharedWithCount,
      if (photoCount != null) 'photo_count': photoCount,
      if (isOfflineReady != null) 'is_offline_ready': isOfflineReady,
      if (geometryJson != null) 'geometry_json': geometryJson,
      if (elevationProfileJson != null)
        'elevation_profile_json': elevationProfileJson,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedRoutesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<double>? distanceKm,
    Value<double?>? ascentM,
    Value<String>? createdAt,
    Value<String?>? tripDate,
    Value<String>? tagsJson,
    Value<bool>? plannedForPrint,
    Value<bool>? excludeFromStats,
    Value<int>? printCount,
    Value<String?>? thumbnailPath,
    Value<String>? accessRole,
    Value<String>? ownerUsername,
    Value<String>? ownerDisplayName,
    Value<int>? sharedWithCount,
    Value<int>? photoCount,
    Value<bool>? isOfflineReady,
    Value<String?>? geometryJson,
    Value<String?>? elevationProfileJson,
    Value<DateTime>? syncedAt,
    Value<int>? rowid,
  }) {
    return CachedRoutesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      distanceKm: distanceKm ?? this.distanceKm,
      ascentM: ascentM ?? this.ascentM,
      createdAt: createdAt ?? this.createdAt,
      tripDate: tripDate ?? this.tripDate,
      tagsJson: tagsJson ?? this.tagsJson,
      plannedForPrint: plannedForPrint ?? this.plannedForPrint,
      excludeFromStats: excludeFromStats ?? this.excludeFromStats,
      printCount: printCount ?? this.printCount,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      accessRole: accessRole ?? this.accessRole,
      ownerUsername: ownerUsername ?? this.ownerUsername,
      ownerDisplayName: ownerDisplayName ?? this.ownerDisplayName,
      sharedWithCount: sharedWithCount ?? this.sharedWithCount,
      photoCount: photoCount ?? this.photoCount,
      isOfflineReady: isOfflineReady ?? this.isOfflineReady,
      geometryJson: geometryJson ?? this.geometryJson,
      elevationProfileJson: elevationProfileJson ?? this.elevationProfileJson,
      syncedAt: syncedAt ?? this.syncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (ascentM.present) {
      map['ascent_m'] = Variable<double>(ascentM.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (tripDate.present) {
      map['trip_date'] = Variable<String>(tripDate.value);
    }
    if (tagsJson.present) {
      map['tags_json'] = Variable<String>(tagsJson.value);
    }
    if (plannedForPrint.present) {
      map['planned_for_print'] = Variable<bool>(plannedForPrint.value);
    }
    if (excludeFromStats.present) {
      map['exclude_from_stats'] = Variable<bool>(excludeFromStats.value);
    }
    if (printCount.present) {
      map['print_count'] = Variable<int>(printCount.value);
    }
    if (thumbnailPath.present) {
      map['thumbnail_path'] = Variable<String>(thumbnailPath.value);
    }
    if (accessRole.present) {
      map['access_role'] = Variable<String>(accessRole.value);
    }
    if (ownerUsername.present) {
      map['owner_username'] = Variable<String>(ownerUsername.value);
    }
    if (ownerDisplayName.present) {
      map['owner_display_name'] = Variable<String>(ownerDisplayName.value);
    }
    if (sharedWithCount.present) {
      map['shared_with_count'] = Variable<int>(sharedWithCount.value);
    }
    if (photoCount.present) {
      map['photo_count'] = Variable<int>(photoCount.value);
    }
    if (isOfflineReady.present) {
      map['is_offline_ready'] = Variable<bool>(isOfflineReady.value);
    }
    if (geometryJson.present) {
      map['geometry_json'] = Variable<String>(geometryJson.value);
    }
    if (elevationProfileJson.present) {
      map['elevation_profile_json'] = Variable<String>(
        elevationProfileJson.value,
      );
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedRoutesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('ascentM: $ascentM, ')
          ..write('createdAt: $createdAt, ')
          ..write('tripDate: $tripDate, ')
          ..write('tagsJson: $tagsJson, ')
          ..write('plannedForPrint: $plannedForPrint, ')
          ..write('excludeFromStats: $excludeFromStats, ')
          ..write('printCount: $printCount, ')
          ..write('thumbnailPath: $thumbnailPath, ')
          ..write('accessRole: $accessRole, ')
          ..write('ownerUsername: $ownerUsername, ')
          ..write('ownerDisplayName: $ownerDisplayName, ')
          ..write('sharedWithCount: $sharedWithCount, ')
          ..write('photoCount: $photoCount, ')
          ..write('isOfflineReady: $isOfflineReady, ')
          ..write('geometryJson: $geometryJson, ')
          ..write('elevationProfileJson: $elevationProfileJson, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutePlacesTable extends RoutePlaces
    with TableInfo<$RoutePlacesTable, RoutePlace> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutePlacesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _routeIdMeta = const VerificationMeta(
    'routeId',
  );
  @override
  late final GeneratedColumn<String> routeId = GeneratedColumn<String>(
    'route_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placeIdMeta = const VerificationMeta(
    'placeId',
  );
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
    'place_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _elevationMMeta = const VerificationMeta(
    'elevationM',
  );
  @override
  late final GeneratedColumn<int> elevationM = GeneratedColumn<int>(
    'elevation_m',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeDistanceMMeta = const VerificationMeta(
    'routeDistanceM',
  );
  @override
  late final GeneratedColumn<double> routeDistanceM = GeneratedColumn<double>(
    'route_distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityRankMeta = const VerificationMeta(
    'priorityRank',
  );
  @override
  late final GeneratedColumn<int> priorityRank = GeneratedColumn<int>(
    'priority_rank',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    routeId,
    placeId,
    name,
    kind,
    elevationM,
    lon,
    lat,
    routeDistanceM,
    priorityRank,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'route_places';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutePlace> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('route_id')) {
      context.handle(
        _routeIdMeta,
        routeId.isAcceptableOrUnknown(data['route_id']!, _routeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routeIdMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(
        _placeIdMeta,
        placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('elevation_m')) {
      context.handle(
        _elevationMMeta,
        elevationM.isAcceptableOrUnknown(data['elevation_m']!, _elevationMMeta),
      );
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    } else if (isInserting) {
      context.missing(_lonMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('route_distance_m')) {
      context.handle(
        _routeDistanceMMeta,
        routeDistanceM.isAcceptableOrUnknown(
          data['route_distance_m']!,
          _routeDistanceMMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_routeDistanceMMeta);
    }
    if (data.containsKey('priority_rank')) {
      context.handle(
        _priorityRankMeta,
        priorityRank.isAcceptableOrUnknown(
          data['priority_rank']!,
          _priorityRankMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {routeId, placeId};
  @override
  RoutePlace map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutePlace(
      routeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_id'],
      )!,
      placeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      elevationM: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}elevation_m'],
      ),
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      routeDistanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}route_distance_m'],
      )!,
      priorityRank: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority_rank'],
      )!,
    );
  }

  @override
  $RoutePlacesTable createAlias(String alias) {
    return $RoutePlacesTable(attachedDatabase, alias);
  }
}

class RoutePlace extends DataClass implements Insertable<RoutePlace> {
  final String routeId;
  final String placeId;
  final String name;
  final String kind;
  final int? elevationM;
  final double lon;
  final double lat;
  final double routeDistanceM;
  final int priorityRank;
  const RoutePlace({
    required this.routeId,
    required this.placeId,
    required this.name,
    required this.kind,
    this.elevationM,
    required this.lon,
    required this.lat,
    required this.routeDistanceM,
    required this.priorityRank,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['route_id'] = Variable<String>(routeId);
    map['place_id'] = Variable<String>(placeId);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || elevationM != null) {
      map['elevation_m'] = Variable<int>(elevationM);
    }
    map['lon'] = Variable<double>(lon);
    map['lat'] = Variable<double>(lat);
    map['route_distance_m'] = Variable<double>(routeDistanceM);
    map['priority_rank'] = Variable<int>(priorityRank);
    return map;
  }

  RoutePlacesCompanion toCompanion(bool nullToAbsent) {
    return RoutePlacesCompanion(
      routeId: Value(routeId),
      placeId: Value(placeId),
      name: Value(name),
      kind: Value(kind),
      elevationM: elevationM == null && nullToAbsent
          ? const Value.absent()
          : Value(elevationM),
      lon: Value(lon),
      lat: Value(lat),
      routeDistanceM: Value(routeDistanceM),
      priorityRank: Value(priorityRank),
    );
  }

  factory RoutePlace.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutePlace(
      routeId: serializer.fromJson<String>(json['routeId']),
      placeId: serializer.fromJson<String>(json['placeId']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      elevationM: serializer.fromJson<int?>(json['elevationM']),
      lon: serializer.fromJson<double>(json['lon']),
      lat: serializer.fromJson<double>(json['lat']),
      routeDistanceM: serializer.fromJson<double>(json['routeDistanceM']),
      priorityRank: serializer.fromJson<int>(json['priorityRank']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'routeId': serializer.toJson<String>(routeId),
      'placeId': serializer.toJson<String>(placeId),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'elevationM': serializer.toJson<int?>(elevationM),
      'lon': serializer.toJson<double>(lon),
      'lat': serializer.toJson<double>(lat),
      'routeDistanceM': serializer.toJson<double>(routeDistanceM),
      'priorityRank': serializer.toJson<int>(priorityRank),
    };
  }

  RoutePlace copyWith({
    String? routeId,
    String? placeId,
    String? name,
    String? kind,
    Value<int?> elevationM = const Value.absent(),
    double? lon,
    double? lat,
    double? routeDistanceM,
    int? priorityRank,
  }) => RoutePlace(
    routeId: routeId ?? this.routeId,
    placeId: placeId ?? this.placeId,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    elevationM: elevationM.present ? elevationM.value : this.elevationM,
    lon: lon ?? this.lon,
    lat: lat ?? this.lat,
    routeDistanceM: routeDistanceM ?? this.routeDistanceM,
    priorityRank: priorityRank ?? this.priorityRank,
  );
  RoutePlace copyWithCompanion(RoutePlacesCompanion data) {
    return RoutePlace(
      routeId: data.routeId.present ? data.routeId.value : this.routeId,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      elevationM: data.elevationM.present
          ? data.elevationM.value
          : this.elevationM,
      lon: data.lon.present ? data.lon.value : this.lon,
      lat: data.lat.present ? data.lat.value : this.lat,
      routeDistanceM: data.routeDistanceM.present
          ? data.routeDistanceM.value
          : this.routeDistanceM,
      priorityRank: data.priorityRank.present
          ? data.priorityRank.value
          : this.priorityRank,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutePlace(')
          ..write('routeId: $routeId, ')
          ..write('placeId: $placeId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('elevationM: $elevationM, ')
          ..write('lon: $lon, ')
          ..write('lat: $lat, ')
          ..write('routeDistanceM: $routeDistanceM, ')
          ..write('priorityRank: $priorityRank')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    routeId,
    placeId,
    name,
    kind,
    elevationM,
    lon,
    lat,
    routeDistanceM,
    priorityRank,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutePlace &&
          other.routeId == this.routeId &&
          other.placeId == this.placeId &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.elevationM == this.elevationM &&
          other.lon == this.lon &&
          other.lat == this.lat &&
          other.routeDistanceM == this.routeDistanceM &&
          other.priorityRank == this.priorityRank);
}

class RoutePlacesCompanion extends UpdateCompanion<RoutePlace> {
  final Value<String> routeId;
  final Value<String> placeId;
  final Value<String> name;
  final Value<String> kind;
  final Value<int?> elevationM;
  final Value<double> lon;
  final Value<double> lat;
  final Value<double> routeDistanceM;
  final Value<int> priorityRank;
  final Value<int> rowid;
  const RoutePlacesCompanion({
    this.routeId = const Value.absent(),
    this.placeId = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.elevationM = const Value.absent(),
    this.lon = const Value.absent(),
    this.lat = const Value.absent(),
    this.routeDistanceM = const Value.absent(),
    this.priorityRank = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutePlacesCompanion.insert({
    required String routeId,
    required String placeId,
    required String name,
    required String kind,
    this.elevationM = const Value.absent(),
    required double lon,
    required double lat,
    required double routeDistanceM,
    this.priorityRank = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : routeId = Value(routeId),
       placeId = Value(placeId),
       name = Value(name),
       kind = Value(kind),
       lon = Value(lon),
       lat = Value(lat),
       routeDistanceM = Value(routeDistanceM);
  static Insertable<RoutePlace> custom({
    Expression<String>? routeId,
    Expression<String>? placeId,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<int>? elevationM,
    Expression<double>? lon,
    Expression<double>? lat,
    Expression<double>? routeDistanceM,
    Expression<int>? priorityRank,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (routeId != null) 'route_id': routeId,
      if (placeId != null) 'place_id': placeId,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (elevationM != null) 'elevation_m': elevationM,
      if (lon != null) 'lon': lon,
      if (lat != null) 'lat': lat,
      if (routeDistanceM != null) 'route_distance_m': routeDistanceM,
      if (priorityRank != null) 'priority_rank': priorityRank,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutePlacesCompanion copyWith({
    Value<String>? routeId,
    Value<String>? placeId,
    Value<String>? name,
    Value<String>? kind,
    Value<int?>? elevationM,
    Value<double>? lon,
    Value<double>? lat,
    Value<double>? routeDistanceM,
    Value<int>? priorityRank,
    Value<int>? rowid,
  }) {
    return RoutePlacesCompanion(
      routeId: routeId ?? this.routeId,
      placeId: placeId ?? this.placeId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      elevationM: elevationM ?? this.elevationM,
      lon: lon ?? this.lon,
      lat: lat ?? this.lat,
      routeDistanceM: routeDistanceM ?? this.routeDistanceM,
      priorityRank: priorityRank ?? this.priorityRank,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (routeId.present) {
      map['route_id'] = Variable<String>(routeId.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (elevationM.present) {
      map['elevation_m'] = Variable<int>(elevationM.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (routeDistanceM.present) {
      map['route_distance_m'] = Variable<double>(routeDistanceM.value);
    }
    if (priorityRank.present) {
      map['priority_rank'] = Variable<int>(priorityRank.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutePlacesCompanion(')
          ..write('routeId: $routeId, ')
          ..write('placeId: $placeId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('elevationM: $elevationM, ')
          ..write('lon: $lon, ')
          ..write('lat: $lat, ')
          ..write('routeDistanceM: $routeDistanceM, ')
          ..write('priorityRank: $priorityRank, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OfflinePacksTable extends OfflinePacks
    with TableInfo<$OfflinePacksTable, OfflinePack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OfflinePacksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeIdMeta = const VerificationMeta(
    'routeId',
  );
  @override
  late final GeneratedColumn<String> routeId = GeneratedColumn<String>(
    'route_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _basemapIdMeta = const VerificationMeta(
    'basemapId',
  );
  @override
  late final GeneratedColumn<String> basemapId = GeneratedColumn<String>(
    'basemap_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _basemapNameMeta = const VerificationMeta(
    'basemapName',
  );
  @override
  late final GeneratedColumn<String> basemapName = GeneratedColumn<String>(
    'basemap_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _minZoomMeta = const VerificationMeta(
    'minZoom',
  );
  @override
  late final GeneratedColumn<int> minZoom = GeneratedColumn<int>(
    'min_zoom',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(10),
  );
  static const VerificationMeta _maxZoomMeta = const VerificationMeta(
    'maxZoom',
  );
  @override
  late final GeneratedColumn<int> maxZoom = GeneratedColumn<int>(
    'max_zoom',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(15),
  );
  static const VerificationMeta _tileCountMeta = const VerificationMeta(
    'tileCount',
  );
  @override
  late final GeneratedColumn<int> tileCount = GeneratedColumn<int>(
    'tile_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _regionIdsJsonMeta = const VerificationMeta(
    'regionIdsJson',
  );
  @override
  late final GeneratedColumn<String> regionIdsJson = GeneratedColumn<String>(
    'region_ids_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _boundsJsonMeta = const VerificationMeta(
    'boundsJson',
  );
  @override
  late final GeneratedColumn<String> boundsJson = GeneratedColumn<String>(
    'bounds_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
    'downloaded_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routeId,
    name,
    basemapId,
    basemapName,
    status,
    sizeBytes,
    minZoom,
    maxZoom,
    tileCount,
    regionIdsJson,
    boundsJson,
    downloadedAt,
    errorMessage,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'offline_packs';
  @override
  VerificationContext validateIntegrity(
    Insertable<OfflinePack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('route_id')) {
      context.handle(
        _routeIdMeta,
        routeId.isAcceptableOrUnknown(data['route_id']!, _routeIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('basemap_id')) {
      context.handle(
        _basemapIdMeta,
        basemapId.isAcceptableOrUnknown(data['basemap_id']!, _basemapIdMeta),
      );
    } else if (isInserting) {
      context.missing(_basemapIdMeta);
    }
    if (data.containsKey('basemap_name')) {
      context.handle(
        _basemapNameMeta,
        basemapName.isAcceptableOrUnknown(
          data['basemap_name']!,
          _basemapNameMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('min_zoom')) {
      context.handle(
        _minZoomMeta,
        minZoom.isAcceptableOrUnknown(data['min_zoom']!, _minZoomMeta),
      );
    }
    if (data.containsKey('max_zoom')) {
      context.handle(
        _maxZoomMeta,
        maxZoom.isAcceptableOrUnknown(data['max_zoom']!, _maxZoomMeta),
      );
    }
    if (data.containsKey('tile_count')) {
      context.handle(
        _tileCountMeta,
        tileCount.isAcceptableOrUnknown(data['tile_count']!, _tileCountMeta),
      );
    }
    if (data.containsKey('region_ids_json')) {
      context.handle(
        _regionIdsJsonMeta,
        regionIdsJson.isAcceptableOrUnknown(
          data['region_ids_json']!,
          _regionIdsJsonMeta,
        ),
      );
    }
    if (data.containsKey('bounds_json')) {
      context.handle(
        _boundsJsonMeta,
        boundsJson.isAcceptableOrUnknown(data['bounds_json']!, _boundsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_boundsJsonMeta);
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OfflinePack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OfflinePack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      basemapId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}basemap_id'],
      )!,
      basemapName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}basemap_name'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      minZoom: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}min_zoom'],
      )!,
      maxZoom: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_zoom'],
      )!,
      tileCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tile_count'],
      )!,
      regionIdsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region_ids_json'],
      )!,
      boundsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bounds_json'],
      )!,
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}downloaded_at'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $OfflinePacksTable createAlias(String alias) {
    return $OfflinePacksTable(attachedDatabase, alias);
  }
}

class OfflinePack extends DataClass implements Insertable<OfflinePack> {
  final String id;
  final String? routeId;
  final String name;
  final String basemapId;
  final String basemapName;
  final String status;
  final int sizeBytes;
  final int minZoom;
  final int maxZoom;
  final int tileCount;
  final String regionIdsJson;
  final String boundsJson;
  final DateTime? downloadedAt;
  final String? errorMessage;
  final DateTime updatedAt;
  const OfflinePack({
    required this.id,
    this.routeId,
    required this.name,
    required this.basemapId,
    required this.basemapName,
    required this.status,
    required this.sizeBytes,
    required this.minZoom,
    required this.maxZoom,
    required this.tileCount,
    required this.regionIdsJson,
    required this.boundsJson,
    this.downloadedAt,
    this.errorMessage,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || routeId != null) {
      map['route_id'] = Variable<String>(routeId);
    }
    map['name'] = Variable<String>(name);
    map['basemap_id'] = Variable<String>(basemapId);
    map['basemap_name'] = Variable<String>(basemapName);
    map['status'] = Variable<String>(status);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['min_zoom'] = Variable<int>(minZoom);
    map['max_zoom'] = Variable<int>(maxZoom);
    map['tile_count'] = Variable<int>(tileCount);
    map['region_ids_json'] = Variable<String>(regionIdsJson);
    map['bounds_json'] = Variable<String>(boundsJson);
    if (!nullToAbsent || downloadedAt != null) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  OfflinePacksCompanion toCompanion(bool nullToAbsent) {
    return OfflinePacksCompanion(
      id: Value(id),
      routeId: routeId == null && nullToAbsent
          ? const Value.absent()
          : Value(routeId),
      name: Value(name),
      basemapId: Value(basemapId),
      basemapName: Value(basemapName),
      status: Value(status),
      sizeBytes: Value(sizeBytes),
      minZoom: Value(minZoom),
      maxZoom: Value(maxZoom),
      tileCount: Value(tileCount),
      regionIdsJson: Value(regionIdsJson),
      boundsJson: Value(boundsJson),
      downloadedAt: downloadedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadedAt),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      updatedAt: Value(updatedAt),
    );
  }

  factory OfflinePack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OfflinePack(
      id: serializer.fromJson<String>(json['id']),
      routeId: serializer.fromJson<String?>(json['routeId']),
      name: serializer.fromJson<String>(json['name']),
      basemapId: serializer.fromJson<String>(json['basemapId']),
      basemapName: serializer.fromJson<String>(json['basemapName']),
      status: serializer.fromJson<String>(json['status']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      minZoom: serializer.fromJson<int>(json['minZoom']),
      maxZoom: serializer.fromJson<int>(json['maxZoom']),
      tileCount: serializer.fromJson<int>(json['tileCount']),
      regionIdsJson: serializer.fromJson<String>(json['regionIdsJson']),
      boundsJson: serializer.fromJson<String>(json['boundsJson']),
      downloadedAt: serializer.fromJson<DateTime?>(json['downloadedAt']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routeId': serializer.toJson<String?>(routeId),
      'name': serializer.toJson<String>(name),
      'basemapId': serializer.toJson<String>(basemapId),
      'basemapName': serializer.toJson<String>(basemapName),
      'status': serializer.toJson<String>(status),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'minZoom': serializer.toJson<int>(minZoom),
      'maxZoom': serializer.toJson<int>(maxZoom),
      'tileCount': serializer.toJson<int>(tileCount),
      'regionIdsJson': serializer.toJson<String>(regionIdsJson),
      'boundsJson': serializer.toJson<String>(boundsJson),
      'downloadedAt': serializer.toJson<DateTime?>(downloadedAt),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  OfflinePack copyWith({
    String? id,
    Value<String?> routeId = const Value.absent(),
    String? name,
    String? basemapId,
    String? basemapName,
    String? status,
    int? sizeBytes,
    int? minZoom,
    int? maxZoom,
    int? tileCount,
    String? regionIdsJson,
    String? boundsJson,
    Value<DateTime?> downloadedAt = const Value.absent(),
    Value<String?> errorMessage = const Value.absent(),
    DateTime? updatedAt,
  }) => OfflinePack(
    id: id ?? this.id,
    routeId: routeId.present ? routeId.value : this.routeId,
    name: name ?? this.name,
    basemapId: basemapId ?? this.basemapId,
    basemapName: basemapName ?? this.basemapName,
    status: status ?? this.status,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    minZoom: minZoom ?? this.minZoom,
    maxZoom: maxZoom ?? this.maxZoom,
    tileCount: tileCount ?? this.tileCount,
    regionIdsJson: regionIdsJson ?? this.regionIdsJson,
    boundsJson: boundsJson ?? this.boundsJson,
    downloadedAt: downloadedAt.present ? downloadedAt.value : this.downloadedAt,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  OfflinePack copyWithCompanion(OfflinePacksCompanion data) {
    return OfflinePack(
      id: data.id.present ? data.id.value : this.id,
      routeId: data.routeId.present ? data.routeId.value : this.routeId,
      name: data.name.present ? data.name.value : this.name,
      basemapId: data.basemapId.present ? data.basemapId.value : this.basemapId,
      basemapName: data.basemapName.present
          ? data.basemapName.value
          : this.basemapName,
      status: data.status.present ? data.status.value : this.status,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      minZoom: data.minZoom.present ? data.minZoom.value : this.minZoom,
      maxZoom: data.maxZoom.present ? data.maxZoom.value : this.maxZoom,
      tileCount: data.tileCount.present ? data.tileCount.value : this.tileCount,
      regionIdsJson: data.regionIdsJson.present
          ? data.regionIdsJson.value
          : this.regionIdsJson,
      boundsJson: data.boundsJson.present
          ? data.boundsJson.value
          : this.boundsJson,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OfflinePack(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('name: $name, ')
          ..write('basemapId: $basemapId, ')
          ..write('basemapName: $basemapName, ')
          ..write('status: $status, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('minZoom: $minZoom, ')
          ..write('maxZoom: $maxZoom, ')
          ..write('tileCount: $tileCount, ')
          ..write('regionIdsJson: $regionIdsJson, ')
          ..write('boundsJson: $boundsJson, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routeId,
    name,
    basemapId,
    basemapName,
    status,
    sizeBytes,
    minZoom,
    maxZoom,
    tileCount,
    regionIdsJson,
    boundsJson,
    downloadedAt,
    errorMessage,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OfflinePack &&
          other.id == this.id &&
          other.routeId == this.routeId &&
          other.name == this.name &&
          other.basemapId == this.basemapId &&
          other.basemapName == this.basemapName &&
          other.status == this.status &&
          other.sizeBytes == this.sizeBytes &&
          other.minZoom == this.minZoom &&
          other.maxZoom == this.maxZoom &&
          other.tileCount == this.tileCount &&
          other.regionIdsJson == this.regionIdsJson &&
          other.boundsJson == this.boundsJson &&
          other.downloadedAt == this.downloadedAt &&
          other.errorMessage == this.errorMessage &&
          other.updatedAt == this.updatedAt);
}

class OfflinePacksCompanion extends UpdateCompanion<OfflinePack> {
  final Value<String> id;
  final Value<String?> routeId;
  final Value<String> name;
  final Value<String> basemapId;
  final Value<String> basemapName;
  final Value<String> status;
  final Value<int> sizeBytes;
  final Value<int> minZoom;
  final Value<int> maxZoom;
  final Value<int> tileCount;
  final Value<String> regionIdsJson;
  final Value<String> boundsJson;
  final Value<DateTime?> downloadedAt;
  final Value<String?> errorMessage;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const OfflinePacksCompanion({
    this.id = const Value.absent(),
    this.routeId = const Value.absent(),
    this.name = const Value.absent(),
    this.basemapId = const Value.absent(),
    this.basemapName = const Value.absent(),
    this.status = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.minZoom = const Value.absent(),
    this.maxZoom = const Value.absent(),
    this.tileCount = const Value.absent(),
    this.regionIdsJson = const Value.absent(),
    this.boundsJson = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OfflinePacksCompanion.insert({
    required String id,
    this.routeId = const Value.absent(),
    required String name,
    required String basemapId,
    this.basemapName = const Value.absent(),
    this.status = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.minZoom = const Value.absent(),
    this.maxZoom = const Value.absent(),
    this.tileCount = const Value.absent(),
    this.regionIdsJson = const Value.absent(),
    required String boundsJson,
    this.downloadedAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       basemapId = Value(basemapId),
       boundsJson = Value(boundsJson);
  static Insertable<OfflinePack> custom({
    Expression<String>? id,
    Expression<String>? routeId,
    Expression<String>? name,
    Expression<String>? basemapId,
    Expression<String>? basemapName,
    Expression<String>? status,
    Expression<int>? sizeBytes,
    Expression<int>? minZoom,
    Expression<int>? maxZoom,
    Expression<int>? tileCount,
    Expression<String>? regionIdsJson,
    Expression<String>? boundsJson,
    Expression<DateTime>? downloadedAt,
    Expression<String>? errorMessage,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routeId != null) 'route_id': routeId,
      if (name != null) 'name': name,
      if (basemapId != null) 'basemap_id': basemapId,
      if (basemapName != null) 'basemap_name': basemapName,
      if (status != null) 'status': status,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (minZoom != null) 'min_zoom': minZoom,
      if (maxZoom != null) 'max_zoom': maxZoom,
      if (tileCount != null) 'tile_count': tileCount,
      if (regionIdsJson != null) 'region_ids_json': regionIdsJson,
      if (boundsJson != null) 'bounds_json': boundsJson,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (errorMessage != null) 'error_message': errorMessage,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OfflinePacksCompanion copyWith({
    Value<String>? id,
    Value<String?>? routeId,
    Value<String>? name,
    Value<String>? basemapId,
    Value<String>? basemapName,
    Value<String>? status,
    Value<int>? sizeBytes,
    Value<int>? minZoom,
    Value<int>? maxZoom,
    Value<int>? tileCount,
    Value<String>? regionIdsJson,
    Value<String>? boundsJson,
    Value<DateTime?>? downloadedAt,
    Value<String?>? errorMessage,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return OfflinePacksCompanion(
      id: id ?? this.id,
      routeId: routeId ?? this.routeId,
      name: name ?? this.name,
      basemapId: basemapId ?? this.basemapId,
      basemapName: basemapName ?? this.basemapName,
      status: status ?? this.status,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      minZoom: minZoom ?? this.minZoom,
      maxZoom: maxZoom ?? this.maxZoom,
      tileCount: tileCount ?? this.tileCount,
      regionIdsJson: regionIdsJson ?? this.regionIdsJson,
      boundsJson: boundsJson ?? this.boundsJson,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      errorMessage: errorMessage ?? this.errorMessage,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routeId.present) {
      map['route_id'] = Variable<String>(routeId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (basemapId.present) {
      map['basemap_id'] = Variable<String>(basemapId.value);
    }
    if (basemapName.present) {
      map['basemap_name'] = Variable<String>(basemapName.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (minZoom.present) {
      map['min_zoom'] = Variable<int>(minZoom.value);
    }
    if (maxZoom.present) {
      map['max_zoom'] = Variable<int>(maxZoom.value);
    }
    if (tileCount.present) {
      map['tile_count'] = Variable<int>(tileCount.value);
    }
    if (regionIdsJson.present) {
      map['region_ids_json'] = Variable<String>(regionIdsJson.value);
    }
    if (boundsJson.present) {
      map['bounds_json'] = Variable<String>(boundsJson.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OfflinePacksCompanion(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('name: $name, ')
          ..write('basemapId: $basemapId, ')
          ..write('basemapName: $basemapName, ')
          ..write('status: $status, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('minZoom: $minZoom, ')
          ..write('maxZoom: $maxZoom, ')
          ..write('tileCount: $tileCount, ')
          ..write('regionIdsJson: $regionIdsJson, ')
          ..write('boundsJson: $boundsJson, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedMapConfigTable extends CachedMapConfig
    with TableInfo<$CachedMapConfigTable, CachedMapConfigData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMapConfigTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payloadJson, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_map_config';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedMapConfigData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CachedMapConfigData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedMapConfigData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CachedMapConfigTable createAlias(String alias) {
    return $CachedMapConfigTable(attachedDatabase, alias);
  }
}

class CachedMapConfigData extends DataClass
    implements Insertable<CachedMapConfigData> {
  final int id;
  final String payloadJson;
  final DateTime updatedAt;
  const CachedMapConfigData({
    required this.id,
    required this.payloadJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CachedMapConfigCompanion toCompanion(bool nullToAbsent) {
    return CachedMapConfigCompanion(
      id: Value(id),
      payloadJson: Value(payloadJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory CachedMapConfigData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedMapConfigData(
      id: serializer.fromJson<int>(json['id']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CachedMapConfigData copyWith({
    int? id,
    String? payloadJson,
    DateTime? updatedAt,
  }) => CachedMapConfigData(
    id: id ?? this.id,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CachedMapConfigData copyWithCompanion(CachedMapConfigCompanion data) {
    return CachedMapConfigData(
      id: data.id.present ? data.id.value : this.id,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedMapConfigData(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payloadJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedMapConfigData &&
          other.id == this.id &&
          other.payloadJson == this.payloadJson &&
          other.updatedAt == this.updatedAt);
}

class CachedMapConfigCompanion extends UpdateCompanion<CachedMapConfigData> {
  final Value<int> id;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAt;
  const CachedMapConfigCompanion({
    this.id = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  CachedMapConfigCompanion.insert({
    this.id = const Value.absent(),
    required String payloadJson,
    this.updatedAt = const Value.absent(),
  }) : payloadJson = Value(payloadJson);
  static Insertable<CachedMapConfigData> custom({
    Expression<int>? id,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  CachedMapConfigCompanion copyWith({
    Value<int>? id,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAt,
  }) {
    return CachedMapConfigCompanion(
      id: id ?? this.id,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMapConfigCompanion(')
          ..write('id: $id, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $RecordedSessionsTable extends RecordedSessions
    with TableInfo<$RecordedSessionsTable, RecordedSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordedSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('recording'),
  );
  static const VerificationMeta _presetMeta = const VerificationMeta('preset');
  @override
  late final GeneratedColumn<String> preset = GeneratedColumn<String>(
    'preset',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('balanced'),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _elapsedSecMeta = const VerificationMeta(
    'elapsedSec',
  );
  @override
  late final GeneratedColumn<int> elapsedSec = GeneratedColumn<int>(
    'elapsed_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _ascentMMeta = const VerificationMeta(
    'ascentM',
  );
  @override
  late final GeneratedColumn<double> ascentM = GeneratedColumn<double>(
    'ascent_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _pointCountMeta = const VerificationMeta(
    'pointCount',
  );
  @override
  late final GeneratedColumn<int> pointCount = GeneratedColumn<int>(
    'point_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    status,
    preset,
    startedAt,
    updatedAt,
    elapsedSec,
    distanceM,
    ascentM,
    pointCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recorded_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordedSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('preset')) {
      context.handle(
        _presetMeta,
        preset.isAcceptableOrUnknown(data['preset']!, _presetMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('elapsed_sec')) {
      context.handle(
        _elapsedSecMeta,
        elapsedSec.isAcceptableOrUnknown(data['elapsed_sec']!, _elapsedSecMeta),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    }
    if (data.containsKey('ascent_m')) {
      context.handle(
        _ascentMMeta,
        ascentM.isAcceptableOrUnknown(data['ascent_m']!, _ascentMMeta),
      );
    }
    if (data.containsKey('point_count')) {
      context.handle(
        _pointCountMeta,
        pointCount.isAcceptableOrUnknown(data['point_count']!, _pointCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordedSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordedSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      preset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}preset'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      elapsedSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}elapsed_sec'],
      )!,
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      ascentM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ascent_m'],
      )!,
      pointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}point_count'],
      )!,
    );
  }

  @override
  $RecordedSessionsTable createAlias(String alias) {
    return $RecordedSessionsTable(attachedDatabase, alias);
  }
}

class RecordedSession extends DataClass implements Insertable<RecordedSession> {
  final String id;
  final String status;
  final String preset;
  final DateTime startedAt;
  final DateTime updatedAt;
  final int elapsedSec;
  final double distanceM;
  final double ascentM;
  final int pointCount;
  const RecordedSession({
    required this.id,
    required this.status,
    required this.preset,
    required this.startedAt,
    required this.updatedAt,
    required this.elapsedSec,
    required this.distanceM,
    required this.ascentM,
    required this.pointCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['status'] = Variable<String>(status);
    map['preset'] = Variable<String>(preset);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['elapsed_sec'] = Variable<int>(elapsedSec);
    map['distance_m'] = Variable<double>(distanceM);
    map['ascent_m'] = Variable<double>(ascentM);
    map['point_count'] = Variable<int>(pointCount);
    return map;
  }

  RecordedSessionsCompanion toCompanion(bool nullToAbsent) {
    return RecordedSessionsCompanion(
      id: Value(id),
      status: Value(status),
      preset: Value(preset),
      startedAt: Value(startedAt),
      updatedAt: Value(updatedAt),
      elapsedSec: Value(elapsedSec),
      distanceM: Value(distanceM),
      ascentM: Value(ascentM),
      pointCount: Value(pointCount),
    );
  }

  factory RecordedSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordedSession(
      id: serializer.fromJson<String>(json['id']),
      status: serializer.fromJson<String>(json['status']),
      preset: serializer.fromJson<String>(json['preset']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      elapsedSec: serializer.fromJson<int>(json['elapsedSec']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      ascentM: serializer.fromJson<double>(json['ascentM']),
      pointCount: serializer.fromJson<int>(json['pointCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'status': serializer.toJson<String>(status),
      'preset': serializer.toJson<String>(preset),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'elapsedSec': serializer.toJson<int>(elapsedSec),
      'distanceM': serializer.toJson<double>(distanceM),
      'ascentM': serializer.toJson<double>(ascentM),
      'pointCount': serializer.toJson<int>(pointCount),
    };
  }

  RecordedSession copyWith({
    String? id,
    String? status,
    String? preset,
    DateTime? startedAt,
    DateTime? updatedAt,
    int? elapsedSec,
    double? distanceM,
    double? ascentM,
    int? pointCount,
  }) => RecordedSession(
    id: id ?? this.id,
    status: status ?? this.status,
    preset: preset ?? this.preset,
    startedAt: startedAt ?? this.startedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    elapsedSec: elapsedSec ?? this.elapsedSec,
    distanceM: distanceM ?? this.distanceM,
    ascentM: ascentM ?? this.ascentM,
    pointCount: pointCount ?? this.pointCount,
  );
  RecordedSession copyWithCompanion(RecordedSessionsCompanion data) {
    return RecordedSession(
      id: data.id.present ? data.id.value : this.id,
      status: data.status.present ? data.status.value : this.status,
      preset: data.preset.present ? data.preset.value : this.preset,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      elapsedSec: data.elapsedSec.present
          ? data.elapsedSec.value
          : this.elapsedSec,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      ascentM: data.ascentM.present ? data.ascentM.value : this.ascentM,
      pointCount: data.pointCount.present
          ? data.pointCount.value
          : this.pointCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSession(')
          ..write('id: $id, ')
          ..write('status: $status, ')
          ..write('preset: $preset, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('elapsedSec: $elapsedSec, ')
          ..write('distanceM: $distanceM, ')
          ..write('ascentM: $ascentM, ')
          ..write('pointCount: $pointCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    status,
    preset,
    startedAt,
    updatedAt,
    elapsedSec,
    distanceM,
    ascentM,
    pointCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordedSession &&
          other.id == this.id &&
          other.status == this.status &&
          other.preset == this.preset &&
          other.startedAt == this.startedAt &&
          other.updatedAt == this.updatedAt &&
          other.elapsedSec == this.elapsedSec &&
          other.distanceM == this.distanceM &&
          other.ascentM == this.ascentM &&
          other.pointCount == this.pointCount);
}

class RecordedSessionsCompanion extends UpdateCompanion<RecordedSession> {
  final Value<String> id;
  final Value<String> status;
  final Value<String> preset;
  final Value<DateTime> startedAt;
  final Value<DateTime> updatedAt;
  final Value<int> elapsedSec;
  final Value<double> distanceM;
  final Value<double> ascentM;
  final Value<int> pointCount;
  final Value<int> rowid;
  const RecordedSessionsCompanion({
    this.id = const Value.absent(),
    this.status = const Value.absent(),
    this.preset = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.elapsedSec = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.ascentM = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordedSessionsCompanion.insert({
    required String id,
    this.status = const Value.absent(),
    this.preset = const Value.absent(),
    required DateTime startedAt,
    this.updatedAt = const Value.absent(),
    this.elapsedSec = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.ascentM = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startedAt = Value(startedAt);
  static Insertable<RecordedSession> custom({
    Expression<String>? id,
    Expression<String>? status,
    Expression<String>? preset,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? elapsedSec,
    Expression<double>? distanceM,
    Expression<double>? ascentM,
    Expression<int>? pointCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (status != null) 'status': status,
      if (preset != null) 'preset': preset,
      if (startedAt != null) 'started_at': startedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (elapsedSec != null) 'elapsed_sec': elapsedSec,
      if (distanceM != null) 'distance_m': distanceM,
      if (ascentM != null) 'ascent_m': ascentM,
      if (pointCount != null) 'point_count': pointCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordedSessionsCompanion copyWith({
    Value<String>? id,
    Value<String>? status,
    Value<String>? preset,
    Value<DateTime>? startedAt,
    Value<DateTime>? updatedAt,
    Value<int>? elapsedSec,
    Value<double>? distanceM,
    Value<double>? ascentM,
    Value<int>? pointCount,
    Value<int>? rowid,
  }) {
    return RecordedSessionsCompanion(
      id: id ?? this.id,
      status: status ?? this.status,
      preset: preset ?? this.preset,
      startedAt: startedAt ?? this.startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      distanceM: distanceM ?? this.distanceM,
      ascentM: ascentM ?? this.ascentM,
      pointCount: pointCount ?? this.pointCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (preset.present) {
      map['preset'] = Variable<String>(preset.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (elapsedSec.present) {
      map['elapsed_sec'] = Variable<int>(elapsedSec.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (ascentM.present) {
      map['ascent_m'] = Variable<double>(ascentM.value);
    }
    if (pointCount.present) {
      map['point_count'] = Variable<int>(pointCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordedSessionsCompanion(')
          ..write('id: $id, ')
          ..write('status: $status, ')
          ..write('preset: $preset, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('elapsedSec: $elapsedSec, ')
          ..write('distanceM: $distanceM, ')
          ..write('ascentM: $ascentM, ')
          ..write('pointCount: $pointCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordedPointsTable extends RecordedPoints
    with TableInfo<$RecordedPointsTable, RecordedPoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordedPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eleMeta = const VerificationMeta('ele');
  @override
  late final GeneratedColumn<double> ele = GeneratedColumn<double>(
    'ele',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timestampSecMeta = const VerificationMeta(
    'timestampSec',
  );
  @override
  late final GeneratedColumn<int> timestampSec = GeneratedColumn<int>(
    'timestamp_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    seq,
    lat,
    lon,
    ele,
    accuracyM,
    timestampSec,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recorded_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordedPoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    } else if (isInserting) {
      context.missing(_lonMeta);
    }
    if (data.containsKey('ele')) {
      context.handle(
        _eleMeta,
        ele.isAcceptableOrUnknown(data['ele']!, _eleMeta),
      );
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    }
    if (data.containsKey('timestamp_sec')) {
      context.handle(
        _timestampSecMeta,
        timestampSec.isAcceptableOrUnknown(
          data['timestamp_sec']!,
          _timestampSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampSecMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId, seq};
  @override
  RecordedPoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordedPoint(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      )!,
      ele: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ele'],
      ),
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      ),
      timestampSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_sec'],
      )!,
    );
  }

  @override
  $RecordedPointsTable createAlias(String alias) {
    return $RecordedPointsTable(attachedDatabase, alias);
  }
}

class RecordedPoint extends DataClass implements Insertable<RecordedPoint> {
  final String sessionId;
  final int seq;
  final double lat;
  final double lon;
  final double? ele;
  final double? accuracyM;
  final int timestampSec;
  const RecordedPoint({
    required this.sessionId,
    required this.seq,
    required this.lat,
    required this.lon,
    this.ele,
    this.accuracyM,
    required this.timestampSec,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['seq'] = Variable<int>(seq);
    map['lat'] = Variable<double>(lat);
    map['lon'] = Variable<double>(lon);
    if (!nullToAbsent || ele != null) {
      map['ele'] = Variable<double>(ele);
    }
    if (!nullToAbsent || accuracyM != null) {
      map['accuracy_m'] = Variable<double>(accuracyM);
    }
    map['timestamp_sec'] = Variable<int>(timestampSec);
    return map;
  }

  RecordedPointsCompanion toCompanion(bool nullToAbsent) {
    return RecordedPointsCompanion(
      sessionId: Value(sessionId),
      seq: Value(seq),
      lat: Value(lat),
      lon: Value(lon),
      ele: ele == null && nullToAbsent ? const Value.absent() : Value(ele),
      accuracyM: accuracyM == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracyM),
      timestampSec: Value(timestampSec),
    );
  }

  factory RecordedPoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordedPoint(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      seq: serializer.fromJson<int>(json['seq']),
      lat: serializer.fromJson<double>(json['lat']),
      lon: serializer.fromJson<double>(json['lon']),
      ele: serializer.fromJson<double?>(json['ele']),
      accuracyM: serializer.fromJson<double?>(json['accuracyM']),
      timestampSec: serializer.fromJson<int>(json['timestampSec']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'seq': serializer.toJson<int>(seq),
      'lat': serializer.toJson<double>(lat),
      'lon': serializer.toJson<double>(lon),
      'ele': serializer.toJson<double?>(ele),
      'accuracyM': serializer.toJson<double?>(accuracyM),
      'timestampSec': serializer.toJson<int>(timestampSec),
    };
  }

  RecordedPoint copyWith({
    String? sessionId,
    int? seq,
    double? lat,
    double? lon,
    Value<double?> ele = const Value.absent(),
    Value<double?> accuracyM = const Value.absent(),
    int? timestampSec,
  }) => RecordedPoint(
    sessionId: sessionId ?? this.sessionId,
    seq: seq ?? this.seq,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    ele: ele.present ? ele.value : this.ele,
    accuracyM: accuracyM.present ? accuracyM.value : this.accuracyM,
    timestampSec: timestampSec ?? this.timestampSec,
  );
  RecordedPoint copyWithCompanion(RecordedPointsCompanion data) {
    return RecordedPoint(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      seq: data.seq.present ? data.seq.value : this.seq,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      ele: data.ele.present ? data.ele.value : this.ele,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      timestampSec: data.timestampSec.present
          ? data.timestampSec.value
          : this.timestampSec,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordedPoint(')
          ..write('sessionId: $sessionId, ')
          ..write('seq: $seq, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('ele: $ele, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('timestampSec: $timestampSec')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sessionId, seq, lat, lon, ele, accuracyM, timestampSec);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordedPoint &&
          other.sessionId == this.sessionId &&
          other.seq == this.seq &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.ele == this.ele &&
          other.accuracyM == this.accuracyM &&
          other.timestampSec == this.timestampSec);
}

class RecordedPointsCompanion extends UpdateCompanion<RecordedPoint> {
  final Value<String> sessionId;
  final Value<int> seq;
  final Value<double> lat;
  final Value<double> lon;
  final Value<double?> ele;
  final Value<double?> accuracyM;
  final Value<int> timestampSec;
  final Value<int> rowid;
  const RecordedPointsCompanion({
    this.sessionId = const Value.absent(),
    this.seq = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.ele = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.timestampSec = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordedPointsCompanion.insert({
    required String sessionId,
    required int seq,
    required double lat,
    required double lon,
    this.ele = const Value.absent(),
    this.accuracyM = const Value.absent(),
    required int timestampSec,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       seq = Value(seq),
       lat = Value(lat),
       lon = Value(lon),
       timestampSec = Value(timestampSec);
  static Insertable<RecordedPoint> custom({
    Expression<String>? sessionId,
    Expression<int>? seq,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<double>? ele,
    Expression<double>? accuracyM,
    Expression<int>? timestampSec,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (seq != null) 'seq': seq,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (ele != null) 'ele': ele,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (timestampSec != null) 'timestamp_sec': timestampSec,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordedPointsCompanion copyWith({
    Value<String>? sessionId,
    Value<int>? seq,
    Value<double>? lat,
    Value<double>? lon,
    Value<double?>? ele,
    Value<double?>? accuracyM,
    Value<int>? timestampSec,
    Value<int>? rowid,
  }) {
    return RecordedPointsCompanion(
      sessionId: sessionId ?? this.sessionId,
      seq: seq ?? this.seq,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      ele: ele ?? this.ele,
      accuracyM: accuracyM ?? this.accuracyM,
      timestampSec: timestampSec ?? this.timestampSec,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (ele.present) {
      map['ele'] = Variable<double>(ele.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (timestampSec.present) {
      map['timestamp_sec'] = Variable<int>(timestampSec.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordedPointsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('seq: $seq, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('ele: $ele, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('timestampSec: $timestampSec, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingRouteUploadsTable extends PendingRouteUploads
    with TableInfo<$PendingRouteUploadsTable, PendingRouteUpload> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingRouteUploadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceKmMeta = const VerificationMeta(
    'distanceKm',
  );
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
    'distance_km',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _excludeFromStatsMeta = const VerificationMeta(
    'excludeFromStats',
  );
  @override
  late final GeneratedColumn<bool> excludeFromStats = GeneratedColumn<bool>(
    'exclude_from_stats',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_from_stats" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    name,
    distanceKm,
    payloadJson,
    excludeFromStats,
    status,
    attempts,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_route_uploads';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingRouteUpload> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('distance_km')) {
      context.handle(
        _distanceKmMeta,
        distanceKm.isAcceptableOrUnknown(data['distance_km']!, _distanceKmMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceKmMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('exclude_from_stats')) {
      context.handle(
        _excludeFromStatsMeta,
        excludeFromStats.isAcceptableOrUnknown(
          data['exclude_from_stats']!,
          _excludeFromStatsMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingRouteUpload map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingRouteUpload(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      distanceKm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_km'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      excludeFromStats: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_from_stats'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PendingRouteUploadsTable createAlias(String alias) {
    return $PendingRouteUploadsTable(attachedDatabase, alias);
  }
}

class PendingRouteUpload extends DataClass
    implements Insertable<PendingRouteUpload> {
  final String id;
  final String? sessionId;
  final String name;
  final double distanceKm;
  final String payloadJson;
  final bool excludeFromStats;
  final String status;
  final int attempts;
  final String? lastError;
  final DateTime createdAt;
  const PendingRouteUpload({
    required this.id,
    this.sessionId,
    required this.name,
    required this.distanceKm,
    required this.payloadJson,
    required this.excludeFromStats,
    required this.status,
    required this.attempts,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<String>(sessionId);
    }
    map['name'] = Variable<String>(name);
    map['distance_km'] = Variable<double>(distanceKm);
    map['payload_json'] = Variable<String>(payloadJson);
    map['exclude_from_stats'] = Variable<bool>(excludeFromStats);
    map['status'] = Variable<String>(status);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PendingRouteUploadsCompanion toCompanion(bool nullToAbsent) {
    return PendingRouteUploadsCompanion(
      id: Value(id),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      name: Value(name),
      distanceKm: Value(distanceKm),
      payloadJson: Value(payloadJson),
      excludeFromStats: Value(excludeFromStats),
      status: Value(status),
      attempts: Value(attempts),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory PendingRouteUpload.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingRouteUpload(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String?>(json['sessionId']),
      name: serializer.fromJson<String>(json['name']),
      distanceKm: serializer.fromJson<double>(json['distanceKm']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      excludeFromStats: serializer.fromJson<bool>(json['excludeFromStats']),
      status: serializer.fromJson<String>(json['status']),
      attempts: serializer.fromJson<int>(json['attempts']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String?>(sessionId),
      'name': serializer.toJson<String>(name),
      'distanceKm': serializer.toJson<double>(distanceKm),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'excludeFromStats': serializer.toJson<bool>(excludeFromStats),
      'status': serializer.toJson<String>(status),
      'attempts': serializer.toJson<int>(attempts),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PendingRouteUpload copyWith({
    String? id,
    Value<String?> sessionId = const Value.absent(),
    String? name,
    double? distanceKm,
    String? payloadJson,
    bool? excludeFromStats,
    String? status,
    int? attempts,
    Value<String?> lastError = const Value.absent(),
    DateTime? createdAt,
  }) => PendingRouteUpload(
    id: id ?? this.id,
    sessionId: sessionId.present ? sessionId.value : this.sessionId,
    name: name ?? this.name,
    distanceKm: distanceKm ?? this.distanceKm,
    payloadJson: payloadJson ?? this.payloadJson,
    excludeFromStats: excludeFromStats ?? this.excludeFromStats,
    status: status ?? this.status,
    attempts: attempts ?? this.attempts,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  PendingRouteUpload copyWithCompanion(PendingRouteUploadsCompanion data) {
    return PendingRouteUpload(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      name: data.name.present ? data.name.value : this.name,
      distanceKm: data.distanceKm.present
          ? data.distanceKm.value
          : this.distanceKm,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      excludeFromStats: data.excludeFromStats.present
          ? data.excludeFromStats.value
          : this.excludeFromStats,
      status: data.status.present ? data.status.value : this.status,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingRouteUpload(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('excludeFromStats: $excludeFromStats, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    name,
    distanceKm,
    payloadJson,
    excludeFromStats,
    status,
    attempts,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingRouteUpload &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.name == this.name &&
          other.distanceKm == this.distanceKm &&
          other.payloadJson == this.payloadJson &&
          other.excludeFromStats == this.excludeFromStats &&
          other.status == this.status &&
          other.attempts == this.attempts &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class PendingRouteUploadsCompanion extends UpdateCompanion<PendingRouteUpload> {
  final Value<String> id;
  final Value<String?> sessionId;
  final Value<String> name;
  final Value<double> distanceKm;
  final Value<String> payloadJson;
  final Value<bool> excludeFromStats;
  final Value<String> status;
  final Value<int> attempts;
  final Value<String?> lastError;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PendingRouteUploadsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.name = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.excludeFromStats = const Value.absent(),
    this.status = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingRouteUploadsCompanion.insert({
    required String id,
    this.sessionId = const Value.absent(),
    required String name,
    required double distanceKm,
    required String payloadJson,
    this.excludeFromStats = const Value.absent(),
    this.status = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       distanceKm = Value(distanceKm),
       payloadJson = Value(payloadJson);
  static Insertable<PendingRouteUpload> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? name,
    Expression<double>? distanceKm,
    Expression<String>? payloadJson,
    Expression<bool>? excludeFromStats,
    Expression<String>? status,
    Expression<int>? attempts,
    Expression<String>? lastError,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (name != null) 'name': name,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (excludeFromStats != null) 'exclude_from_stats': excludeFromStats,
      if (status != null) 'status': status,
      if (attempts != null) 'attempts': attempts,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingRouteUploadsCompanion copyWith({
    Value<String>? id,
    Value<String?>? sessionId,
    Value<String>? name,
    Value<double>? distanceKm,
    Value<String>? payloadJson,
    Value<bool>? excludeFromStats,
    Value<String>? status,
    Value<int>? attempts,
    Value<String?>? lastError,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PendingRouteUploadsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      name: name ?? this.name,
      distanceKm: distanceKm ?? this.distanceKm,
      payloadJson: payloadJson ?? this.payloadJson,
      excludeFromStats: excludeFromStats ?? this.excludeFromStats,
      status: status ?? this.status,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (excludeFromStats.present) {
      map['exclude_from_stats'] = Variable<bool>(excludeFromStats.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingRouteUploadsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('name: $name, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('excludeFromStats: $excludeFromStats, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingPhotoUploadsTable extends PendingPhotoUploads
    with TableInfo<$PendingPhotoUploadsTable, PendingPhotoUpload> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingPhotoUploadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localFilePathMeta = const VerificationMeta(
    'localFilePath',
  );
  @override
  late final GeneratedColumn<String> localFilePath = GeneratedColumn<String>(
    'local_file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalFilenameMeta = const VerificationMeta(
    'originalFilename',
  );
  @override
  late final GeneratedColumn<String> originalFilename = GeneratedColumn<String>(
    'original_filename',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeIdMeta = const VerificationMeta(
    'routeId',
  );
  @override
  late final GeneratedColumn<String> routeId = GeneratedColumn<String>(
    'route_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localRecordingIdMeta = const VerificationMeta(
    'localRecordingId',
  );
  @override
  late final GeneratedColumn<String> localRecordingId = GeneratedColumn<String>(
    'local_recording_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
    'lon',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tzOffsetMinutesMeta = const VerificationMeta(
    'tzOffsetMinutes',
  );
  @override
  late final GeneratedColumn<int> tzOffsetMinutes = GeneratedColumn<int>(
    'tz_offset_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _takenAtMeta = const VerificationMeta(
    'takenAt',
  );
  @override
  late final GeneratedColumn<String> takenAt = GeneratedColumn<String>(
    'taken_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('queued'),
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextRetryAtMeta = const VerificationMeta(
    'nextRetryAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextRetryAt = GeneratedColumn<DateTime>(
    'next_retry_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    localFilePath,
    originalFilename,
    routeId,
    localRecordingId,
    lon,
    lat,
    tzOffsetMinutes,
    takenAt,
    status,
    attempts,
    nextRetryAt,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_photo_uploads';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingPhotoUpload> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('local_file_path')) {
      context.handle(
        _localFilePathMeta,
        localFilePath.isAcceptableOrUnknown(
          data['local_file_path']!,
          _localFilePathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localFilePathMeta);
    }
    if (data.containsKey('original_filename')) {
      context.handle(
        _originalFilenameMeta,
        originalFilename.isAcceptableOrUnknown(
          data['original_filename']!,
          _originalFilenameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalFilenameMeta);
    }
    if (data.containsKey('route_id')) {
      context.handle(
        _routeIdMeta,
        routeId.isAcceptableOrUnknown(data['route_id']!, _routeIdMeta),
      );
    }
    if (data.containsKey('local_recording_id')) {
      context.handle(
        _localRecordingIdMeta,
        localRecordingId.isAcceptableOrUnknown(
          data['local_recording_id']!,
          _localRecordingIdMeta,
        ),
      );
    }
    if (data.containsKey('lon')) {
      context.handle(
        _lonMeta,
        lon.isAcceptableOrUnknown(data['lon']!, _lonMeta),
      );
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    }
    if (data.containsKey('tz_offset_minutes')) {
      context.handle(
        _tzOffsetMinutesMeta,
        tzOffsetMinutes.isAcceptableOrUnknown(
          data['tz_offset_minutes']!,
          _tzOffsetMinutesMeta,
        ),
      );
    }
    if (data.containsKey('taken_at')) {
      context.handle(
        _takenAtMeta,
        takenAt.isAcceptableOrUnknown(data['taken_at']!, _takenAtMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
        _nextRetryAtMeta,
        nextRetryAt.isAcceptableOrUnknown(
          data['next_retry_at']!,
          _nextRetryAtMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingPhotoUpload map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingPhotoUpload(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      localFilePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_file_path'],
      )!,
      originalFilename: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_filename'],
      )!,
      routeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_id'],
      ),
      localRecordingId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_recording_id'],
      ),
      lon: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lon'],
      ),
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      ),
      tzOffsetMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tz_offset_minutes'],
      )!,
      takenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}taken_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextRetryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_retry_at'],
      ),
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PendingPhotoUploadsTable createAlias(String alias) {
    return $PendingPhotoUploadsTable(attachedDatabase, alias);
  }
}

class PendingPhotoUpload extends DataClass
    implements Insertable<PendingPhotoUpload> {
  final String id;
  final String localFilePath;
  final String originalFilename;
  final String? routeId;
  final String? localRecordingId;
  final double? lon;
  final double? lat;
  final int tzOffsetMinutes;
  final String? takenAt;
  final String status;
  final int attempts;
  final DateTime? nextRetryAt;
  final String? lastError;
  final DateTime createdAt;
  const PendingPhotoUpload({
    required this.id,
    required this.localFilePath,
    required this.originalFilename,
    this.routeId,
    this.localRecordingId,
    this.lon,
    this.lat,
    required this.tzOffsetMinutes,
    this.takenAt,
    required this.status,
    required this.attempts,
    this.nextRetryAt,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['local_file_path'] = Variable<String>(localFilePath);
    map['original_filename'] = Variable<String>(originalFilename);
    if (!nullToAbsent || routeId != null) {
      map['route_id'] = Variable<String>(routeId);
    }
    if (!nullToAbsent || localRecordingId != null) {
      map['local_recording_id'] = Variable<String>(localRecordingId);
    }
    if (!nullToAbsent || lon != null) {
      map['lon'] = Variable<double>(lon);
    }
    if (!nullToAbsent || lat != null) {
      map['lat'] = Variable<double>(lat);
    }
    map['tz_offset_minutes'] = Variable<int>(tzOffsetMinutes);
    if (!nullToAbsent || takenAt != null) {
      map['taken_at'] = Variable<String>(takenAt);
    }
    map['status'] = Variable<String>(status);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || nextRetryAt != null) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PendingPhotoUploadsCompanion toCompanion(bool nullToAbsent) {
    return PendingPhotoUploadsCompanion(
      id: Value(id),
      localFilePath: Value(localFilePath),
      originalFilename: Value(originalFilename),
      routeId: routeId == null && nullToAbsent
          ? const Value.absent()
          : Value(routeId),
      localRecordingId: localRecordingId == null && nullToAbsent
          ? const Value.absent()
          : Value(localRecordingId),
      lon: lon == null && nullToAbsent ? const Value.absent() : Value(lon),
      lat: lat == null && nullToAbsent ? const Value.absent() : Value(lat),
      tzOffsetMinutes: Value(tzOffsetMinutes),
      takenAt: takenAt == null && nullToAbsent
          ? const Value.absent()
          : Value(takenAt),
      status: Value(status),
      attempts: Value(attempts),
      nextRetryAt: nextRetryAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory PendingPhotoUpload.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingPhotoUpload(
      id: serializer.fromJson<String>(json['id']),
      localFilePath: serializer.fromJson<String>(json['localFilePath']),
      originalFilename: serializer.fromJson<String>(json['originalFilename']),
      routeId: serializer.fromJson<String?>(json['routeId']),
      localRecordingId: serializer.fromJson<String?>(json['localRecordingId']),
      lon: serializer.fromJson<double?>(json['lon']),
      lat: serializer.fromJson<double?>(json['lat']),
      tzOffsetMinutes: serializer.fromJson<int>(json['tzOffsetMinutes']),
      takenAt: serializer.fromJson<String?>(json['takenAt']),
      status: serializer.fromJson<String>(json['status']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextRetryAt: serializer.fromJson<DateTime?>(json['nextRetryAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'localFilePath': serializer.toJson<String>(localFilePath),
      'originalFilename': serializer.toJson<String>(originalFilename),
      'routeId': serializer.toJson<String?>(routeId),
      'localRecordingId': serializer.toJson<String?>(localRecordingId),
      'lon': serializer.toJson<double?>(lon),
      'lat': serializer.toJson<double?>(lat),
      'tzOffsetMinutes': serializer.toJson<int>(tzOffsetMinutes),
      'takenAt': serializer.toJson<String?>(takenAt),
      'status': serializer.toJson<String>(status),
      'attempts': serializer.toJson<int>(attempts),
      'nextRetryAt': serializer.toJson<DateTime?>(nextRetryAt),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PendingPhotoUpload copyWith({
    String? id,
    String? localFilePath,
    String? originalFilename,
    Value<String?> routeId = const Value.absent(),
    Value<String?> localRecordingId = const Value.absent(),
    Value<double?> lon = const Value.absent(),
    Value<double?> lat = const Value.absent(),
    int? tzOffsetMinutes,
    Value<String?> takenAt = const Value.absent(),
    String? status,
    int? attempts,
    Value<DateTime?> nextRetryAt = const Value.absent(),
    Value<String?> lastError = const Value.absent(),
    DateTime? createdAt,
  }) => PendingPhotoUpload(
    id: id ?? this.id,
    localFilePath: localFilePath ?? this.localFilePath,
    originalFilename: originalFilename ?? this.originalFilename,
    routeId: routeId.present ? routeId.value : this.routeId,
    localRecordingId: localRecordingId.present
        ? localRecordingId.value
        : this.localRecordingId,
    lon: lon.present ? lon.value : this.lon,
    lat: lat.present ? lat.value : this.lat,
    tzOffsetMinutes: tzOffsetMinutes ?? this.tzOffsetMinutes,
    takenAt: takenAt.present ? takenAt.value : this.takenAt,
    status: status ?? this.status,
    attempts: attempts ?? this.attempts,
    nextRetryAt: nextRetryAt.present ? nextRetryAt.value : this.nextRetryAt,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  PendingPhotoUpload copyWithCompanion(PendingPhotoUploadsCompanion data) {
    return PendingPhotoUpload(
      id: data.id.present ? data.id.value : this.id,
      localFilePath: data.localFilePath.present
          ? data.localFilePath.value
          : this.localFilePath,
      originalFilename: data.originalFilename.present
          ? data.originalFilename.value
          : this.originalFilename,
      routeId: data.routeId.present ? data.routeId.value : this.routeId,
      localRecordingId: data.localRecordingId.present
          ? data.localRecordingId.value
          : this.localRecordingId,
      lon: data.lon.present ? data.lon.value : this.lon,
      lat: data.lat.present ? data.lat.value : this.lat,
      tzOffsetMinutes: data.tzOffsetMinutes.present
          ? data.tzOffsetMinutes.value
          : this.tzOffsetMinutes,
      takenAt: data.takenAt.present ? data.takenAt.value : this.takenAt,
      status: data.status.present ? data.status.value : this.status,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextRetryAt: data.nextRetryAt.present
          ? data.nextRetryAt.value
          : this.nextRetryAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingPhotoUpload(')
          ..write('id: $id, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('originalFilename: $originalFilename, ')
          ..write('routeId: $routeId, ')
          ..write('localRecordingId: $localRecordingId, ')
          ..write('lon: $lon, ')
          ..write('lat: $lat, ')
          ..write('tzOffsetMinutes: $tzOffsetMinutes, ')
          ..write('takenAt: $takenAt, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    localFilePath,
    originalFilename,
    routeId,
    localRecordingId,
    lon,
    lat,
    tzOffsetMinutes,
    takenAt,
    status,
    attempts,
    nextRetryAt,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingPhotoUpload &&
          other.id == this.id &&
          other.localFilePath == this.localFilePath &&
          other.originalFilename == this.originalFilename &&
          other.routeId == this.routeId &&
          other.localRecordingId == this.localRecordingId &&
          other.lon == this.lon &&
          other.lat == this.lat &&
          other.tzOffsetMinutes == this.tzOffsetMinutes &&
          other.takenAt == this.takenAt &&
          other.status == this.status &&
          other.attempts == this.attempts &&
          other.nextRetryAt == this.nextRetryAt &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class PendingPhotoUploadsCompanion extends UpdateCompanion<PendingPhotoUpload> {
  final Value<String> id;
  final Value<String> localFilePath;
  final Value<String> originalFilename;
  final Value<String?> routeId;
  final Value<String?> localRecordingId;
  final Value<double?> lon;
  final Value<double?> lat;
  final Value<int> tzOffsetMinutes;
  final Value<String?> takenAt;
  final Value<String> status;
  final Value<int> attempts;
  final Value<DateTime?> nextRetryAt;
  final Value<String?> lastError;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PendingPhotoUploadsCompanion({
    this.id = const Value.absent(),
    this.localFilePath = const Value.absent(),
    this.originalFilename = const Value.absent(),
    this.routeId = const Value.absent(),
    this.localRecordingId = const Value.absent(),
    this.lon = const Value.absent(),
    this.lat = const Value.absent(),
    this.tzOffsetMinutes = const Value.absent(),
    this.takenAt = const Value.absent(),
    this.status = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingPhotoUploadsCompanion.insert({
    required String id,
    required String localFilePath,
    required String originalFilename,
    this.routeId = const Value.absent(),
    this.localRecordingId = const Value.absent(),
    this.lon = const Value.absent(),
    this.lat = const Value.absent(),
    this.tzOffsetMinutes = const Value.absent(),
    this.takenAt = const Value.absent(),
    this.status = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       localFilePath = Value(localFilePath),
       originalFilename = Value(originalFilename);
  static Insertable<PendingPhotoUpload> custom({
    Expression<String>? id,
    Expression<String>? localFilePath,
    Expression<String>? originalFilename,
    Expression<String>? routeId,
    Expression<String>? localRecordingId,
    Expression<double>? lon,
    Expression<double>? lat,
    Expression<int>? tzOffsetMinutes,
    Expression<String>? takenAt,
    Expression<String>? status,
    Expression<int>? attempts,
    Expression<DateTime>? nextRetryAt,
    Expression<String>? lastError,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (localFilePath != null) 'local_file_path': localFilePath,
      if (originalFilename != null) 'original_filename': originalFilename,
      if (routeId != null) 'route_id': routeId,
      if (localRecordingId != null) 'local_recording_id': localRecordingId,
      if (lon != null) 'lon': lon,
      if (lat != null) 'lat': lat,
      if (tzOffsetMinutes != null) 'tz_offset_minutes': tzOffsetMinutes,
      if (takenAt != null) 'taken_at': takenAt,
      if (status != null) 'status': status,
      if (attempts != null) 'attempts': attempts,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingPhotoUploadsCompanion copyWith({
    Value<String>? id,
    Value<String>? localFilePath,
    Value<String>? originalFilename,
    Value<String?>? routeId,
    Value<String?>? localRecordingId,
    Value<double?>? lon,
    Value<double?>? lat,
    Value<int>? tzOffsetMinutes,
    Value<String?>? takenAt,
    Value<String>? status,
    Value<int>? attempts,
    Value<DateTime?>? nextRetryAt,
    Value<String?>? lastError,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PendingPhotoUploadsCompanion(
      id: id ?? this.id,
      localFilePath: localFilePath ?? this.localFilePath,
      originalFilename: originalFilename ?? this.originalFilename,
      routeId: routeId ?? this.routeId,
      localRecordingId: localRecordingId ?? this.localRecordingId,
      lon: lon ?? this.lon,
      lat: lat ?? this.lat,
      tzOffsetMinutes: tzOffsetMinutes ?? this.tzOffsetMinutes,
      takenAt: takenAt ?? this.takenAt,
      status: status ?? this.status,
      attempts: attempts ?? this.attempts,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (localFilePath.present) {
      map['local_file_path'] = Variable<String>(localFilePath.value);
    }
    if (originalFilename.present) {
      map['original_filename'] = Variable<String>(originalFilename.value);
    }
    if (routeId.present) {
      map['route_id'] = Variable<String>(routeId.value);
    }
    if (localRecordingId.present) {
      map['local_recording_id'] = Variable<String>(localRecordingId.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (tzOffsetMinutes.present) {
      map['tz_offset_minutes'] = Variable<int>(tzOffsetMinutes.value);
    }
    if (takenAt.present) {
      map['taken_at'] = Variable<String>(takenAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingPhotoUploadsCompanion(')
          ..write('id: $id, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('originalFilename: $originalFilename, ')
          ..write('routeId: $routeId, ')
          ..write('localRecordingId: $localRecordingId, ')
          ..write('lon: $lon, ')
          ..write('lat: $lat, ')
          ..write('tzOffsetMinutes: $tzOffsetMinutes, ')
          ..write('takenAt: $takenAt, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('nextRetryAt: $nextRetryAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedRoutePhotosTable extends CachedRoutePhotos
    with TableInfo<$CachedRoutePhotosTable, CachedRoutePhoto> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedRoutePhotosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeIdMeta = const VerificationMeta(
    'routeId',
  );
  @override
  late final GeneratedColumn<String> routeId = GeneratedColumn<String>(
    'route_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [id, routeId, payloadJson, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_route_photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedRoutePhoto> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('route_id')) {
      context.handle(
        _routeIdMeta,
        routeId.isAcceptableOrUnknown(data['route_id']!, _routeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routeIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CachedRoutePhoto map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedRoutePhoto(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CachedRoutePhotosTable createAlias(String alias) {
    return $CachedRoutePhotosTable(attachedDatabase, alias);
  }
}

class CachedRoutePhoto extends DataClass
    implements Insertable<CachedRoutePhoto> {
  final String id;
  final String routeId;
  final String payloadJson;
  final DateTime updatedAt;
  const CachedRoutePhoto({
    required this.id,
    required this.routeId,
    required this.payloadJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['route_id'] = Variable<String>(routeId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CachedRoutePhotosCompanion toCompanion(bool nullToAbsent) {
    return CachedRoutePhotosCompanion(
      id: Value(id),
      routeId: Value(routeId),
      payloadJson: Value(payloadJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory CachedRoutePhoto.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedRoutePhoto(
      id: serializer.fromJson<String>(json['id']),
      routeId: serializer.fromJson<String>(json['routeId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routeId': serializer.toJson<String>(routeId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CachedRoutePhoto copyWith({
    String? id,
    String? routeId,
    String? payloadJson,
    DateTime? updatedAt,
  }) => CachedRoutePhoto(
    id: id ?? this.id,
    routeId: routeId ?? this.routeId,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CachedRoutePhoto copyWithCompanion(CachedRoutePhotosCompanion data) {
    return CachedRoutePhoto(
      id: data.id.present ? data.id.value : this.id,
      routeId: data.routeId.present ? data.routeId.value : this.routeId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedRoutePhoto(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, routeId, payloadJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedRoutePhoto &&
          other.id == this.id &&
          other.routeId == this.routeId &&
          other.payloadJson == this.payloadJson &&
          other.updatedAt == this.updatedAt);
}

class CachedRoutePhotosCompanion extends UpdateCompanion<CachedRoutePhoto> {
  final Value<String> id;
  final Value<String> routeId;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CachedRoutePhotosCompanion({
    this.id = const Value.absent(),
    this.routeId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedRoutePhotosCompanion.insert({
    required String id,
    required String routeId,
    required String payloadJson,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       routeId = Value(routeId),
       payloadJson = Value(payloadJson);
  static Insertable<CachedRoutePhoto> custom({
    Expression<String>? id,
    Expression<String>? routeId,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routeId != null) 'route_id': routeId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedRoutePhotosCompanion copyWith({
    Value<String>? id,
    Value<String>? routeId,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CachedRoutePhotosCompanion(
      id: id ?? this.id,
      routeId: routeId ?? this.routeId,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routeId.present) {
      map['route_id'] = Variable<String>(routeId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedRoutePhotosCompanion(')
          ..write('id: $id, ')
          ..write('routeId: $routeId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedStatsSnapshotsTable extends CachedStatsSnapshots
    with TableInfo<$CachedStatsSnapshotsTable, CachedStatsSnapshot> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedStatsSnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    cacheKey,
    scope,
    year,
    payloadJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_stats_snapshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedStatsSnapshot> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  CachedStatsSnapshot map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedStatsSnapshot(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CachedStatsSnapshotsTable createAlias(String alias) {
    return $CachedStatsSnapshotsTable(attachedDatabase, alias);
  }
}

class CachedStatsSnapshot extends DataClass
    implements Insertable<CachedStatsSnapshot> {
  final String cacheKey;
  final String scope;
  final int? year;
  final String payloadJson;
  final DateTime updatedAt;
  const CachedStatsSnapshot({
    required this.cacheKey,
    required this.scope,
    this.year,
    required this.payloadJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['scope'] = Variable<String>(scope);
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CachedStatsSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return CachedStatsSnapshotsCompanion(
      cacheKey: Value(cacheKey),
      scope: Value(scope),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      payloadJson: Value(payloadJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory CachedStatsSnapshot.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedStatsSnapshot(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      scope: serializer.fromJson<String>(json['scope']),
      year: serializer.fromJson<int?>(json['year']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'scope': serializer.toJson<String>(scope),
      'year': serializer.toJson<int?>(year),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CachedStatsSnapshot copyWith({
    String? cacheKey,
    String? scope,
    Value<int?> year = const Value.absent(),
    String? payloadJson,
    DateTime? updatedAt,
  }) => CachedStatsSnapshot(
    cacheKey: cacheKey ?? this.cacheKey,
    scope: scope ?? this.scope,
    year: year.present ? year.value : this.year,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CachedStatsSnapshot copyWithCompanion(CachedStatsSnapshotsCompanion data) {
    return CachedStatsSnapshot(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      scope: data.scope.present ? data.scope.value : this.scope,
      year: data.year.present ? data.year.value : this.year,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedStatsSnapshot(')
          ..write('cacheKey: $cacheKey, ')
          ..write('scope: $scope, ')
          ..write('year: $year, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(cacheKey, scope, year, payloadJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedStatsSnapshot &&
          other.cacheKey == this.cacheKey &&
          other.scope == this.scope &&
          other.year == this.year &&
          other.payloadJson == this.payloadJson &&
          other.updatedAt == this.updatedAt);
}

class CachedStatsSnapshotsCompanion
    extends UpdateCompanion<CachedStatsSnapshot> {
  final Value<String> cacheKey;
  final Value<String> scope;
  final Value<int?> year;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CachedStatsSnapshotsCompanion({
    this.cacheKey = const Value.absent(),
    this.scope = const Value.absent(),
    this.year = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedStatsSnapshotsCompanion.insert({
    required String cacheKey,
    required String scope,
    this.year = const Value.absent(),
    required String payloadJson,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       scope = Value(scope),
       payloadJson = Value(payloadJson);
  static Insertable<CachedStatsSnapshot> custom({
    Expression<String>? cacheKey,
    Expression<String>? scope,
    Expression<int>? year,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (scope != null) 'scope': scope,
      if (year != null) 'year': year,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedStatsSnapshotsCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? scope,
    Value<int?>? year,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CachedStatsSnapshotsCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      scope: scope ?? this.scope,
      year: year ?? this.year,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedStatsSnapshotsCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('scope: $scope, ')
          ..write('year: $year, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CachedRoutesTable cachedRoutes = $CachedRoutesTable(this);
  late final $RoutePlacesTable routePlaces = $RoutePlacesTable(this);
  late final $OfflinePacksTable offlinePacks = $OfflinePacksTable(this);
  late final $CachedMapConfigTable cachedMapConfig = $CachedMapConfigTable(
    this,
  );
  late final $RecordedSessionsTable recordedSessions = $RecordedSessionsTable(
    this,
  );
  late final $RecordedPointsTable recordedPoints = $RecordedPointsTable(this);
  late final $PendingRouteUploadsTable pendingRouteUploads =
      $PendingRouteUploadsTable(this);
  late final $PendingPhotoUploadsTable pendingPhotoUploads =
      $PendingPhotoUploadsTable(this);
  late final $CachedRoutePhotosTable cachedRoutePhotos =
      $CachedRoutePhotosTable(this);
  late final $CachedStatsSnapshotsTable cachedStatsSnapshots =
      $CachedStatsSnapshotsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    cachedRoutes,
    routePlaces,
    offlinePacks,
    cachedMapConfig,
    recordedSessions,
    recordedPoints,
    pendingRouteUploads,
    pendingPhotoUploads,
    cachedRoutePhotos,
    cachedStatsSnapshots,
  ];
}

typedef $$CachedRoutesTableCreateCompanionBuilder =
    CachedRoutesCompanion Function({
      required String id,
      required String name,
      required double distanceKm,
      Value<double?> ascentM,
      required String createdAt,
      Value<String?> tripDate,
      Value<String> tagsJson,
      Value<bool> plannedForPrint,
      Value<bool> excludeFromStats,
      Value<int> printCount,
      Value<String?> thumbnailPath,
      Value<String> accessRole,
      Value<String> ownerUsername,
      Value<String> ownerDisplayName,
      Value<int> sharedWithCount,
      Value<int> photoCount,
      Value<bool> isOfflineReady,
      Value<String?> geometryJson,
      Value<String?> elevationProfileJson,
      Value<DateTime> syncedAt,
      Value<int> rowid,
    });
typedef $$CachedRoutesTableUpdateCompanionBuilder =
    CachedRoutesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<double> distanceKm,
      Value<double?> ascentM,
      Value<String> createdAt,
      Value<String?> tripDate,
      Value<String> tagsJson,
      Value<bool> plannedForPrint,
      Value<bool> excludeFromStats,
      Value<int> printCount,
      Value<String?> thumbnailPath,
      Value<String> accessRole,
      Value<String> ownerUsername,
      Value<String> ownerDisplayName,
      Value<int> sharedWithCount,
      Value<int> photoCount,
      Value<bool> isOfflineReady,
      Value<String?> geometryJson,
      Value<String?> elevationProfileJson,
      Value<DateTime> syncedAt,
      Value<int> rowid,
    });

class $$CachedRoutesTableFilterComposer
    extends Composer<_$AppDatabase, $CachedRoutesTable> {
  $$CachedRoutesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tripDate => $composableBuilder(
    column: $table.tripDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get plannedForPrint => $composableBuilder(
    column: $table.plannedForPrint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get printCount => $composableBuilder(
    column: $table.printCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accessRole => $composableBuilder(
    column: $table.accessRole,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUsername => $composableBuilder(
    column: $table.ownerUsername,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerDisplayName => $composableBuilder(
    column: $table.ownerDisplayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sharedWithCount => $composableBuilder(
    column: $table.sharedWithCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOfflineReady => $composableBuilder(
    column: $table.isOfflineReady,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get geometryJson => $composableBuilder(
    column: $table.geometryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get elevationProfileJson => $composableBuilder(
    column: $table.elevationProfileJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedRoutesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedRoutesTable> {
  $$CachedRoutesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tripDate => $composableBuilder(
    column: $table.tripDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagsJson => $composableBuilder(
    column: $table.tagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get plannedForPrint => $composableBuilder(
    column: $table.plannedForPrint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get printCount => $composableBuilder(
    column: $table.printCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accessRole => $composableBuilder(
    column: $table.accessRole,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUsername => $composableBuilder(
    column: $table.ownerUsername,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerDisplayName => $composableBuilder(
    column: $table.ownerDisplayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sharedWithCount => $composableBuilder(
    column: $table.sharedWithCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOfflineReady => $composableBuilder(
    column: $table.isOfflineReady,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get geometryJson => $composableBuilder(
    column: $table.geometryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get elevationProfileJson => $composableBuilder(
    column: $table.elevationProfileJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
    column: $table.syncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedRoutesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedRoutesTable> {
  $$CachedRoutesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => column,
  );

  GeneratedColumn<double> get ascentM =>
      $composableBuilder(column: $table.ascentM, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get tripDate =>
      $composableBuilder(column: $table.tripDate, builder: (column) => column);

  GeneratedColumn<String> get tagsJson =>
      $composableBuilder(column: $table.tagsJson, builder: (column) => column);

  GeneratedColumn<bool> get plannedForPrint => $composableBuilder(
    column: $table.plannedForPrint,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => column,
  );

  GeneratedColumn<int> get printCount => $composableBuilder(
    column: $table.printCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get thumbnailPath => $composableBuilder(
    column: $table.thumbnailPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get accessRole => $composableBuilder(
    column: $table.accessRole,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ownerUsername => $composableBuilder(
    column: $table.ownerUsername,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ownerDisplayName => $composableBuilder(
    column: $table.ownerDisplayName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sharedWithCount => $composableBuilder(
    column: $table.sharedWithCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isOfflineReady => $composableBuilder(
    column: $table.isOfflineReady,
    builder: (column) => column,
  );

  GeneratedColumn<String> get geometryJson => $composableBuilder(
    column: $table.geometryJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get elevationProfileJson => $composableBuilder(
    column: $table.elevationProfileJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$CachedRoutesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedRoutesTable,
          CachedRoute,
          $$CachedRoutesTableFilterComposer,
          $$CachedRoutesTableOrderingComposer,
          $$CachedRoutesTableAnnotationComposer,
          $$CachedRoutesTableCreateCompanionBuilder,
          $$CachedRoutesTableUpdateCompanionBuilder,
          (
            CachedRoute,
            BaseReferences<_$AppDatabase, $CachedRoutesTable, CachedRoute>,
          ),
          CachedRoute,
          PrefetchHooks Function()
        > {
  $$CachedRoutesTableTableManager(_$AppDatabase db, $CachedRoutesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedRoutesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedRoutesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedRoutesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> distanceKm = const Value.absent(),
                Value<double?> ascentM = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String?> tripDate = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<bool> plannedForPrint = const Value.absent(),
                Value<bool> excludeFromStats = const Value.absent(),
                Value<int> printCount = const Value.absent(),
                Value<String?> thumbnailPath = const Value.absent(),
                Value<String> accessRole = const Value.absent(),
                Value<String> ownerUsername = const Value.absent(),
                Value<String> ownerDisplayName = const Value.absent(),
                Value<int> sharedWithCount = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                Value<bool> isOfflineReady = const Value.absent(),
                Value<String?> geometryJson = const Value.absent(),
                Value<String?> elevationProfileJson = const Value.absent(),
                Value<DateTime> syncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedRoutesCompanion(
                id: id,
                name: name,
                distanceKm: distanceKm,
                ascentM: ascentM,
                createdAt: createdAt,
                tripDate: tripDate,
                tagsJson: tagsJson,
                plannedForPrint: plannedForPrint,
                excludeFromStats: excludeFromStats,
                printCount: printCount,
                thumbnailPath: thumbnailPath,
                accessRole: accessRole,
                ownerUsername: ownerUsername,
                ownerDisplayName: ownerDisplayName,
                sharedWithCount: sharedWithCount,
                photoCount: photoCount,
                isOfflineReady: isOfflineReady,
                geometryJson: geometryJson,
                elevationProfileJson: elevationProfileJson,
                syncedAt: syncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required double distanceKm,
                Value<double?> ascentM = const Value.absent(),
                required String createdAt,
                Value<String?> tripDate = const Value.absent(),
                Value<String> tagsJson = const Value.absent(),
                Value<bool> plannedForPrint = const Value.absent(),
                Value<bool> excludeFromStats = const Value.absent(),
                Value<int> printCount = const Value.absent(),
                Value<String?> thumbnailPath = const Value.absent(),
                Value<String> accessRole = const Value.absent(),
                Value<String> ownerUsername = const Value.absent(),
                Value<String> ownerDisplayName = const Value.absent(),
                Value<int> sharedWithCount = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                Value<bool> isOfflineReady = const Value.absent(),
                Value<String?> geometryJson = const Value.absent(),
                Value<String?> elevationProfileJson = const Value.absent(),
                Value<DateTime> syncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedRoutesCompanion.insert(
                id: id,
                name: name,
                distanceKm: distanceKm,
                ascentM: ascentM,
                createdAt: createdAt,
                tripDate: tripDate,
                tagsJson: tagsJson,
                plannedForPrint: plannedForPrint,
                excludeFromStats: excludeFromStats,
                printCount: printCount,
                thumbnailPath: thumbnailPath,
                accessRole: accessRole,
                ownerUsername: ownerUsername,
                ownerDisplayName: ownerDisplayName,
                sharedWithCount: sharedWithCount,
                photoCount: photoCount,
                isOfflineReady: isOfflineReady,
                geometryJson: geometryJson,
                elevationProfileJson: elevationProfileJson,
                syncedAt: syncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedRoutesTable, CachedRoute>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedRoutesTable,
                    CachedRoute
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedRoutesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedRoutesTable,
      CachedRoute,
      $$CachedRoutesTableFilterComposer,
      $$CachedRoutesTableOrderingComposer,
      $$CachedRoutesTableAnnotationComposer,
      $$CachedRoutesTableCreateCompanionBuilder,
      $$CachedRoutesTableUpdateCompanionBuilder,
      (
        CachedRoute,
        BaseReferences<_$AppDatabase, $CachedRoutesTable, CachedRoute>,
      ),
      CachedRoute,
      PrefetchHooks Function()
    >;
typedef $$RoutePlacesTableCreateCompanionBuilder =
    RoutePlacesCompanion Function({
      required String routeId,
      required String placeId,
      required String name,
      required String kind,
      Value<int?> elevationM,
      required double lon,
      required double lat,
      required double routeDistanceM,
      Value<int> priorityRank,
      Value<int> rowid,
    });
typedef $$RoutePlacesTableUpdateCompanionBuilder =
    RoutePlacesCompanion Function({
      Value<String> routeId,
      Value<String> placeId,
      Value<String> name,
      Value<String> kind,
      Value<int?> elevationM,
      Value<double> lon,
      Value<double> lat,
      Value<double> routeDistanceM,
      Value<int> priorityRank,
      Value<int> rowid,
    });

class $$RoutePlacesTableFilterComposer
    extends Composer<_$AppDatabase, $RoutePlacesTable> {
  $$RoutePlacesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get elevationM => $composableBuilder(
    column: $table.elevationM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get routeDistanceM => $composableBuilder(
    column: $table.routeDistanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priorityRank => $composableBuilder(
    column: $table.priorityRank,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RoutePlacesTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutePlacesTable> {
  $$RoutePlacesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get elevationM => $composableBuilder(
    column: $table.elevationM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get routeDistanceM => $composableBuilder(
    column: $table.routeDistanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priorityRank => $composableBuilder(
    column: $table.priorityRank,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutePlacesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutePlacesTable> {
  $$RoutePlacesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get routeId =>
      $composableBuilder(column: $table.routeId, builder: (column) => column);

  GeneratedColumn<String> get placeId =>
      $composableBuilder(column: $table.placeId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get elevationM => $composableBuilder(
    column: $table.elevationM,
    builder: (column) => column,
  );

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get routeDistanceM => $composableBuilder(
    column: $table.routeDistanceM,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priorityRank => $composableBuilder(
    column: $table.priorityRank,
    builder: (column) => column,
  );
}

class $$RoutePlacesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutePlacesTable,
          RoutePlace,
          $$RoutePlacesTableFilterComposer,
          $$RoutePlacesTableOrderingComposer,
          $$RoutePlacesTableAnnotationComposer,
          $$RoutePlacesTableCreateCompanionBuilder,
          $$RoutePlacesTableUpdateCompanionBuilder,
          (
            RoutePlace,
            BaseReferences<_$AppDatabase, $RoutePlacesTable, RoutePlace>,
          ),
          RoutePlace,
          PrefetchHooks Function()
        > {
  $$RoutePlacesTableTableManager(_$AppDatabase db, $RoutePlacesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutePlacesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutePlacesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutePlacesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> routeId = const Value.absent(),
                Value<String> placeId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int?> elevationM = const Value.absent(),
                Value<double> lon = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> routeDistanceM = const Value.absent(),
                Value<int> priorityRank = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutePlacesCompanion(
                routeId: routeId,
                placeId: placeId,
                name: name,
                kind: kind,
                elevationM: elevationM,
                lon: lon,
                lat: lat,
                routeDistanceM: routeDistanceM,
                priorityRank: priorityRank,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String routeId,
                required String placeId,
                required String name,
                required String kind,
                Value<int?> elevationM = const Value.absent(),
                required double lon,
                required double lat,
                required double routeDistanceM,
                Value<int> priorityRank = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutePlacesCompanion.insert(
                routeId: routeId,
                placeId: placeId,
                name: name,
                kind: kind,
                elevationM: elevationM,
                lon: lon,
                lat: lat,
                routeDistanceM: routeDistanceM,
                priorityRank: priorityRank,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutePlacesTable, RoutePlace>(table),
                  BaseReferences<_$AppDatabase, $RoutePlacesTable, RoutePlace>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RoutePlacesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutePlacesTable,
      RoutePlace,
      $$RoutePlacesTableFilterComposer,
      $$RoutePlacesTableOrderingComposer,
      $$RoutePlacesTableAnnotationComposer,
      $$RoutePlacesTableCreateCompanionBuilder,
      $$RoutePlacesTableUpdateCompanionBuilder,
      (
        RoutePlace,
        BaseReferences<_$AppDatabase, $RoutePlacesTable, RoutePlace>,
      ),
      RoutePlace,
      PrefetchHooks Function()
    >;
typedef $$OfflinePacksTableCreateCompanionBuilder =
    OfflinePacksCompanion Function({
      required String id,
      Value<String?> routeId,
      required String name,
      required String basemapId,
      Value<String> basemapName,
      Value<String> status,
      Value<int> sizeBytes,
      Value<int> minZoom,
      Value<int> maxZoom,
      Value<int> tileCount,
      Value<String> regionIdsJson,
      required String boundsJson,
      Value<DateTime?> downloadedAt,
      Value<String?> errorMessage,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$OfflinePacksTableUpdateCompanionBuilder =
    OfflinePacksCompanion Function({
      Value<String> id,
      Value<String?> routeId,
      Value<String> name,
      Value<String> basemapId,
      Value<String> basemapName,
      Value<String> status,
      Value<int> sizeBytes,
      Value<int> minZoom,
      Value<int> maxZoom,
      Value<int> tileCount,
      Value<String> regionIdsJson,
      Value<String> boundsJson,
      Value<DateTime?> downloadedAt,
      Value<String?> errorMessage,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$OfflinePacksTableFilterComposer
    extends Composer<_$AppDatabase, $OfflinePacksTable> {
  $$OfflinePacksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get basemapId => $composableBuilder(
    column: $table.basemapId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get basemapName => $composableBuilder(
    column: $table.basemapName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minZoom => $composableBuilder(
    column: $table.minZoom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxZoom => $composableBuilder(
    column: $table.maxZoom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tileCount => $composableBuilder(
    column: $table.tileCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get regionIdsJson => $composableBuilder(
    column: $table.regionIdsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get boundsJson => $composableBuilder(
    column: $table.boundsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OfflinePacksTableOrderingComposer
    extends Composer<_$AppDatabase, $OfflinePacksTable> {
  $$OfflinePacksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get basemapId => $composableBuilder(
    column: $table.basemapId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get basemapName => $composableBuilder(
    column: $table.basemapName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minZoom => $composableBuilder(
    column: $table.minZoom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxZoom => $composableBuilder(
    column: $table.maxZoom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tileCount => $composableBuilder(
    column: $table.tileCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get regionIdsJson => $composableBuilder(
    column: $table.regionIdsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get boundsJson => $composableBuilder(
    column: $table.boundsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OfflinePacksTableAnnotationComposer
    extends Composer<_$AppDatabase, $OfflinePacksTable> {
  $$OfflinePacksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get routeId =>
      $composableBuilder(column: $table.routeId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get basemapId =>
      $composableBuilder(column: $table.basemapId, builder: (column) => column);

  GeneratedColumn<String> get basemapName => $composableBuilder(
    column: $table.basemapName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<int> get minZoom =>
      $composableBuilder(column: $table.minZoom, builder: (column) => column);

  GeneratedColumn<int> get maxZoom =>
      $composableBuilder(column: $table.maxZoom, builder: (column) => column);

  GeneratedColumn<int> get tileCount =>
      $composableBuilder(column: $table.tileCount, builder: (column) => column);

  GeneratedColumn<String> get regionIdsJson => $composableBuilder(
    column: $table.regionIdsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get boundsJson => $composableBuilder(
    column: $table.boundsJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$OfflinePacksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OfflinePacksTable,
          OfflinePack,
          $$OfflinePacksTableFilterComposer,
          $$OfflinePacksTableOrderingComposer,
          $$OfflinePacksTableAnnotationComposer,
          $$OfflinePacksTableCreateCompanionBuilder,
          $$OfflinePacksTableUpdateCompanionBuilder,
          (
            OfflinePack,
            BaseReferences<_$AppDatabase, $OfflinePacksTable, OfflinePack>,
          ),
          OfflinePack,
          PrefetchHooks Function()
        > {
  $$OfflinePacksTableTableManager(_$AppDatabase db, $OfflinePacksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OfflinePacksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OfflinePacksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OfflinePacksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> routeId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> basemapId = const Value.absent(),
                Value<String> basemapName = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> minZoom = const Value.absent(),
                Value<int> maxZoom = const Value.absent(),
                Value<int> tileCount = const Value.absent(),
                Value<String> regionIdsJson = const Value.absent(),
                Value<String> boundsJson = const Value.absent(),
                Value<DateTime?> downloadedAt = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflinePacksCompanion(
                id: id,
                routeId: routeId,
                name: name,
                basemapId: basemapId,
                basemapName: basemapName,
                status: status,
                sizeBytes: sizeBytes,
                minZoom: minZoom,
                maxZoom: maxZoom,
                tileCount: tileCount,
                regionIdsJson: regionIdsJson,
                boundsJson: boundsJson,
                downloadedAt: downloadedAt,
                errorMessage: errorMessage,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> routeId = const Value.absent(),
                required String name,
                required String basemapId,
                Value<String> basemapName = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> minZoom = const Value.absent(),
                Value<int> maxZoom = const Value.absent(),
                Value<int> tileCount = const Value.absent(),
                Value<String> regionIdsJson = const Value.absent(),
                required String boundsJson,
                Value<DateTime?> downloadedAt = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OfflinePacksCompanion.insert(
                id: id,
                routeId: routeId,
                name: name,
                basemapId: basemapId,
                basemapName: basemapName,
                status: status,
                sizeBytes: sizeBytes,
                minZoom: minZoom,
                maxZoom: maxZoom,
                tileCount: tileCount,
                regionIdsJson: regionIdsJson,
                boundsJson: boundsJson,
                downloadedAt: downloadedAt,
                errorMessage: errorMessage,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OfflinePacksTable, OfflinePack>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OfflinePacksTable,
                    OfflinePack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OfflinePacksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OfflinePacksTable,
      OfflinePack,
      $$OfflinePacksTableFilterComposer,
      $$OfflinePacksTableOrderingComposer,
      $$OfflinePacksTableAnnotationComposer,
      $$OfflinePacksTableCreateCompanionBuilder,
      $$OfflinePacksTableUpdateCompanionBuilder,
      (
        OfflinePack,
        BaseReferences<_$AppDatabase, $OfflinePacksTable, OfflinePack>,
      ),
      OfflinePack,
      PrefetchHooks Function()
    >;
typedef $$CachedMapConfigTableCreateCompanionBuilder =
    CachedMapConfigCompanion Function({
      Value<int> id,
      required String payloadJson,
      Value<DateTime> updatedAt,
    });
typedef $$CachedMapConfigTableUpdateCompanionBuilder =
    CachedMapConfigCompanion Function({
      Value<int> id,
      Value<String> payloadJson,
      Value<DateTime> updatedAt,
    });

class $$CachedMapConfigTableFilterComposer
    extends Composer<_$AppDatabase, $CachedMapConfigTable> {
  $$CachedMapConfigTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedMapConfigTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedMapConfigTable> {
  $$CachedMapConfigTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedMapConfigTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedMapConfigTable> {
  $$CachedMapConfigTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CachedMapConfigTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedMapConfigTable,
          CachedMapConfigData,
          $$CachedMapConfigTableFilterComposer,
          $$CachedMapConfigTableOrderingComposer,
          $$CachedMapConfigTableAnnotationComposer,
          $$CachedMapConfigTableCreateCompanionBuilder,
          $$CachedMapConfigTableUpdateCompanionBuilder,
          (
            CachedMapConfigData,
            BaseReferences<
              _$AppDatabase,
              $CachedMapConfigTable,
              CachedMapConfigData
            >,
          ),
          CachedMapConfigData,
          PrefetchHooks Function()
        > {
  $$CachedMapConfigTableTableManager(
    _$AppDatabase db,
    $CachedMapConfigTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedMapConfigTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedMapConfigTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedMapConfigTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => CachedMapConfigCompanion(
                id: id,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String payloadJson,
                Value<DateTime> updatedAt = const Value.absent(),
              }) => CachedMapConfigCompanion.insert(
                id: id,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedMapConfigTable, CachedMapConfigData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedMapConfigTable,
                    CachedMapConfigData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMapConfigTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedMapConfigTable,
      CachedMapConfigData,
      $$CachedMapConfigTableFilterComposer,
      $$CachedMapConfigTableOrderingComposer,
      $$CachedMapConfigTableAnnotationComposer,
      $$CachedMapConfigTableCreateCompanionBuilder,
      $$CachedMapConfigTableUpdateCompanionBuilder,
      (
        CachedMapConfigData,
        BaseReferences<
          _$AppDatabase,
          $CachedMapConfigTable,
          CachedMapConfigData
        >,
      ),
      CachedMapConfigData,
      PrefetchHooks Function()
    >;
typedef $$RecordedSessionsTableCreateCompanionBuilder =
    RecordedSessionsCompanion Function({
      required String id,
      Value<String> status,
      Value<String> preset,
      required DateTime startedAt,
      Value<DateTime> updatedAt,
      Value<int> elapsedSec,
      Value<double> distanceM,
      Value<double> ascentM,
      Value<int> pointCount,
      Value<int> rowid,
    });
typedef $$RecordedSessionsTableUpdateCompanionBuilder =
    RecordedSessionsCompanion Function({
      Value<String> id,
      Value<String> status,
      Value<String> preset,
      Value<DateTime> startedAt,
      Value<DateTime> updatedAt,
      Value<int> elapsedSec,
      Value<double> distanceM,
      Value<double> ascentM,
      Value<int> pointCount,
      Value<int> rowid,
    });

class $$RecordedSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordedSessionsTable> {
  $$RecordedSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get preset => $composableBuilder(
    column: $table.preset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get elapsedSec => $composableBuilder(
    column: $table.elapsedSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordedSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordedSessionsTable> {
  $$RecordedSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get preset => $composableBuilder(
    column: $table.preset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get elapsedSec => $composableBuilder(
    column: $table.elapsedSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordedSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordedSessionsTable> {
  $$RecordedSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get preset =>
      $composableBuilder(column: $table.preset, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get elapsedSec => $composableBuilder(
    column: $table.elapsedSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<double> get ascentM =>
      $composableBuilder(column: $table.ascentM, builder: (column) => column);

  GeneratedColumn<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => column,
  );
}

class $$RecordedSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordedSessionsTable,
          RecordedSession,
          $$RecordedSessionsTableFilterComposer,
          $$RecordedSessionsTableOrderingComposer,
          $$RecordedSessionsTableAnnotationComposer,
          $$RecordedSessionsTableCreateCompanionBuilder,
          $$RecordedSessionsTableUpdateCompanionBuilder,
          (
            RecordedSession,
            BaseReferences<
              _$AppDatabase,
              $RecordedSessionsTable,
              RecordedSession
            >,
          ),
          RecordedSession,
          PrefetchHooks Function()
        > {
  $$RecordedSessionsTableTableManager(
    _$AppDatabase db,
    $RecordedSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordedSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordedSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordedSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> preset = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> elapsedSec = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<double> ascentM = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedSessionsCompanion(
                id: id,
                status: status,
                preset: preset,
                startedAt: startedAt,
                updatedAt: updatedAt,
                elapsedSec: elapsedSec,
                distanceM: distanceM,
                ascentM: ascentM,
                pointCount: pointCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> status = const Value.absent(),
                Value<String> preset = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> elapsedSec = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<double> ascentM = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedSessionsCompanion.insert(
                id: id,
                status: status,
                preset: preset,
                startedAt: startedAt,
                updatedAt: updatedAt,
                elapsedSec: elapsedSec,
                distanceM: distanceM,
                ascentM: ascentM,
                pointCount: pointCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordedSessionsTable, RecordedSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecordedSessionsTable,
                    RecordedSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordedSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordedSessionsTable,
      RecordedSession,
      $$RecordedSessionsTableFilterComposer,
      $$RecordedSessionsTableOrderingComposer,
      $$RecordedSessionsTableAnnotationComposer,
      $$RecordedSessionsTableCreateCompanionBuilder,
      $$RecordedSessionsTableUpdateCompanionBuilder,
      (
        RecordedSession,
        BaseReferences<_$AppDatabase, $RecordedSessionsTable, RecordedSession>,
      ),
      RecordedSession,
      PrefetchHooks Function()
    >;
typedef $$RecordedPointsTableCreateCompanionBuilder =
    RecordedPointsCompanion Function({
      required String sessionId,
      required int seq,
      required double lat,
      required double lon,
      Value<double?> ele,
      Value<double?> accuracyM,
      required int timestampSec,
      Value<int> rowid,
    });
typedef $$RecordedPointsTableUpdateCompanionBuilder =
    RecordedPointsCompanion Function({
      Value<String> sessionId,
      Value<int> seq,
      Value<double> lat,
      Value<double> lon,
      Value<double?> ele,
      Value<double?> accuracyM,
      Value<int> timestampSec,
      Value<int> rowid,
    });

class $$RecordedPointsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordedPointsTable> {
  $$RecordedPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ele => $composableBuilder(
    column: $table.ele,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampSec => $composableBuilder(
    column: $table.timestampSec,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordedPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordedPointsTable> {
  $$RecordedPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ele => $composableBuilder(
    column: $table.ele,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampSec => $composableBuilder(
    column: $table.timestampSec,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordedPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordedPointsTable> {
  $$RecordedPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get ele =>
      $composableBuilder(column: $table.ele, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<int> get timestampSec => $composableBuilder(
    column: $table.timestampSec,
    builder: (column) => column,
  );
}

class $$RecordedPointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordedPointsTable,
          RecordedPoint,
          $$RecordedPointsTableFilterComposer,
          $$RecordedPointsTableOrderingComposer,
          $$RecordedPointsTableAnnotationComposer,
          $$RecordedPointsTableCreateCompanionBuilder,
          $$RecordedPointsTableUpdateCompanionBuilder,
          (
            RecordedPoint,
            BaseReferences<_$AppDatabase, $RecordedPointsTable, RecordedPoint>,
          ),
          RecordedPoint,
          PrefetchHooks Function()
        > {
  $$RecordedPointsTableTableManager(
    _$AppDatabase db,
    $RecordedPointsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordedPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordedPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordedPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lon = const Value.absent(),
                Value<double?> ele = const Value.absent(),
                Value<double?> accuracyM = const Value.absent(),
                Value<int> timestampSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordedPointsCompanion(
                sessionId: sessionId,
                seq: seq,
                lat: lat,
                lon: lon,
                ele: ele,
                accuracyM: accuracyM,
                timestampSec: timestampSec,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required int seq,
                required double lat,
                required double lon,
                Value<double?> ele = const Value.absent(),
                Value<double?> accuracyM = const Value.absent(),
                required int timestampSec,
                Value<int> rowid = const Value.absent(),
              }) => RecordedPointsCompanion.insert(
                sessionId: sessionId,
                seq: seq,
                lat: lat,
                lon: lon,
                ele: ele,
                accuracyM: accuracyM,
                timestampSec: timestampSec,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordedPointsTable, RecordedPoint>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecordedPointsTable,
                    RecordedPoint
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordedPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordedPointsTable,
      RecordedPoint,
      $$RecordedPointsTableFilterComposer,
      $$RecordedPointsTableOrderingComposer,
      $$RecordedPointsTableAnnotationComposer,
      $$RecordedPointsTableCreateCompanionBuilder,
      $$RecordedPointsTableUpdateCompanionBuilder,
      (
        RecordedPoint,
        BaseReferences<_$AppDatabase, $RecordedPointsTable, RecordedPoint>,
      ),
      RecordedPoint,
      PrefetchHooks Function()
    >;
typedef $$PendingRouteUploadsTableCreateCompanionBuilder =
    PendingRouteUploadsCompanion Function({
      required String id,
      Value<String?> sessionId,
      required String name,
      required double distanceKm,
      required String payloadJson,
      Value<bool> excludeFromStats,
      Value<String> status,
      Value<int> attempts,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });
typedef $$PendingRouteUploadsTableUpdateCompanionBuilder =
    PendingRouteUploadsCompanion Function({
      Value<String> id,
      Value<String?> sessionId,
      Value<String> name,
      Value<double> distanceKm,
      Value<String> payloadJson,
      Value<bool> excludeFromStats,
      Value<String> status,
      Value<int> attempts,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$PendingRouteUploadsTableFilterComposer
    extends Composer<_$AppDatabase, $PendingRouteUploadsTable> {
  $$PendingRouteUploadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingRouteUploadsTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingRouteUploadsTable> {
  $$PendingRouteUploadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingRouteUploadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingRouteUploadsTable> {
  $$PendingRouteUploadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get distanceKm => $composableBuilder(
    column: $table.distanceKm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get excludeFromStats => $composableBuilder(
    column: $table.excludeFromStats,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PendingRouteUploadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingRouteUploadsTable,
          PendingRouteUpload,
          $$PendingRouteUploadsTableFilterComposer,
          $$PendingRouteUploadsTableOrderingComposer,
          $$PendingRouteUploadsTableAnnotationComposer,
          $$PendingRouteUploadsTableCreateCompanionBuilder,
          $$PendingRouteUploadsTableUpdateCompanionBuilder,
          (
            PendingRouteUpload,
            BaseReferences<
              _$AppDatabase,
              $PendingRouteUploadsTable,
              PendingRouteUpload
            >,
          ),
          PendingRouteUpload,
          PrefetchHooks Function()
        > {
  $$PendingRouteUploadsTableTableManager(
    _$AppDatabase db,
    $PendingRouteUploadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingRouteUploadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingRouteUploadsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PendingRouteUploadsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> sessionId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> distanceKm = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<bool> excludeFromStats = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingRouteUploadsCompanion(
                id: id,
                sessionId: sessionId,
                name: name,
                distanceKm: distanceKm,
                payloadJson: payloadJson,
                excludeFromStats: excludeFromStats,
                status: status,
                attempts: attempts,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> sessionId = const Value.absent(),
                required String name,
                required double distanceKm,
                required String payloadJson,
                Value<bool> excludeFromStats = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingRouteUploadsCompanion.insert(
                id: id,
                sessionId: sessionId,
                name: name,
                distanceKm: distanceKm,
                payloadJson: payloadJson,
                excludeFromStats: excludeFromStats,
                status: status,
                attempts: attempts,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingRouteUploadsTable, PendingRouteUpload>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingRouteUploadsTable,
                    PendingRouteUpload
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingRouteUploadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingRouteUploadsTable,
      PendingRouteUpload,
      $$PendingRouteUploadsTableFilterComposer,
      $$PendingRouteUploadsTableOrderingComposer,
      $$PendingRouteUploadsTableAnnotationComposer,
      $$PendingRouteUploadsTableCreateCompanionBuilder,
      $$PendingRouteUploadsTableUpdateCompanionBuilder,
      (
        PendingRouteUpload,
        BaseReferences<
          _$AppDatabase,
          $PendingRouteUploadsTable,
          PendingRouteUpload
        >,
      ),
      PendingRouteUpload,
      PrefetchHooks Function()
    >;
typedef $$PendingPhotoUploadsTableCreateCompanionBuilder =
    PendingPhotoUploadsCompanion Function({
      required String id,
      required String localFilePath,
      required String originalFilename,
      Value<String?> routeId,
      Value<String?> localRecordingId,
      Value<double?> lon,
      Value<double?> lat,
      Value<int> tzOffsetMinutes,
      Value<String?> takenAt,
      Value<String> status,
      Value<int> attempts,
      Value<DateTime?> nextRetryAt,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });
typedef $$PendingPhotoUploadsTableUpdateCompanionBuilder =
    PendingPhotoUploadsCompanion Function({
      Value<String> id,
      Value<String> localFilePath,
      Value<String> originalFilename,
      Value<String?> routeId,
      Value<String?> localRecordingId,
      Value<double?> lon,
      Value<double?> lat,
      Value<int> tzOffsetMinutes,
      Value<String?> takenAt,
      Value<String> status,
      Value<int> attempts,
      Value<DateTime?> nextRetryAt,
      Value<String?> lastError,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$PendingPhotoUploadsTableFilterComposer
    extends Composer<_$AppDatabase, $PendingPhotoUploadsTable> {
  $$PendingPhotoUploadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localRecordingId => $composableBuilder(
    column: $table.localRecordingId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tzOffsetMinutes => $composableBuilder(
    column: $table.tzOffsetMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingPhotoUploadsTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingPhotoUploadsTable> {
  $$PendingPhotoUploadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localRecordingId => $composableBuilder(
    column: $table.localRecordingId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lon => $composableBuilder(
    column: $table.lon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tzOffsetMinutes => $composableBuilder(
    column: $table.tzOffsetMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingPhotoUploadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingPhotoUploadsTable> {
  $$PendingPhotoUploadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localFilePath => $composableBuilder(
    column: $table.localFilePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalFilename => $composableBuilder(
    column: $table.originalFilename,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routeId =>
      $composableBuilder(column: $table.routeId, builder: (column) => column);

  GeneratedColumn<String> get localRecordingId => $composableBuilder(
    column: $table.localRecordingId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<int> get tzOffsetMinutes => $composableBuilder(
    column: $table.tzOffsetMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get takenAt =>
      $composableBuilder(column: $table.takenAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get nextRetryAt => $composableBuilder(
    column: $table.nextRetryAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PendingPhotoUploadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingPhotoUploadsTable,
          PendingPhotoUpload,
          $$PendingPhotoUploadsTableFilterComposer,
          $$PendingPhotoUploadsTableOrderingComposer,
          $$PendingPhotoUploadsTableAnnotationComposer,
          $$PendingPhotoUploadsTableCreateCompanionBuilder,
          $$PendingPhotoUploadsTableUpdateCompanionBuilder,
          (
            PendingPhotoUpload,
            BaseReferences<
              _$AppDatabase,
              $PendingPhotoUploadsTable,
              PendingPhotoUpload
            >,
          ),
          PendingPhotoUpload,
          PrefetchHooks Function()
        > {
  $$PendingPhotoUploadsTableTableManager(
    _$AppDatabase db,
    $PendingPhotoUploadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingPhotoUploadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingPhotoUploadsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PendingPhotoUploadsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> localFilePath = const Value.absent(),
                Value<String> originalFilename = const Value.absent(),
                Value<String?> routeId = const Value.absent(),
                Value<String?> localRecordingId = const Value.absent(),
                Value<double?> lon = const Value.absent(),
                Value<double?> lat = const Value.absent(),
                Value<int> tzOffsetMinutes = const Value.absent(),
                Value<String?> takenAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextRetryAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingPhotoUploadsCompanion(
                id: id,
                localFilePath: localFilePath,
                originalFilename: originalFilename,
                routeId: routeId,
                localRecordingId: localRecordingId,
                lon: lon,
                lat: lat,
                tzOffsetMinutes: tzOffsetMinutes,
                takenAt: takenAt,
                status: status,
                attempts: attempts,
                nextRetryAt: nextRetryAt,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String localFilePath,
                required String originalFilename,
                Value<String?> routeId = const Value.absent(),
                Value<String?> localRecordingId = const Value.absent(),
                Value<double?> lon = const Value.absent(),
                Value<double?> lat = const Value.absent(),
                Value<int> tzOffsetMinutes = const Value.absent(),
                Value<String?> takenAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextRetryAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingPhotoUploadsCompanion.insert(
                id: id,
                localFilePath: localFilePath,
                originalFilename: originalFilename,
                routeId: routeId,
                localRecordingId: localRecordingId,
                lon: lon,
                lat: lat,
                tzOffsetMinutes: tzOffsetMinutes,
                takenAt: takenAt,
                status: status,
                attempts: attempts,
                nextRetryAt: nextRetryAt,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingPhotoUploadsTable, PendingPhotoUpload>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingPhotoUploadsTable,
                    PendingPhotoUpload
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingPhotoUploadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingPhotoUploadsTable,
      PendingPhotoUpload,
      $$PendingPhotoUploadsTableFilterComposer,
      $$PendingPhotoUploadsTableOrderingComposer,
      $$PendingPhotoUploadsTableAnnotationComposer,
      $$PendingPhotoUploadsTableCreateCompanionBuilder,
      $$PendingPhotoUploadsTableUpdateCompanionBuilder,
      (
        PendingPhotoUpload,
        BaseReferences<
          _$AppDatabase,
          $PendingPhotoUploadsTable,
          PendingPhotoUpload
        >,
      ),
      PendingPhotoUpload,
      PrefetchHooks Function()
    >;
typedef $$CachedRoutePhotosTableCreateCompanionBuilder =
    CachedRoutePhotosCompanion Function({
      required String id,
      required String routeId,
      required String payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$CachedRoutePhotosTableUpdateCompanionBuilder =
    CachedRoutePhotosCompanion Function({
      Value<String> id,
      Value<String> routeId,
      Value<String> payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$CachedRoutePhotosTableFilterComposer
    extends Composer<_$AppDatabase, $CachedRoutePhotosTable> {
  $$CachedRoutePhotosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedRoutePhotosTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedRoutePhotosTable> {
  $$CachedRoutePhotosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routeId => $composableBuilder(
    column: $table.routeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedRoutePhotosTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedRoutePhotosTable> {
  $$CachedRoutePhotosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get routeId =>
      $composableBuilder(column: $table.routeId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CachedRoutePhotosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedRoutePhotosTable,
          CachedRoutePhoto,
          $$CachedRoutePhotosTableFilterComposer,
          $$CachedRoutePhotosTableOrderingComposer,
          $$CachedRoutePhotosTableAnnotationComposer,
          $$CachedRoutePhotosTableCreateCompanionBuilder,
          $$CachedRoutePhotosTableUpdateCompanionBuilder,
          (
            CachedRoutePhoto,
            BaseReferences<
              _$AppDatabase,
              $CachedRoutePhotosTable,
              CachedRoutePhoto
            >,
          ),
          CachedRoutePhoto,
          PrefetchHooks Function()
        > {
  $$CachedRoutePhotosTableTableManager(
    _$AppDatabase db,
    $CachedRoutePhotosTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedRoutePhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedRoutePhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedRoutePhotosTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> routeId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedRoutePhotosCompanion(
                id: id,
                routeId: routeId,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String routeId,
                required String payloadJson,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedRoutePhotosCompanion.insert(
                id: id,
                routeId: routeId,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedRoutePhotosTable, CachedRoutePhoto>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedRoutePhotosTable,
                    CachedRoutePhoto
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedRoutePhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedRoutePhotosTable,
      CachedRoutePhoto,
      $$CachedRoutePhotosTableFilterComposer,
      $$CachedRoutePhotosTableOrderingComposer,
      $$CachedRoutePhotosTableAnnotationComposer,
      $$CachedRoutePhotosTableCreateCompanionBuilder,
      $$CachedRoutePhotosTableUpdateCompanionBuilder,
      (
        CachedRoutePhoto,
        BaseReferences<
          _$AppDatabase,
          $CachedRoutePhotosTable,
          CachedRoutePhoto
        >,
      ),
      CachedRoutePhoto,
      PrefetchHooks Function()
    >;
typedef $$CachedStatsSnapshotsTableCreateCompanionBuilder =
    CachedStatsSnapshotsCompanion Function({
      required String cacheKey,
      required String scope,
      Value<int?> year,
      required String payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$CachedStatsSnapshotsTableUpdateCompanionBuilder =
    CachedStatsSnapshotsCompanion Function({
      Value<String> cacheKey,
      Value<String> scope,
      Value<int?> year,
      Value<String> payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$CachedStatsSnapshotsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedStatsSnapshotsTable> {
  $$CachedStatsSnapshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedStatsSnapshotsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedStatsSnapshotsTable> {
  $$CachedStatsSnapshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedStatsSnapshotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedStatsSnapshotsTable> {
  $$CachedStatsSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CachedStatsSnapshotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedStatsSnapshotsTable,
          CachedStatsSnapshot,
          $$CachedStatsSnapshotsTableFilterComposer,
          $$CachedStatsSnapshotsTableOrderingComposer,
          $$CachedStatsSnapshotsTableAnnotationComposer,
          $$CachedStatsSnapshotsTableCreateCompanionBuilder,
          $$CachedStatsSnapshotsTableUpdateCompanionBuilder,
          (
            CachedStatsSnapshot,
            BaseReferences<
              _$AppDatabase,
              $CachedStatsSnapshotsTable,
              CachedStatsSnapshot
            >,
          ),
          CachedStatsSnapshot,
          PrefetchHooks Function()
        > {
  $$CachedStatsSnapshotsTableTableManager(
    _$AppDatabase db,
    $CachedStatsSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedStatsSnapshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedStatsSnapshotsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedStatsSnapshotsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedStatsSnapshotsCompanion(
                cacheKey: cacheKey,
                scope: scope,
                year: year,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String scope,
                Value<int?> year = const Value.absent(),
                required String payloadJson,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedStatsSnapshotsCompanion.insert(
                cacheKey: cacheKey,
                scope: scope,
                year: year,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedStatsSnapshotsTable, CachedStatsSnapshot>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedStatsSnapshotsTable,
                    CachedStatsSnapshot
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedStatsSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedStatsSnapshotsTable,
      CachedStatsSnapshot,
      $$CachedStatsSnapshotsTableFilterComposer,
      $$CachedStatsSnapshotsTableOrderingComposer,
      $$CachedStatsSnapshotsTableAnnotationComposer,
      $$CachedStatsSnapshotsTableCreateCompanionBuilder,
      $$CachedStatsSnapshotsTableUpdateCompanionBuilder,
      (
        CachedStatsSnapshot,
        BaseReferences<
          _$AppDatabase,
          $CachedStatsSnapshotsTable,
          CachedStatsSnapshot
        >,
      ),
      CachedStatsSnapshot,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CachedRoutesTableTableManager get cachedRoutes =>
      $$CachedRoutesTableTableManager(_db, _db.cachedRoutes);
  $$RoutePlacesTableTableManager get routePlaces =>
      $$RoutePlacesTableTableManager(_db, _db.routePlaces);
  $$OfflinePacksTableTableManager get offlinePacks =>
      $$OfflinePacksTableTableManager(_db, _db.offlinePacks);
  $$CachedMapConfigTableTableManager get cachedMapConfig =>
      $$CachedMapConfigTableTableManager(_db, _db.cachedMapConfig);
  $$RecordedSessionsTableTableManager get recordedSessions =>
      $$RecordedSessionsTableTableManager(_db, _db.recordedSessions);
  $$RecordedPointsTableTableManager get recordedPoints =>
      $$RecordedPointsTableTableManager(_db, _db.recordedPoints);
  $$PendingRouteUploadsTableTableManager get pendingRouteUploads =>
      $$PendingRouteUploadsTableTableManager(_db, _db.pendingRouteUploads);
  $$PendingPhotoUploadsTableTableManager get pendingPhotoUploads =>
      $$PendingPhotoUploadsTableTableManager(_db, _db.pendingPhotoUploads);
  $$CachedRoutePhotosTableTableManager get cachedRoutePhotos =>
      $$CachedRoutePhotosTableTableManager(_db, _db.cachedRoutePhotos);
  $$CachedStatsSnapshotsTableTableManager get cachedStatsSnapshots =>
      $$CachedStatsSnapshotsTableTableManager(_db, _db.cachedStatsSnapshots);
}
