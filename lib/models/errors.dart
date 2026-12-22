/// {@template InvalidPixelWidth}
///
/// Custom [Exception] thrown when the number of data points in a year's worth
/// of data is not a multiple of the width of an intended image in pixels.
///
/// It should work as follows, for example: there are 35,040 data points in a
/// year's worth of data, and a certain chart is intended to be 365 pixels wide.
/// That passes and would suggest that there are [dataPointsPerDay] data points per day.
///
///  {@endtemplate}
class InvalidPixelWidth implements Exception {
  final String message;
  final int pixelWidth;
  final int iterableLength;

  /// {@macro InvalidPixelWidth}
  InvalidPixelWidth({
    required this.pixelWidth,
    required this.iterableLength,
    this.message = '',
  });

  @override
  String toString() {
    return 'InvalidPixelWidth: ${message == '' ? '' : '$message, '} pixelWidth: $pixelWidth, iterableLength: $iterableLength';
  }
}
