import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/garment.dart';

part 'wardrobe_repository.g.dart';

/// Thrown when a wardrobe request fails; [message] is safe to show to the user.
class WardrobeException implements Exception {
  const WardrobeException(this.message);

  final String message;

  @override
  String toString() => 'WardrobeException: $message';
}

/// Reads the current user's garments and their share codes from the backend.
class WardrobeRepository {
  WardrobeRepository(this._dio);

  final Dio _dio;

  /// `GET garments` → garments of the user, newest first.
  Future<List<Garment>> fetchGarments() async {
    try {
      final response = await _dio.get<List<dynamic>>('garments');
      return [
        for (final item in response.data ?? const <dynamic>[])
          Garment.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  /// `GET garments/{id}/share-codes` → the newest code that is active and not
  /// expired, or `null` when there is none.
  Future<String?> fetchActiveCode(String garmentId) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        'garments/$garmentId/share-codes',
      );
      for (final item in response.data ?? const <dynamic>[]) {
        final code = ShareCode.fromJson(item as Map<String, dynamic>);
        if (code.isActive && !code.isExpired) return code.code;
      }
      return null;
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  WardrobeException _toException(DioException e) {
    final statusCode = e.response?.statusCode;
    if (statusCode != null && statusCode >= 500) {
      return const WardrobeException(
        'Błąd serwera. Spróbuj ponownie za chwilę.',
      );
    }
    return switch (e.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const WardrobeException(
        'Brak połączenia z serwerem. Sprawdź internet i spróbuj ponownie.',
      ),
      _ => const WardrobeException(
        'Nie udało się pobrać ubrań. Spróbuj ponownie.',
      ),
    };
  }
}

@Riverpod(keepAlive: true)
WardrobeRepository wardrobeRepository(Ref ref) =>
    WardrobeRepository(ref.watch(dioProvider));
