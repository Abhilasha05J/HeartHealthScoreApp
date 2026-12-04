import 'package:dio/dio.dart';

import 'package:heart_health_score/core/local/onboarding_status_store.dart';
import 'package:heart_health_score/core/network/token_storage.dart';
import 'package:heart_health_score/features/auth/domain/app_user.dart';
import 'package:heart_health_score/features/auth/domain/auth_exception.dart';
import 'package:heart_health_score/features/auth/domain/auth_repository.dart';

/// Real backend implementation, talking to `/api/v1/auth/*`.
///
///   POST /auth/login    {email, password} -> {access_token, refresh_token,
///                        token_type, expires_in, user: {...}}
///   POST /auth/register {name, email, password} -> same shape as login
///   GET  /auth/me        -> {user: {...}}
///   POST /auth/logout    {refresh_token} -> revokes one session; succeeds
///                        even for an unknown token, so it is safe to call
///                        defensively
///
/// "Has this user finished onboarding?" is NOT answered by /auth/me. It is
/// answered by `GET /me/profile`: `"profile": null` means not onboarded.
///
/// Token refresh on 401 is handled centrally by the Dio interceptor in
/// `core/network/api_client.dart`, not here — this repository only
/// issues/persists the *initial* session.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._dio, this._tokenStorage, this._onboardingStatusStore);

  final Dio _dio;
  final TokenStorage _tokenStorage;
  final OnboardingStatusStore _onboardingStatusStore;

  @override
  Future<AppUser> login({required String email, required String password}) async {
    try {
      final response = await _dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });
      return _handleSession(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e, fallback: 'Unable to sign in. Please try again.');
    }
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post('/auth/register', data: {
        'name': name,
        'email': email,
        'password': password,
      });
      return _handleSession(response.data as Map<String, dynamic>, checkOnboarding: false);
    } on DioException catch (e) {
      throw _mapError(e, fallback: 'Unable to create your account. Please try again.');
    }
  }

  @override
  Future<void> logout() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    try {
      if (refreshToken != null) {
        await _dio.post('/auth/logout', data: {'refresh_token': refreshToken});
      }
    } catch (_) {
      // Best-effort per the interface contract — always clear locally.
    } finally {
      await _tokenStorage.clear();
      // Without this, a second person signing in on the same device would
      // inherit the previous account's "onboarding complete" fallback flag.
      await _onboardingStatusStore.clear();
    }
  }

  /// `DELETE /auth/me` with the current password. Removes the login and every
  /// session; health records are KEPT by the backend (per the API docs).
  /// 403 = wrong password.
  @override
  Future<void> deleteAccount({required String password}) async {
    try {
      await _dio.delete('/auth/me', data: {'password': password});
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        throw const AuthException('Incorrect password.');
      }
      throw _mapError(e, fallback: 'Could not delete your account. Please try again.');
    }
    await _tokenStorage.clear();
    await _onboardingStatusStore.clear();
  }

  @override
  Future<AppUser?> restoreSession() async {
    if (!await _tokenStorage.hasSession()) return null;
    try {
      final response = await _dio.get('/auth/me');
      final data = response.data as Map<String, dynamic>;
      final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
      if (user.role != UserRole.patient) {
        await _tokenStorage.clear();
        return null;
      }
      final onboardingComplete = await _resolveOnboarding();
      return user.copyWith(onboardingComplete: onboardingComplete);
    } catch (_) {
      // Covers: refresh token also expired/revoked (interceptor already
      // cleared storage in that case), or /auth/me itself failing for
      // some other reason. Either way, no valid session to restore.
      await _tokenStorage.clear();
      return null;
    }
  }

  /// The server is the source of truth: onboarded == `GET /me/profile`
  /// returns a non-null `profile`. The local flag is only a fallback when
  /// the server can't be reached.
  Future<bool> _resolveOnboarding() async {
    try {
      final res = await _dio.get('/me/profile');
      final data = res.data;
      final done = data is Map<String, dynamic> && data['profile'] != null;
      if (done) {
        await _onboardingStatusStore.markComplete();
      } else {
        await _onboardingStatusStore.clear();
      }
      return done;
    } on DioException {
      return _onboardingStatusStore.isComplete();
    }
  }

  Future<AppUser> _handleSession(Map<String, dynamic> data, {bool checkOnboarding = true}) async {
    final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);

    if (user.role != UserRole.patient) {
      throw const AuthException(
        'This app is for patient accounts. Please use the clinical web dashboard to sign in.',
      );
    }

    await _tokenStorage.saveSession(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      expiresIn: data['expires_in'] as int,
    );

    if (!checkOnboarding) return user; // brand-new account: definitely not onboarded
    final done = await _resolveOnboarding();
    return user.copyWith(onboardingComplete: done);
  }

  /// Maps the backend's error shape to a user-presentable [AuthException].
  ///
  /// The `detail` field is inconsistent between validation errors (a List
  /// of {loc, msg, type, ...}) and some other errors (a plain String) —
  /// confirmed by observing both shapes from the live server. Handling
  /// both defensively rather than assuming one.
  AuthException _mapError(DioException e, {required String fallback}) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    String? detailMessage;
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String) {
        detailMessage = detail;
      } else if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          detailMessage = first['msg'] as String;
        }
      }
    }

    switch (status) {
      case 401:
        return AuthException(detailMessage ?? 'Incorrect email or password.');
      case 403:
        return AuthException(detailMessage ?? 'This account has been deactivated.');
      case 409:
        return AuthException(detailMessage ?? 'An account already exists for that email.');
      case 422:
        return AuthException(detailMessage ?? 'Please check the details you entered.');
      default:
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError) {
          return const AuthException(
            'Cannot reach the server. Check your connection and try again.',
          );
        }
        return AuthException(detailMessage ?? fallback);
    }
  }
}