import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class GetDefaultLayoutUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Get user preferenced default [ControlLayout]
  /// if set and the layout is valid.
  Future<ControlLayout?> call() async {
    return await repository.getDefaultLayout();
  }
}
