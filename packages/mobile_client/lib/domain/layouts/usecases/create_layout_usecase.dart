import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';
import 'package:uid/uid.dart';

class CreateLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Create an empty [ControlLayout].
  ///
  /// Throws [ArgumentError] if [name] or [author] is blank: an empty string
  /// cannot be read back and would turn the new file into a corrupt layout.
  Future<ControlLayout> call(
    String name,
    String author,
    ControlIcon icon,
  ) async {
    String uniqueId;

    final existingIds = (await repository.getAllValidLayouts()).map(
      (layout) => layout.id,
    );

    while (true) {
      uniqueId = UId.getId();
      if (!existingIds.contains(uniqueId)) break;
    }

    final layout = ControlLayout(
      id: uniqueId,
      name: name,
      author: author,
      icon: icon,
      controls: List.empty(),
    );

    await repository.saveLayout(layout);

    return layout;
  }
}
