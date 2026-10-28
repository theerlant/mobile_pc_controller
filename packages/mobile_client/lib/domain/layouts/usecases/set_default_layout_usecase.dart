import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class SetDefaultLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  Future<void> call(ControlLayout layout) async {
    await repository.setDefaultLayout(layout);
  }
}
