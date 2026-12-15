import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/wardrobe_repository.dart';
import '../domain/garment.dart';

part 'wardrobe_controller.g.dart';

/// A garment together with its active share code (if any).
typedef WardrobeItem = ({Garment garment, String? code});

/// Loads the user's garments and, in parallel, the active code of each one.
@riverpod
class WardrobeController extends _$WardrobeController {
  @override
  Future<List<WardrobeItem>> build() async {
    final repository = ref.watch(wardrobeRepositoryProvider);
    final garments = await repository.fetchGarments();
    final codes = await Future.wait(
      garments.map((garment) => repository.fetchActiveCode(garment.id)),
    );
    return [
      for (var i = 0; i < garments.length; i++)
        (garment: garments[i], code: codes[i]),
    ];
  }
}
