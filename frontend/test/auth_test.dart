import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fitcheck/core/network/auth_interceptor.dart';
import 'package:fitcheck/core/storage/secure_storage.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/features/auth/data/auth_repository.dart';
import 'package:fitcheck/features/auth/presentation/login_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _accessToken;
  DateTime? _expiresAt;
  String? _refreshToken;
  int clearCalls = 0;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<DateTime?> readAccessTokenExpiresAt() async => _expiresAt;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    DateTime? expiresAt,
    String? refreshToken,
  }) async {
    _accessToken = accessToken;
    _expiresAt = expiresAt?.toUtc();
    if (refreshToken != null) _refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    _accessToken = null;
    _expiresAt = null;
    _refreshToken = null;
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _NoopAuthRepository implements AuthRepository {
  int loginCalls = 0;

  @override
  Future<bool> hasSession() async => false;

  @override
  Future<void> login({required String email, required String password}) async {
    loginCalls++;
  }

  @override
  Future<String?> fetchCurrentUserEmail() async => null;

  @override
  Future<void> logout() async {}
}

void main() {
  group('AuthRepository', () {
    test('hasSession returns false and clears expired token', () async {
      final storage = _InMemoryTokenStorage();
      final now = DateTime.utc(2026, 12, 14, 12, 0);
      await storage.saveTokens(
        accessToken: 'expired-jwt',
        expiresAt: now.subtract(const Duration(minutes: 1)),
      );

      final repo = AuthRepository(Dio(), storage, clock: () => now);
      expect(await repo.hasSession(), isFalse);
      expect(storage.clearCalls, 1);
      expect(await storage.readAccessToken(), isNull);
    });

    test('hasSession returns true when token is not yet expired', () async {
      final storage = _InMemoryTokenStorage();
      final now = DateTime.utc(2026, 12, 14, 12, 0);
      await storage.saveTokens(
        accessToken: 'valid-jwt',
        expiresAt: now.add(const Duration(minutes: 30)),
      );

      final repo = AuthRepository(Dio(), storage, clock: () => now);
      expect(await repo.hasSession(), isTrue);
      expect(storage.clearCalls, 0);
    });

    test('login saves accessToken and expiresAt from backend', () async {
      final storage = _InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api/'))
        ..httpClientAdapter = _StubAdapter(
          (_) => _jsonResponse({
            'accessToken': 'jwt-123',
            'tokenType': 'Bearer',
            'expiresAt': '2026-12-14T13:00:00Z',
          }, 200),
        );

      final repo = AuthRepository(dio, storage);
      await repo.login(email: 'a@b.pl', password: 'secret');

      expect(await storage.readAccessToken(), 'jwt-123');
      expect(
        await storage.readAccessTokenExpiresAt(),
        DateTime.utc(2026, 12, 14, 13, 0),
      );
    });

    test('login translates 401 backend error to Polish', () async {
      final storage = _InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api/'))
        ..httpClientAdapter = _StubAdapter(
          (_) => _jsonResponse({'message': 'Invalid email or password.'}, 401),
        );

      final repo = AuthRepository(dio, storage);
      await expectLater(
        repo.login(email: 'a@b.pl', password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Nieprawidłowy adres e-mail lub hasło.',
          ),
        ),
      );
    });

    test('login handles ASP.NET 400 validation errors', () async {
      final storage = _InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api/'))
        ..httpClientAdapter = _StubAdapter(
          (_) => _jsonResponse({
            'errors': {
              'Email': ['The Email field is not a valid e-mail address.'],
            },
          }, 400),
        );

      final repo = AuthRepository(dio, storage);
      await expectLater(
        repo.login(email: 'bad', password: '123'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Sprawdź poprawność wpisanych danych.',
          ),
        ),
      );
    });
  });

  group('AuthInterceptor', () {
    test('attaches Bearer token and clears session on 401', () async {
      final storage = _InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'my-jwt');

      var unauthorizedCalls = 0;
      final adapter = _StubAdapter((_) => _jsonResponse({}, 401));
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api/'))
        ..httpClientAdapter = adapter
        ..interceptors.add(
          AuthInterceptor(
            storage,
            onUnauthorized: () async => unauthorizedCalls++,
          ),
        );

      await expectLater(dio.get<void>('auth/me'), throwsA(isA<DioException>()));

      expect(adapter.requests.single.headers['Authorization'], 'Bearer my-jwt');
      expect(unauthorizedCalls, 1);
      expect(await storage.readAccessToken(), isNull);
    });

    test('does not trigger onUnauthorized when skipAuth is true', () async {
      final storage = _InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'my-jwt');

      var unauthorizedCalls = 0;
      final adapter = _StubAdapter((_) => _jsonResponse({}, 401));
      final dio = Dio(BaseOptions(baseUrl: 'http://test/api/'))
        ..httpClientAdapter = adapter
        ..interceptors.add(
          AuthInterceptor(
            storage,
            onUnauthorized: () async => unauthorizedCalls++,
          ),
        );

      await expectLater(
        dio.post<void>(
          'auth/login',
          options: Options(extra: {AuthInterceptor.skipAuth: true}),
        ),
        throwsA(isA<DioException>()),
      );

      expect(adapter.requests.single.headers['Authorization'], isNull);
      expect(unauthorizedCalls, 0);
      expect(await storage.readAccessToken(), 'my-jwt');
    });
  });

  group('LoginScreen validation', () {
    testWidgets('validates empty email, invalid email, and empty password', (
      tester,
    ) async {
      final repo = _NoopAuthRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
        ),
      );

      // Empty email
      await tester.ensureVisible(find.text('Zaloguj'));
      await tester.tap(find.text('Zaloguj'));
      await tester.pump();
      expect(find.text('Podaj adres e-mail.'), findsOneWidget);
      expect(repo.loginCalls, 0);

      // Invalid email
      await tester.enterText(find.byType(TextField).first, 'niepoprawny');
      await tester.ensureVisible(find.text('Zaloguj'));
      await tester.tap(find.text('Zaloguj'));
      await tester.pump();
      expect(find.text('Podaj poprawny adres e-mail.'), findsOneWidget);
      expect(repo.loginCalls, 0);

      // Empty password
      await tester.enterText(find.byType(TextField).first, 'a@b.pl');
      await tester.ensureVisible(find.text('Zaloguj'));
      await tester.tap(find.text('Zaloguj'));
      await tester.pump();
      expect(find.text('Podaj hasło.'), findsOneWidget);
      expect(repo.loginCalls, 0);
    });

    testWidgets('toggles password visibility', (tester) async {
      final repo = _NoopAuthRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
        ),
      );

      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );

      await tester.tap(find.byTooltip('Pokaż hasło'));
      await tester.pump();

      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
    });
  });
}
