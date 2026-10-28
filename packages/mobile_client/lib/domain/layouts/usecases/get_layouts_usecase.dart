import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';

class GetLayoutsUsecase {
  final ILayoutsRepository repository;

  const new(this.repository);

  /// Get list of [layouts] and [error] string to display to the UI.
  Future<({List<ControlLayout> layouts, String? error})> call() async {
    final (:layouts, :corruptLayouts) = await repository.getAllLayouts();

    final StringBuffer errorBuffer = StringBuffer();

    final errCount = corruptLayouts.length;
    if (errCount > 0) {
      errorBuffer.writeln(
        '$errCount layout${errCount == 1 ? " is" : "s are"} corrupted:',
      );

      for (var i = 0; i < errCount; i++) {
        final item = corruptLayouts[i];
        errorBuffer.write('${i + 1}. ');

        if (item.name != null) {
          errorBuffer.writeln(item.name!);
        } else if (item.id != null) {
          errorBuffer.writeln('id: ${item.id!}');
        } else {
          errorBuffer.writeln(item.filePath);
        }

        final reason = _describeCause(item.cause);
        if (reason != null) errorBuffer.writeln('   $reason');
      }
    }

    final errorString = errorBuffer.toString().trimRight();

    return (layouts: layouts, error: errorString.isEmpty ? null : errorString);
  }

  /// One-line explanation of why a layout failed to load.
  String? _describeCause(Object? cause) {
    if (cause == null) return null;

    if (cause is IncompleteLayoutException) {
      final first = cause.failedControls.first;
      final reason = first.reason.split("\n").first.trim();

      return '${cause.failedControls.length} control(s) failed to parse; '
          'first: [${first.index}] $reason';
    }

    final firstLine = cause.toString().split("\n").first.trim();
    return firstLine.isEmpty ? null : firstLine;
  }
}
