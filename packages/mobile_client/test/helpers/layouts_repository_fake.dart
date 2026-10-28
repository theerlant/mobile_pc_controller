import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

/// In-memory [ILayoutsRepository] for tests.
///
/// State is per instance, so tests cannot leak layouts into one another.
class LayoutsRepositoryFake implements ILayoutsRepository {
  LayoutsRepositoryFake({
    Iterable<ControlLayout> layouts = const [],
    List<CorruptedLayoutException> corruptLayouts = const [],
  }) : _layouts = {for (final layout in layouts) layout.id: layout},
       corruptLayouts = List.of(corruptLayouts);

  final Map<String, ControlLayout> _layouts;

  /// Corrupted documents this fake "found" while loading.
  final List<CorruptedLayoutException> corruptLayouts;

  String? _defaultId;

  @override
  Future<GetAllLayoutResult> getAllLayouts() async => (
    layouts: _layouts.values.toList(growable: false),
    corruptLayouts: List.of(corruptLayouts),
  );

  @override
  Future<List<ControlLayout>> getAllValidLayouts() async =>
      _layouts.values.toList(growable: false);

  @override
  Future<ControlLayout?> tryGetLayoutById(String id) async => _layouts[id];

  @override
  Future<void> saveLayout(ControlLayout layout) async {
    _layouts[layout.id] = layout;
  }

  @override
  Future<void> deleteLayout(ControlLayout layout) async {
    _layouts.remove(layout.id);

    if (_defaultId == layout.id) _defaultId = null;
  }

  @override
  Future<ControlLayout?> getDefaultLayout() async => _layouts[_defaultId];

  @override
  Future<void> setDefaultLayout(ControlLayout layout) async {
    _defaultId = layout.id;
  }
}
