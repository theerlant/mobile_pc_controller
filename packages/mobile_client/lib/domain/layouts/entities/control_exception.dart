typedef ControlExceptionData = ({int index, String rawJson, String reason});

/// Failure when reading a layout file or converting its content to json.
///
/// [filePath] always identifies the offending file. When the document could be
/// decoded far enough, [id] and [name] identify the layout it claims to be.
///
/// [cause] keeps the underlying error (for example an
/// [IncompleteLayoutException]) so the UI can explain what is actually wrong
/// instead of only saying "corrupted".
class CorruptedLayoutException implements Exception {
  final String filePath;
  final String? id;
  final String? name;
  final Object? cause;

  const new(this.filePath, {this.id, this.name, this.cause});

  @override
  String toString() {
    final buffer = StringBuffer('CorruptedLayoutException: $filePath');
    if (id != null) buffer.write(' (id: $id)');
    if (name != null) buffer.write(' (name: $name)');
    if (cause != null) buffer.write('\n  cause: $cause');
    return buffer.toString();
  }
}

/// Failure when converting json layout map to a [ControlLayout].
/// Provides a list of [failedControls] for every failed parsed control unit.
class IncompleteLayoutException implements Exception {
  final String id;
  final String name;
  final List<ControlExceptionData> failedControls;

  const new(this.id, this.name, this.failedControls);

  @override
  String toString() {
    final details = failedControls
        .map(
          (failure) =>
              '  [${failure.index}] ${failure.reason}\n'
              '    ${failure.rawJson}',
        )
        .join('\n');

    return 'IncompleteLayoutException: ${failedControls.length} control(s) '
        'failed to parse\n'
        '  id: $id\n'
        '  name: $name\n'
        '$details';
  }
}
