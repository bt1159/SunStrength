import 'dart:math';
import 'dart:ui';

import 'package:timezone/timezone.dart' as tz;



/// Encoded data for the solar path in the birds eye chart. Key parameters:
/// * [solarDataOffsets]- 2D location of solar path.  In other words, a birds
///   eye projection of the sun's apparent direction throughout a single day
/// * [solarDataStrengths]- relative strength of the sun throughout the same day
/// * [tzDateTime]- timezone-aware datetime for each of the other data points
typedef AzimuthChartData = ({
  Iterable<Offset> solarDataOffsets,
  Iterable<double> solarDataStrengths,
  Iterable<tz.TZDateTime> tzDateTime,
});


Offset getPerpendicularUnitVector(Offset p1, Offset p2) {
  final double dx = p2.dx - p1.dx;
  final double dy = p2.dy - p1.dy;

  final double distance = sqrt(dx * dx + dy * dy);

  // Prevent division by zero if the points are identical
  if (distance == 0.0) {
    return Offset.zero;
  }

  // Swap components, negate one, and divide by the distance
  return Offset(-dy / distance, dx / distance);
}

extension TZDateTimeOnHour on tz.TZDateTime {
  /// Simple boolean flag that describes whether a datetime is on-the-hour or
  /// not. Used to filter data points in order to only show those that are
  /// connected to an hourly label 
  bool get isOnTheHour {
    return this == tz.TZDateTime(location, year, month, day, hour);
  }
}