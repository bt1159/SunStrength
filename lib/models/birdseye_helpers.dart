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

/// Method that takes two points and gives an offset that represents the unit
/// vector defining the direction perpendicular to the line between those two
/// points.
/// 
/// This is useful for locating a label for a path so that the label always
/// feels similarly located regardless of the direction of the path.
/// 
/// It can also be used to create "breaks" in a path (i.e., sections that appear
/// as gaps in a path, even a path that is curvilinear).  To do this, this
/// method can be used in conjunction with [SlarPathHourlyData].  If the path
/// goes through the point [SolarPathHourlyData.centerPoint] and this method was
/// used correctly such that the resulting unit vector is indeed at least nearly
/// perpendicular to the path at that point, this vector can be scaled by the
/// path width to get new beinning and end points for a line with the same color
/// as the app background.  The effect will be an apparent gap in the path.
/// 
/// The resulting direction vector/offset will always represent the direction
/// rotated 90 degrees from pos X to pos Y in Flutter, meaning from right to
/// down, when the intial vector goes from [p1] to [p2].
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

/// {@macro TZDateTimeOnHour}
extension TZDateTimeOnHour on tz.TZDateTime {
  /// {@template TZDateTimeOnHour}
  /// 
  /// Simple boolean flag that describes whether a datetime is on-the-hour or
  /// not. Used to filter data points in order to only show those that are
  /// connected to an hourly label
  ///
  /// {@endtemplate}
  bool get isOnTheHour {
    return this == tz.TZDateTime(location, year, month, day, hour);
  }
}


/// Simple class that defines the key information for a single data point along
/// the solar path as it is required by the BirdsEye widgets
class SolarPathHourlyData {
  const SolarPathHourlyData({
    required this.tzDateTime,
    required this.centerPoint,
    required this.normalVHat,
  });

  final tz.TZDateTime tzDateTime;
  final Offset centerPoint;
  final Offset normalVHat;
}
