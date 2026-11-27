import 'package:flutter/foundation.dart';
import 'package:mobile_client/controller/layouts/layouts_state.dart';
import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/layouts_dependencies.dart';

class LayoutsController extends ChangeNotifier {
  LayoutsController(this._dependencies);

  final LayoutsDependencies _dependencies;

  LayoutsState _state = const LayoutsLoading();
  LayoutsState get state => _state;

  /// The loaded layout with [id], or `null` while layouts are still loading or
  /// when no layout has that id.
  ControlLayout? getLayoutById(String id) {
    final state = _state;
    if (state is! LayoutsReady) return null;

    for (final layout in state.layouts) {
      if (layout.id == id) return layout;
    }

    return null;
  }

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _actionError;
  String? get actionError => _actionError;

  Future<void> load() async {
    _state = const LayoutsLoading();
    notifyListeners();

    try {
      await _refresh();
    } catch (e) {
      _state = LayoutsFailed(_describeError(e));
    }
    notifyListeners();
  }

  Future<void> setDefault(ControlLayout layout) =>
      _mutate(() => _dependencies.setDefaultLayout(layout));

  Future<void> delete(ControlLayout layout) =>
      _mutate(() => _dependencies.deleteLayout(layout));

  Future<ControlLayout?> duplicate(ControlLayout layout) =>
      _mutate(() => _dependencies.duplicateLayout(layout));

  Future<ControlLayout?> rename(ControlLayout layout, String newName) =>
      _mutate(() => _dependencies.renameLayout(layout, newName));

  Future<ControlLayout?> create({
    required String name,
    required String author,
    required ControlIcon icon,
  }) => _mutate(() => _dependencies.createLayout(name, author, icon));

  /// Reloads from disk without flashing the loading state.
  Future<void> _refresh() async {
    final result = await _dependencies.getLayouts();
    final defaultLayout = await _dependencies.getDefaultLayout();

    _state = LayoutsReady(
      layouts: result.layouts,
      defaultLayout: defaultLayout,
      warning: result.error,
    );
  }

  /// Call action method and immediately refresh afterward.
  Future<T?> _mutate<T>(Future<T> Function() action) async {
    if (_isBusy) return null;

    _isBusy = true;
    _actionError = null;
    notifyListeners();

    try {
      final result = await action();
      await _refresh();
      return result;
    } catch (e) {
      _actionError = _describeError(e);
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Transform layout exception to error string
  static String _describeError(Object error) => switch (error) {
    ArgumentError(:final name, :final message) =>
      'Invalid layout: $name $message.',
    IncompleteLayoutException() => ':Layout document is incomplete.',
    _ => error.toString(),
  };
}
