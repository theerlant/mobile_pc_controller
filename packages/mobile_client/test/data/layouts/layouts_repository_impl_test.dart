import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/data/layouts/layouts_builtin_source.dart';
import 'package:mobile_client/data/layouts/layouts_repository_impl.dart';
import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Mirrors the private key used by [LayoutsRepositoryImpl].
const _defaultLayoutKey = "default_control_id";

void main() {
  late Directory documents;
  late LayoutsRepositoryImpl repository;

  /// Fresh built-in layouts, in catalog order.
  List<ControlLayout> builtins() => LayoutsBuiltinSource.get();

  ControlLayout layout(String id, {String name = "Layout"}) => ControlLayout(
    id: id,
    icon: ControlIcon.car,
    name: name,
    author: "tester",
    controls: const [],
  );

  Directory layoutDir() => Directory(p.join(documents.path, "layouts"));

  File layoutFile(String id) =>
      File(p.join(layoutDir().path, "$id.layout.json"));

  Future<String?> defaultPreference() =>
      SharedPreferencesAsync().getString(_defaultLayoutKey);

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    documents = await Directory.systemTemp.createTemp(
      "layouts_repository_test_",
    );

    repository = LayoutsRepositoryImpl(
      documentsDirectory: () async => documents,
    );
  });

  tearDown(() async {
    if (await documents.exists()) await documents.delete(recursive: true);
  });

  group('getAllLayouts', () {
    test('returns built-in layouts and saved layouts', () async {
      final saved = layout("abc", name: "My Layout");
      await repository.saveLayout(saved);

      final result = await repository.getAllLayouts();

      expect(result.layouts, [...builtins(), saved]);
      expect(result.corruptLayouts, isEmpty);
    });

    test('writes a readable, versioned document', () async {
      await repository.saveLayout(layout("abc"));

      final text = await layoutFile("abc").readAsString();
      final json = jsonDecode(text) as Map<String, dynamic>;

      expect(json["schema_version"], ControlLayout.currentSchemaVersion);
      expect(json["id"], "abc");
      expect(text, contains("\n"), reason: "documents are pretty printed");
    });

    test('reports an undecodable document with its cause', () async {
      await layoutDir().create(recursive: true);
      await layoutFile("broken").writeAsString("{not json");

      final result = await repository.getAllLayouts();

      expect(result.layouts, builtins());
      expect(result.corruptLayouts, hasLength(1));
      expect(result.corruptLayouts.single.filePath, layoutFile("broken").path);
      expect(result.corruptLayouts.single.cause, isA<FormatException>());
    });

    test('reports a document that is not a JSON object', () async {
      await layoutDir().create(recursive: true);
      await layoutFile("list").writeAsString("[]");

      final result = await repository.getAllLayouts();

      expect(result.corruptLayouts.single.filePath, layoutFile("list").path);
      expect(result.corruptLayouts.single.cause, isA<FormatException>());
    });

    test('reports a file whose name does not match its id', () async {
      await repository.saveLayout(layout("abc"));
      await layoutFile("abc").rename(layoutFile("other").path);

      final result = await repository.getAllLayouts();

      expect(result.layouts, builtins());
      expect(result.corruptLayouts.single.id, "abc");
      expect(
        result.corruptLayouts.single.cause.toString(),
        contains("does not match"),
      );
    });

    test(
      'keeps the parse failure as the cause of an incomplete layout',
      () async {
        await layoutDir().create(recursive: true);
        await layoutFile("broken").writeAsString(
          jsonEncode({
            "schema_version": 1,
            "id": "broken",
            "icon": "car",
            "name": "Broken",
            "author": "tester",
            "controls": [
              {"id": "control", "type": "unknown"},
            ],
          }),
        );

        final result = await repository.getAllLayouts();

        expect(
          result.corruptLayouts.single.cause,
          isA<IncompleteLayoutException>(),
        );
      },
    );
  });

  group('saveLayout', () {
    test('overwrites a document without leaving temp files behind', () async {
      await repository.saveLayout(layout("abc", name: "First"));
      await repository.saveLayout(layout("abc", name: "Second"));

      final result = await repository.getAllLayouts();
      final files = layoutDir().listSync().map((entity) => entity.path);

      expect(result.layouts, [...builtins(), layout("abc", name: "Second")]);
      expect(files.toList(), [layoutFile("abc").path]);
    });
  });

  group('tryGetLayoutById', () {
    test('returns null for unknown or unsafe ids', () async {
      expect(await repository.tryGetLayoutById("missing"), isNull);
      expect(await repository.tryGetLayoutById("../../escape"), isNull);
      expect(await repository.tryGetLayoutById(""), isNull);
      expect(await repository.tryGetLayoutById("with space"), isNull);
    });

    test('returns null when the file name and id disagree', () async {
      await repository.saveLayout(layout("abc"));
      await layoutFile("abc").rename(layoutFile("other").path);

      expect(await repository.tryGetLayoutById("other"), isNull);
    });

    test('returns the saved layout', () async {
      final saved = layout("abc");
      await repository.saveLayout(saved);

      expect(await repository.tryGetLayoutById("abc"), saved);
    });
  });

  group('deleteLayout', () {
    test('deletes the document', () async {
      await repository.saveLayout(layout("abc"));

      await repository.deleteLayout(layout("abc"));

      expect(await layoutFile("abc").exists(), isFalse);
      expect(await repository.getAllValidLayouts(), builtins());
    });

    test('is a no-op for a missing document', () async {
      await repository.deleteLayout(layout("abc"));

      expect(await layoutFile("abc").exists(), isFalse);
    });

    test('clears the default preference of the deleted layout', () async {
      final saved = layout("abc");
      await repository.saveLayout(saved);
      await repository.setDefaultLayout(saved);

      expect((await repository.getDefaultLayout())?.id, "abc");

      await repository.deleteLayout(saved);

      expect(await repository.getDefaultLayout(), isNull);
      expect(await defaultPreference(), isNull);
    });
  });

  group('getDefaultLayout', () {
    test('returns null without a preference', () async {
      expect(await repository.getDefaultLayout(), isNull);
    });

    test('returns the preferred layout', () async {
      final saved = layout("abc");
      await repository.saveLayout(saved);
      await repository.setDefaultLayout(saved);

      expect(await repository.getDefaultLayout(), saved);
    });

    test('clears a preference whose document disappeared', () async {
      await repository.setDefaultLayout(layout("abc"));

      expect(await repository.getDefaultLayout(), isNull);
      expect(await defaultPreference(), isNull);
    });

    test('returns a built-in layout that has no document', () async {
      final builtin = LayoutsBuiltinSource.get().first;
      await repository.setDefaultLayout(builtin);

      expect((await repository.getDefaultLayout())?.id, builtin.id);
      expect(await defaultPreference(), builtin.id);
    });
  });
}
