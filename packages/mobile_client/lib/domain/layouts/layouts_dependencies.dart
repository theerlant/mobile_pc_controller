import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';
import 'package:mobile_client/domain/layouts/usecases/create_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/delete_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/duplicate_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/get_default_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/get_layouts_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/rename_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/save_layout_usecase.dart';
import 'package:mobile_client/domain/layouts/usecases/set_default_layout_usecase.dart';

class LayoutsDependencies {
  LayoutsDependencies(this.repository)
    : getLayouts = GetLayoutsUsecase(repository),
      getDefaultLayout = GetDefaultLayoutUsecase(repository),
      createLayout = CreateLayoutUsecase(repository),
      saveLayout = SaveLayoutUsecase(repository),
      deleteLayout = DeleteLayoutUsecase(repository),
      duplicateLayout = DuplicateLayoutUsecase(repository),
      renameLayout = RenameLayoutUsecase(repository),
      setDefaultLayout = SetDefaultLayoutUsecase(repository);

  final ILayoutsRepository repository;

  final GetLayoutsUsecase getLayouts;
  final GetDefaultLayoutUsecase getDefaultLayout;
  final CreateLayoutUsecase createLayout;
  final SaveLayoutUsecase saveLayout;
  final DeleteLayoutUsecase deleteLayout;
  final DuplicateLayoutUsecase duplicateLayout;
  final RenameLayoutUsecase renameLayout;
  final SetDefaultLayoutUsecase setDefaultLayout;
}
