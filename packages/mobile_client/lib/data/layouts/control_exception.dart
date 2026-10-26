typedef ControlExceptionData = ({int index, String rawJson, String reason});

/// Thrown by `ControlLayout.fromJson` when one or more controls cannot be
/// parsed. Every failure is collected, so a single load reports all problems
/// at once instead of stopping at the first one.
class LayoutParseException implements Exception {
  final List<ControlExceptionData> failedControls;

  const LayoutParseException(this.failedControls);

  @override
  String toString() {
    final details = failedControls
        .map(
          (failure) =>
              '  [${failure.index}] ${failure.reason}\n'
              '    ${failure.rawJson}',
        )
        .join('\n');

    return 'LayoutParseException: ${failedControls.length} control(s) '
        'failed to parse:\n$details';
  }
}
