import 'package:dio/dio.dart';

import '../storage/secure_storage.dart';

/// Adds `Authorization: Bearer <token>` to outgoing requests and clears the
/// local session when a protected endpoint responds with `401 Unauthorized`.
///
/// Requests that must be sent without a token pass
/// `Options(extra: {AuthInterceptor.skipAuth: true})`.
///
/// TODO(auth): refresh the token on 401 once the backend exposes a refresh endpoint.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokens, {this.onUnauthorized});

  static const skipAuth = 'skipAuth';

  final TokenStorage _tokens;
  final Future<void> Function()? onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuth] != true) {
      final token = await _tokens.readAccessToken();
      if (token != null && token.isNotEmpty) {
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
    final isUnauthorized = err.response?.statusCode == 401;
    final skippedAuth = err.requestOptions.extra[skipAuth] == true;
    if (isUnauthorized && !skippedAuth) {
      await _tokens.clear();
      await onUnauthorized?.call();
    }
    handler.next(err);
  }
}
