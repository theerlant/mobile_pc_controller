import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class SaveLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Persist [layout], overwriting the document with the same id.
  ///
  /// This writes the layout as-is, it is not a patch: build the new version
  /// with [ControlLayout.copyWith], [ControlLayout.withCatalogIcon] or
  /// [ControlLayout.withCustomIcon] first, otherwise the fields you did not
  /// provide are lost.
  ///
  /// Throws [ArgumentError] if `layout.id` is not a valid layout id.
  Future<void> call(ControlLayout layout) async {
    await repository.saveLayout(layout);
  }
}
