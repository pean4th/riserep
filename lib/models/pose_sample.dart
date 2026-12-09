class BodyPoint {
  const BodyPoint(this.x, this.y, [this.confidence = 1]);
  final double x, y, confidence;
}

/// Coordinates use image axes. All angle checks are translation/scale independent.
class PoseSample {
  const PoseSample(this.points);

  /// ML Kit may estimate landmarks beyond the image; those are not visible.
  factory PoseSample.inFrame(
    Map<String, BodyPoint> points, {
    required double width,
    required double height,
  }) => PoseSample({
    for (final entry in points.entries)
      entry.key:
          entry.value.x.isFinite &&
              entry.value.y.isFinite &&
              entry.value.x >= 0 &&
              entry.value.x < width &&
              entry.value.y >= 0 &&
              entry.value.y < height
          ? entry.value
          : BodyPoint(entry.value.x, entry.value.y, 0),
  });

  final Map<String, BodyPoint> points;
  bool visible(List<String> names, {double minimumConfidence = .65}) =>
      names.every(
        (n) => points[n] != null && points[n]!.confidence >= minimumConfidence,
      );
}
