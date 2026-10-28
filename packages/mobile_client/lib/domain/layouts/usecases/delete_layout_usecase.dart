import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class DeleteLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Delete a layout by providing a [Controllayout].
  Future<void> call(ControlLayout layout) async {
    await repository.deleteLayout(layout);
  }
}
