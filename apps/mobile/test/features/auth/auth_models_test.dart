import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/features/auth/model/auth_models.dart';

void main() {
  test(
    'UserProfileDto maps explicitly to UserProfile and roundtrips cache JSON',
    () {
      final dto = UserProfileDto.fromJson(<String, dynamic>{
        'id': '0195a000-0000-7000-8000-000000000001',
        'username': 'jan.kowalski',
        'display_name': 'Jan Kowalski',
        'role': 'admin',
        'map_settings': <String, Object?>{
          'is_3d': true,
          'planning_route_color': '#0EA5E9',
          'display_route_color': '#14B8A6',
        },
      });

      final profile = dto.toDomain();
      expect(profile.id, '0195a000-0000-7000-8000-000000000001');
      expect(profile.username, 'jan.kowalski');
      expect(profile.displayName, 'Jan Kowalski');
      expect(profile.role, UserRole.admin);
      expect(profile.initials, 'JK');
      expect(profile.mapSettings.planningRouteColor, '#0ea5e9');
      expect(profile.mapSettings.displayRouteColor, '#14b8a6');

      final restored = UserProfile.tryFromCacheJson(profile.toCacheJson());
      expect(restored, profile);
    },
  );

  test('UserProfileDto falls back to user role and rejects missing fields', () {
    final dto = UserProfileDto.fromJson(<String, dynamic>{
      'id': 'u-1',
      'username': 'hiker',
      'display_name': '',
      'role': 'unknown',
    });
    final user = dto.toDomain();
    expect(user.role, UserRole.user);
    expect(user.effectiveName, 'hiker');
    expect(user.initials, 'HI');

    expect(
      () => UserProfileDto.fromJson(<String, dynamic>{'username': 'no-id'}),
      throwsFormatException,
    );
    expect(UserProfile.tryFromCacheJson('not-json'), isNull);
  });

  test('MobileSessionResponseDto maps token, expires_at, and nested user', () {
    final dto = MobileSessionResponseDto.fromJson(<String, dynamic>{
      'session_token': 'tok_secret_123',
      'expires_at': '2026-12-31T23:59:59Z',
      'user': <String, dynamic>{
        'id': 'u-2',
        'username': 'anna',
        'display_name': 'Anna Nowak',
        'role': 'user',
      },
    });

    final session = dto.toDomain();
    expect(session.sessionToken, 'tok_secret_123');
    expect(session.expiresAt, DateTime.utc(2026, 12, 31, 23, 59, 59));
    expect(session.user.displayName, 'Anna Nowak');
    expect(session.user.role, UserRole.user);

    expect(
      () => MobileSessionResponseDto.fromJson(<String, dynamic>{
        'session_token': 'tok',
        'expires_at': 'not-a-date',
        'user': <String, dynamic>{'id': '1', 'username': 'a'},
      }),
      throwsFormatException,
    );
  });

  test(
    'mapSsoErrorCode maps known and fallback OIDC error codes to Polish copy',
    () {
      expect(mapSsoErrorCode('access_denied'), contains('dostępu'));
      expect(mapSsoErrorCode('account_disabled'), contains('dezaktywowane'));
      expect(mapSsoErrorCode('oidc_unavailable'), contains('niedostępne'));
      expect(mapSsoErrorCode('something_else'), contains('Nie udało się'));
    },
  );
}
