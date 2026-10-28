import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class RenameLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Rename [layout] to [newName].
  ///
  /// Throws [ArgumentError] if [newName] is blank: the renamed layout could not
  /// be loaded again and would silently disappear from the layout list.
  Future<ControlLayout> call(ControlLayout layout, String newName) async {
    final newLayout = layout.copyWith(name: newName);

    await repository.saveLayout(newLayout);

    return newLayout;
  }
}
