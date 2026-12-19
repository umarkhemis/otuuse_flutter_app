import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import 'auth_session.dart';

class AuthRepository {
  AuthRepository(this._apiClient, this._tokenStorage);

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  /// Passenger self-registration.
  Future<AuthSession> register({
    required String phoneNumber,
    required String name,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post('/auth/register', data: {
        'phone_number': phoneNumber,
        'name': name,
        'password': password,
      });
      return _saveAndReturn(response.data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Universal login for passengers, drivers and admins.
  Future<AuthSession> login({
    required String phoneNumber,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post('/auth/login', data: {
        'phone_number': phoneNumber,
        'password': password,
      });
      return _saveAndReturn(response.data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Change password - required for drivers on first login.
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      await _apiClient.dio.post('/auth/change-password', data: {
        'old_password': oldPassword,
        'new_password': newPassword,
      });
      // Clear the flag locally after successful change
      await _tokenStorage.saveMustChangePassword(false);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> logout({String? fcmToken}) async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken != null) {
      try {
        await _apiClient.dio.post('/auth/logout', data: {
          'refresh_token': refreshToken,
          if (fcmToken != null) 'fcm_token': fcmToken,
        });
      } catch (_) {}
    }
    await _tokenStorage.clear();
  }

  Future<AuthSession?> restoreSession() async {
    final accessToken = await _tokenStorage.getAccessToken();
    final role = await _tokenStorage.getRole();
    final userId = await _tokenStorage.getUserId();
    final name = await _tokenStorage.getName() ?? '';
    final mustChange = await _tokenStorage.getMustChangePassword();
    final isSuperAdmin = await _tokenStorage.getIsSuperAdmin();
    if (accessToken == null || role == null || userId == null) return null;
    return AuthSession(
      userId: userId,
      role: AuthSession.roleFromString(role),
      name: name,
      mustChangePassword: mustChange,
      isSuperAdmin: isSuperAdmin,
    );
  }

  // ── Internal helpers ───────────────────────────────────────────────────────

  Future<AuthSession> _saveAndReturn(dynamic responseData) async {
    final data = responseData as Map<String, dynamic>;
    final roleStr = data['role'] as String;
    final name = data['name'] as String? ?? '';
    final mustChange = data['must_change_password'] as bool? ?? false;
    final isSuperAdmin = data['is_super_admin'] as bool? ?? false;

    await _tokenStorage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      userId: data['user_id'] as String,
      role: roleStr,
      name: name,
      mustChangePassword: mustChange,
      isSuperAdmin: isSuperAdmin,
    );

    return AuthSession(
      userId: data['user_id'] as String,
      role: AuthSession.roleFromString(roleStr),
      name: name,
      mustChangePassword: mustChange,
      isSuperAdmin: isSuperAdmin,
    );
  }

  /// Returns the 6-digit reset code shown to the user on-screen.
  Future<String> forgotPassword(String phoneNumber) async {
    try {
      final response = await _apiClient.dio.post('/auth/forgot-password', data: {
        'phone_number': phoneNumber,
      });
      return (response.data['code'] as String?) ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> resetPassword({
    required String phoneNumber,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _apiClient.dio.post('/auth/reset-password', data: {
        'phone_number': phoneNumber,
        'code': code,
        'new_password': newPassword,
      });
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

}
