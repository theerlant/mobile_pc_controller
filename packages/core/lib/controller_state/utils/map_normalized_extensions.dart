extension MapNormalizedExtensions on double {
  /// Map normalized [value] (0 to 1) to new range with [maxValue].
  /// Input value clamped automatically.
  int mapNormalized(int maxValue) {
    return (clamp(0, 1) * maxValue).round();
  }

  /// Map bipolar normalized [value] (-1 to 1)
  /// to new range of [minValue] to [maxValue].
  /// Input value clamped automatically.
  int mapBipolarNormalized(int minValue, int maxValue) {
    final clamped = clamp(-1, 1);

    return (clamped * (clamped < 0 ? (minValue * -1) : maxValue)).round();
  }
}
