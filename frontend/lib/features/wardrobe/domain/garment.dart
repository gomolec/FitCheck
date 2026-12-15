import 'package:freezed_annotation/freezed_annotation.dart';

part 'garment.freezed.dart';
part 'garment.g.dart';

/// One measurement of a saved garment, e.g. `ChestWidth` = 52.5 cm.
@freezed
abstract class GarmentMeasurement with _$GarmentMeasurement {
  const factory GarmentMeasurement({
    required String measurementTypeName,
    required double valueCm,
  }) = _GarmentMeasurement;

  factory GarmentMeasurement.fromJson(Map<String, dynamic> json) =>
      _$GarmentMeasurementFromJson(json);
}

/// A garment saved by the current user (`GET garments`).
@freezed
abstract class Garment with _$Garment {
  const factory Garment({
    required String id,
    String? name,
    String? sizeLabel,
    String? imageUrl,
    required DateTime createdAt,
    @Default(<GarmentMeasurement>[]) List<GarmentMeasurement> measurements,
  }) = _Garment;

  factory Garment.fromJson(Map<String, dynamic> json) =>
      _$GarmentFromJson(json);
}

/// Share code of a garment (`GET garments/{id}/share-codes`).
@freezed
abstract class ShareCode with _$ShareCode {
  const factory ShareCode({
    required String code,
    required bool isActive,
    required bool isExpired,
  }) = _ShareCode;

  factory ShareCode.fromJson(Map<String, dynamic> json) =>
      _$ShareCodeFromJson(json);
}
