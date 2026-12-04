import 'package:dio/dio.dart';
import 'api_config.dart';
import 'token_storage.dart';

/// Builds the single shared [Dio] instance for the app.
class ApiClient {
  ApiClient(TokenStorage tokenStorage)
      : dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      contentType: 'application/json',
    ),
  ) {
    dio.interceptors.add(_AuthInterceptor(dio, tokenStorage));
  }

  final Dio dio;
}

/// Attaches the bearer access token to every request except the
/// unauthenticated auth endpoints, and transparently refreshes on a 401
/// per the backend contract: access tokens are short-lived (30 min by
/// default); on 401, exchange the refresh token at `POST /auth/refresh`
/// for a new pair. Refresh tokens rotate: redeeming one revokes it.
///
/// `/auth/refresh` takes `{"refresh_token": "..."}` (RefreshIn in the
/// OpenAPI spec).
///
/// Session-ending rules:
///   - The refresh endpoint REJECTING the token (401 / 422) ends the
///     session: storage is cleared.
///   - A refresh that merely FAILED (timeout, no connection, 5xx) does
///     not: the original error is surfaced and the session is kept, so a
///     flaky network never logs the user out.
class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._dio, this._tokenStorage);

  final Dio _dio;
  final TokenStorage _tokenStorage;

  /// Marks a request that has already been retried once after a refresh,
  /// so a second 401 is surfaced instead of triggering another refresh.
  static const _retriedKey = 'auth_retried';

  /// Bare client for `/auth/refresh`. Deliberately not [_dio]: going
  /// through it would re-enter this interceptor.
  final Dio _refreshDio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      contentType: 'application/json',
    ),
  );

  // In-flight refresh, shared across concurrent 401s so simultaneous
  // requests don't each try to redeem the (single-use, rotating) refresh
  // token and race each other into invalidating it.
  // Result: true = refreshed, false = token rejected, null = unknown.
  Future<bool?>? _refreshFuture;

  static const _unauthenticatedPaths = [
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
  ];

  bool _isUnauthenticatedPath(String path) =>
      _unauthenticatedPaths.any((p) => path.contains(p));

  @override
  Future<void> onRequest(
      RequestOptions options,
      RequestInterceptorHandler handler,
      ) async {
    if (!_isUnauthenticatedPath(options.path)) {
      final token = await _tokenStorage.readAccessToken();
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
      DioException err,
      ErrorInterceptorHandler handler,
      ) async {
    final request = err.requestOptions;
    final isAuthCall = _isUnauthenticatedPath(request.path);
    final alreadyRetried = request.extra[_retriedKey] == true;

    if (err.response?.statusCode != 401 || isAuthCall || alreadyRetried) {
      return handler.next(err);
    }

    // If another request already rotated the tokens while this one was in
    // flight, its stored token differs from the one this request sent:
    // just retry with the new one instead of burning another refresh.
    final sent = request.headers['Authorization'];
    final current = await _tokenStorage.readAccessToken();
    final alreadyRotated = current != null && sent != 'Bearer $current';

    if (!alreadyRotated) {
      final refreshed = await _refresh();
      if (refreshed == false) {
        // Refresh token invalid / expired / already used: the session is
        // dead. Clearing here (not only in the repository) means ANY
        // authenticated call failing this way ends the session.
        await _tokenStorage.clear();
        return handler.next(err);
      }
      if (refreshed == null) {
        // Couldn't reach the server to refresh: keep the session, surface
        // the original error.
        return handler.next(err);
      }
    }

    try {
      // onRequest re-attaches the fresh access token.
      request.extra[_retriedKey] = true;
      final response = await _dio.fetch(request);
      return handler.resolve(response);
    } on DioException catch (retryError) {
      // Surface the retry's own error (e.g. a 403 or a timeout), not the
      // stale 401.
      return handler.next(retryError);
    }
  }

  Future<bool?> _refresh() {
    // Reuse an in-flight refresh instead of starting a second one.
    return _refreshFuture ??= _doRefresh().whenComplete(() {
      _refreshFuture = null;
    });
  }

  Future<bool?> _doRefresh() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (refreshToken == null) return false;

    try {
      final response = await _refreshDio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final data = response.data as Map<String, dynamic>;
      await _tokenStorage.saveSession(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String,
        expiresIn: data['expires_in'] as int,
      );
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // 401 / 422: the server rejected the token. Anything else (timeout,
      // connection error, 5xx) says nothing about the token's validity.
      return (status == 401 || status == 422) ? false : null;
    } catch (_) {
      // Unexpected response shape: don't sign the user out over it.
      return null;
    }
  }
}