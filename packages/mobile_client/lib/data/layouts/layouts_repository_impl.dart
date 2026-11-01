import 'dart:convert';
import 'dart:io';

import 'package:mobile_client/data/layouts/layouts_builtin_source.dart';
import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Save and retreive layouts from the application document directory.
class LayoutsRepositoryImpl implements ILayoutsRepository {
  LayoutsRepositoryImpl({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;

  /// Resolves the app document directory.
  ///
  /// Injected in tests so the repository can run against a temporary directory
  /// instead of a platform plugin.
  final Future<Directory> Function() _documentsDirectory;

  static const _layoutDir = "layouts";
  static const _defaultControlKey = "default_control_id";
  static const _extension = ".layout.json";

  /// Layout documents are hand-editable on purpose, so write them readable.
  static const _prettyJson = JsonEncoder.withIndent("  ");

  /// Get the directory of control layouts.
  Future<Directory> _getLayoutDir() async {
    final dir = await _documentsDirectory();

    // Create the layout directory in case it doesn't exists.
    final layoutDir = await Directory(p.join(dir.path, _layoutDir))
        .create(recursive: true);

    return layoutDir;
  }

  /// Add layout file extension to the filename
  String _constructFileName(String name) {
    return "$name$_extension";
  }

  /// File of the layout with [id].
  ///
  /// [id] is part of the path, so it is validated here as well as in
  /// [ControlLayout]: a crafted document must never address files outside the
  /// layout directory.
  File _layoutFile(Directory dir, String id) {
    if (!ControlLayout.isValidId(id)) {
      throw ArgumentError.value(id, "id", "not a valid layout id");
    }

    return File(p.join(dir.path, _constructFileName(id)));
  }

  String? _stringOrNull(Object? data) {
    return data is String && data.isNotEmpty ? data : null;
  }

  @override
  Future<GetAllLayoutResult> getAllLayouts() async {
    final dir = await _getLayoutDir();

    final layouts = List<ControlLayout>.empty(growable: true);
    final corruptLayouts = List<CorruptedLayoutException>.empty(growable: true);

    final entities = await dir.list(followLinks: false).toList();
    final entityWithDate = await Future.wait(
      entities.map((entity) async {
        final stat = await entity.stat();
        return (entity: entity, modified: stat.modified);
      }),
    );

    // Sort by date (Newest to Oldest)
    entityWithDate.sort((a, b) => b.modified.compareTo(a.modified));

    // Extract the sorted entities back out
    final sortedEntities = entityWithDate.map((item) => item.entity).toList();

    for (var file in sortedEntities) {
      if (file is! File || p.extension(file.path, 2) != _extension) continue;

      // Parse string from file to json.
      final Object? decoded;
      try {
        decoded = jsonDecode(await file.readAsString());
      } catch (e) {
        corruptLayouts.add(CorruptedLayoutException(file.path, cause: e));
        continue;
      }

      if (decoded is! Map<String, dynamic>) {
        corruptLayouts.add(
          CorruptedLayoutException(
            file.path,
            cause: FormatException(
              'Layout document must be a JSON object, '
              'got ${decoded.runtimeType}.',
            ),
          ),
        );
        continue;
      }

      // Parse json into control layout.
      try {
        final layout = ControlLayout.fromJson(decoded);

        // The file name is the identity: save and delete address the file by
        // layout id. A document whose id disagrees would be undeletable and
        // could shadow another layout, so treat it as corrupt instead.
        final fileName = p.basename(file.path);
        final expectedName = _constructFileName(layout.id);

        if (fileName != expectedName) {
          throw FormatException(
            'File name "$fileName" does not match the layout id '
            '"${layout.id}"; expected "$expectedName".',
          );
        }

        layouts.add(layout);
      } catch (e) {
        final corruptLayout = CorruptedLayoutException(
          file.path,
          id: _stringOrNull(decoded['id']),
          name: _stringOrNull(decoded['name']),
          cause: e,
        );

        corruptLayouts.add(corruptLayout);
      }
    }

    // Add default layouts to the end of the list
    layouts.addAll(LayoutsBuiltinSource.get());

    return (layouts: layouts, corruptLayouts: corruptLayouts);
  }

  @override
  Future<List<ControlLayout>> getAllValidLayouts() async {
    return (await getAllLayouts()).layouts;
  }

  @override
  Future<ControlLayout?> tryGetLayoutById(String id) async {
    if (!ControlLayout.isValidId(id)) return null;

    final dir = await _getLayoutDir();
    final file = _layoutFile(dir, id);

    if (!await file.exists()) return null;

    try {
      final decoded = jsonDecode(await file.readAsString());

      if (decoded is! Map<String, dynamic>) return null;

      final layout = ControlLayout.fromJson(decoded);

      // See getAllLayouts: the file name is the identity.
      return layout.id == id ? layout : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveLayout(ControlLayout layout) async {
    final dir = await _getLayoutDir();
    final target = _layoutFile(dir, layout.id);

    // Encode before touching the disk: a layout that cannot be serialized must
    // never replace a healthy document.
    final content = _prettyJson.convert(layout.toJson());

    final temp = File(
      "${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp",
    );
    final backup = File("${target.path}.bak");

    await temp.writeAsString(content, flush: true);

    // Replace the document without a window where it does not exist: move the
    // old file aside, move the new one in, then drop the backup. If anything
    // fails, the old document is restored.
    File? previous;
    try {
      if (await target.exists()) {
        if (await backup.exists()) await backup.delete();
        await target.rename(backup.path);
        previous = backup;
      }

      await temp.rename(target.path);
    } catch (_) {
      if (previous != null && await previous.exists()) {
        if (await target.exists()) await target.delete();
        await previous.rename(target.path);
      }
      rethrow;
    } finally {
      if (await temp.exists()) await temp.delete();
    }

    if (await backup.exists()) await backup.delete();
  }

  @override
  Future<void> deleteLayout(ControlLayout layout) async {
    final dir = await _getLayoutDir();

    final file = _layoutFile(dir, layout.id);
    if (await file.exists()) await file.delete();

    // A dangling default id would keep a preference pointing at a layout that
    // no longer exists, so clear it together with the file.
    final prefs = SharedPreferencesAsync();
    if (await prefs.getString(_defaultControlKey) == layout.id) {
      await prefs.remove(_defaultControlKey);
    }
  }

  @override
  Future<ControlLayout?> getDefaultLayout() async {
    final prefs = SharedPreferencesAsync();

    final id = await prefs.getString(_defaultControlKey);
    if (id == null || id == "") return null;

    // Built-in layouts live in memory, not on disk, so the file lookup only
    // covers user layouts. Fall back to the built-in catalog before deciding
    // that the preference is stale.
    final layout = await tryGetLayoutById(id) ?? LayoutsBuiltinSource.byId(id);

    if (layout == null) {
      // The layout was deleted or corrupted: drop the stale preference instead
      // of reporting a default that can never load.
      await prefs.remove(_defaultControlKey);
    }

    return layout;
  }

  @override
  Future<void> setDefaultLayout(ControlLayout layout) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(_defaultControlKey, layout.id);
  }
}
