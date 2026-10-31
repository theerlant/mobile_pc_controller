import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';

typedef GetAllLayoutResult = ({
  List<ControlLayout> layouts,
  List<CorruptedLayoutException> corruptLayouts,
});

abstract interface class ILayoutsRepository {
  /// Get list of readable layouts and list of corrupted layout files.
  ///
  /// Each failed layout is added to [corruptLayouts] with its [filePath] and,
  /// when available, the underlying [CorruptedLayoutException.cause].
  /// A layout file whose name does not match the document id is also reported
  /// as corrupted: the file name is the layout's identity on disk.
  ///
  /// Throws `MissingPlatformDirectoryException` if the system cannot provide
  /// the document directory. In this case no layout can be fetched.
  Future<GetAllLayoutResult> getAllLayouts();

  /// Get only the list of valid layouts.
  Future<List<ControlLayout>> getAllValidLayouts();

  /// Try to get a single layout by its id.
  ///
  /// Returns `null` if the id is not a valid layout id, the file is missing,
  /// or the document is corrupted or cannot be parsed.
  ///
  /// Throws `MissingPlatformDirectoryException` if the system cannot provide
  /// the document directory as it is a critical failure.
  Future<ControlLayout?> tryGetLayoutById(String id);

  /// Save a layout into the repository and overwrite the existing layout with
  /// the same id.
  ///
  /// The document is written atomically: a failure never leaves a truncated
  /// file behind.
  ///
  /// Throws [ArgumentError] if `layout.id` is not a valid layout id.
  Future<void> saveLayout(ControlLayout layout);

  /// Delete a layout.
  ///
  /// Silently does nothing if the layout file doesn't exist. If the deleted
  /// layout was the default layout, the default preference is cleared too.
  Future<void> deleteLayout(ControlLayout layout);

  /// Get the user preferred default layout.
  ///
  /// Returns the [ControlLayout], or `null` if no default layout is set or the
  /// layout cannot be loaded. Built-in layouts are resolved from the built-in
  /// catalog, user layouts from their document. A default preference that
  /// cannot be loaded is cleared.
  Future<ControlLayout?> getDefaultLayout();

  /// Set [layout] as default layout.
  /// Overwrites any previously preferenced default layout.
  Future<void> setDefaultLayout(ControlLayout layout);
}
