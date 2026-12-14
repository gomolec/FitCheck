import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/auth_interceptor.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/storage/secure_storage.dart';
import '../application/auth_controller.dart';

part 'auth_repository.g.dart';

/// Thrown when an auth request fails; [message] is safe to show to the user.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException: $message';
}

/// Talks to the backend `api/auth` endpoints and persists the session token.
class AuthRepository {
  AuthRepository(this._dio, this._tokens, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Dio _dio;
  final TokenStorage _tokens;
  final DateTime Function() _clock;

  /// Returns `true` when an access token is stored and has not expired.
  /// Clears stored tokens automatically if the stored expiry has passed.
  Future<bool> hasSession() async {
    final token = await _tokens.readAccessToken();
    if (token == null || token.isEmpty) return false;

    final expiresAt = await _tokens.readAccessTokenExpiresAt();
    if (expiresAt != null && !expiresAt.isAfter(_clock().toUtc())) {
      await _tokens.clear();
      return false;
    }

    return true;
  }

  /// `POST auth/login` → `{ accessToken, tokenType, expiresAt, user }`.
  /// Stores the access token and its expiration time on success.
  Future<void> login({required String email, required String password}) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'auth/login',
        data: {'email': email, 'password': password},
        options: Options(extra: {AuthInterceptor.skipAuth: true}),
      );
      final token = response.data?['accessToken'];
      if (token is! String || token.isEmpty) {
        throw const AuthException('Serwer nie zwrócił tokenu.');
      }
      final rawExpiresAt = response.data?['expiresAt'];
      final expiresAt = rawExpiresAt is String
          ? DateTime.tryParse(rawExpiresAt)?.toUtc()
          : null;
      await _tokens.saveTokens(accessToken: token, expiresAt: expiresAt);
    } on DioException catch (e) {
      throw _toAuthException(e);
    }
  }

  /// `GET auth/me` → `{ email }`. Returns `null` if unavailable.
  Future<String?> fetchCurrentUserEmail() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('auth/me');
      final email = response.data?['email'];
      return email is String && email.isNotEmpty ? email : null;
    } on DioException {
      return null;
    }
  }

  Future<void> logout() => _tokens.clear();

  AuthException _toAuthException(DioException e) {
    final statusCode = e.response?.statusCode;
    final data = e.response?.data;

    if (statusCode == 401) {
      return const AuthException('Nieprawidłowy adres e-mail lub hasło.');
    }

    if (data is Map) {
      final message = data['message'];
      if (message is String && message.isNotEmpty) {
        return AuthException(_translateServerMessage(message));
      }
      if (data['errors'] is Map && statusCode == 400) {
        return const AuthException('Sprawdź poprawność wpisanych danych.');
      }
    }

    if (statusCode != null && statusCode >= 500) {
      return const AuthException('Błąd serwera. Spróbuj ponownie za chwilę.');
    }

    return switch (e.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const AuthException(
        'Brak połączenia z serwerem. Sprawdź internet i spróbuj ponownie.',
      ),
      _ => const AuthException('Coś poszło nie tak. Spróbuj ponownie.'),
    };
  }

  String _translateServerMessage(String message) => switch (message) {
    'Invalid email or password.' => 'Nieprawidłowy adres e-mail lub hasło.',
    'Email is already registered.' => 'Ten adres e-mail jest już zajęty.',
    _ => message,
  };
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(dioProvider), ref.watch(tokenStorageProvider));

@riverpod
Future<String?> currentUserEmail(Ref ref) async {
  final loggedIn = await ref.watch(authControllerProvider.future);
  if (!loggedIn) return null;
  return ref.watch(authRepositoryProvider).fetchCurrentUserEmail();
}
