import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';
import 'package:uid/uid.dart';

class DuplicateLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Duplicate a [ControlLayout] with new id
  /// and with added ` cloned` suffix to the name.
  Future<ControlLayout> call(ControlLayout layout) async {
    String uniqueId;

    final existingIds = (await repository.getAllValidLayouts()).map(
      (layout) => layout.id,
    );
    while (true) {
      uniqueId = UId.getId();
      if (!existingIds.contains(uniqueId)) break;
    }

    final duplicatedLayout = layout.copyWith(
      id: uniqueId,
      name: "${layout.name} Cloned",
      author: layout.builtin ? "You" : layout.author,
    );

    await repository.saveLayout(duplicatedLayout);

    return duplicatedLayout;
  }
}
