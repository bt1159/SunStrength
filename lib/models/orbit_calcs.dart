/// 3D coordinates: All orbital calculations use the same 3D coordinate system
/// with the following definition:
/// * Origin: the center of the sun, which is assumed to be stationary.
/// * Positive X axis: Earth's perihelion
/// * Positive Y axis: perpindicular to Earth's perihelion with direction
///   defined by X axis, Z axis, and right-hand-rule.  As a result, at
///   perihelion, Earth's rotation vector +z.
/// * Positive Z axis: perpindicular to the Earth's orbital plane such that the
/// North Pole is pointing mostly along the positive Z axis.
library;

import 'dart:math';

import 'package:timezone/timezone.dart' as tz;
import 'package:vector_math/vector_math_64.dart';

import 'helpers.dart';

/// Angle of tilt of Earth's axis, in degrees.
///
/// This angle does not impact any calculations of Earth's orbit (e.g., mean
/// anomaly) around the sun.  It only impacts calculations that take into
/// account Earth's rotation around its own axis.
///
/// By convention, the direction of this tilt is exactly 90 degrees from the
/// Vernal Equinox, and this is tied to the global coordinate system used in
/// this app with longitude/argument of periapsis.
const double tiltDeg = 23.44;

/// Angle of tilt of Earth's axis, in radians.
///
/// See also, [tiltDeg].
final double tilt = radians(tiltDeg);

/// Earth's orbital aphelion distance in km (i.e., distance from sun when
/// furthest from it).
const double rA = 152097701;

/// Earth's orbital perihelion distance in km (i.e., distance from sun when
/// closest to it).
const double rP = 147098290;

/// Earth's orbital eccentricity
final double eccen = (rA - rP) / (rA + rP);

/// Mean longitude of Earth at J2000 in degrees
///
/// {@macro MA}
const double lMeanJ2000Deg = 100.46435;

/// Mean longitude of Earth at J2000 in radians
final double lMeanJ2000 = radians(lMeanJ2000Deg);

/// Longitude of perihelion at J2000 in degrees.  This is the geometric angle
/// between the +X axis (i.e., Earth's perihelion) and the first point of Ares,
/// (i.e., Earth's ascending node).  The first point of Ares is the stellar
/// direction from the center of the Earth to the center of the Sun when Earth
/// hits its Vernal Equinox.  Given that, the direction of the first point of
/// Ares actually defines the vector from the sun to the Earth at the Autumnal
/// Equinox.
///
///
/// With this value, any angle measured from the ascending node (i.e., a
/// longitude) can be converted to an anomaly (i.e., measured from perihelion).
const double lPeriDeg = 102.93735;

/// Longitude of perihelion at J2000 in radians.  This is the geometric angle
/// between the +X axis (i.e., Earth's perihelion) and the first point of Ares,
/// (i.e., Earth's ascending node).  The first point of Ares is the stellar
/// direction from the center of the Earth to the center of the Sun when Earth
/// hits its Vernal Equinox.  Given that, the direction of the first point of
/// Ares actually defines the vector from the sun to the Earth at the Autumnal
/// Equinox.
///
///
/// With this value, any angle measured from the ascending node (i.e., a
/// longitude) can be converted to an anomaly (i.e., measured from perihelion).
///
/// Note: It may seem counter intuitive but even though longitude of perihelion
/// is a measure of an actual, phyiscal angle, it can still be used to convert
/// between mean longitude and mean anomaly.  That is because mean anomaly is
/// NOT technically the time-fraction of a body's orbit since it passed the
/// first point of Ares. Since mean anomaly and true anomaly progress at
/// different rates, the mean longitude is actually defined strictly as the mean
/// anomaly minus the longitude or perihelion.  This means that, when Earth
/// passes the First Point of Ares, its true longitude is 0 while its mean
/// longitude is 1.92 degrees.
final double lPeri = radians(lPeriDeg);

/// Mean anomaly at epoch in radians
///
/// {@macro MA}
final double meanAnomalyJ2000 = lMeanJ2000 - lPeri;

/// Earth rotation angle at J2000 relative to first point of Area/ascending Node
/// in radians
final double eraJ2000FPA = 4.89496121282376;

/// Earth's average radius in km
const double rEarth = 6371;

/// Technically, this is the number of solar days (i.e., 24 hour periods) it
/// takes Earth to complete one full orbit around the sun.  Note that this is
/// NOT the number of times the Earth has actually, physically rotated around
/// its axis during that time (i.e., relative to the stars).  One complete,
/// physical rotation (i.e., relative to the stars) is called one sidereal day.
/// There is exactly one more sidereal day than solar days in a complete orbit.
/// This is because we measure a 24 hour period as the time it takes a point on
/// Earth's surface to rotate such that the sun returns to the same point (or,
/// technically the same right ascension), but because of Earth's revolution,
/// the Earth has already rotated more than one complete rotation around its
/// axis in that time.
const double solarDaysPerCompleteOrbit = 365.242190402;

/// Number of times Earth physically rotates around its axis per complete orbit
/// around the sun.  This is actually the number of 24-hour periods in a
/// complete orbit plus one.
final double siderealDaysPerCompleteOrbit = solarDaysPerCompleteOrbit + 1;

/// Ratio of sideareal day length to solar day length
final double siderealDaysPerSolarDay =
    siderealDaysPerCompleteOrbit / solarDaysPerCompleteOrbit;

/// Mathematically maximum solar strength on Earth at sea level at the equator.
/// This value is used as the denominator for relative solar strength values
/// throughout the app.
final num maxRelativeSolarStrengthAtEquator = pow(0.7, pow(1, 0.678));

/// 3D transformation matrix to convert from an Earth-centric coordinate system
/// to the heliocentric coordinate system used in the rest of the file.
///
/// The Earth-centric coordinate system referenced by input vectors is defined
/// as follows:
/// * Origin: center of the Earth
/// * Pos X axis: the point on the equator that points to the first point of
///   Ares.  This may seem strange, but that is because Earth-centric vectors
///   that start with a definition using latitude and longitude are then
///   modified with the instantaneous Earth Rotation Angle (which is the angle
///   between the current direction of the Prime Meridian and the first point of
///   Ares) prior to being transformed with this matrix.  If ERA is zero, the
///   Pos X axis is indeed the prime meridian.
/// Pos Z axis: the direction of the North Pole
/// Pos Y axis: defined via the right hand rule from X and Z
final Matrix3 earthAxisOrientation =
    Matrix3.rotationZ(-lPeri) * Matrix3.rotationX(-tilt);

/// Nine extracted matrix values of [earthAxisOrientation]
final double m00 = earthAxisOrientation.entry(0, 0);
final double m01 = earthAxisOrientation.entry(0, 1);
final double m02 = earthAxisOrientation.entry(0, 2);

final double m10 = earthAxisOrientation.entry(1, 0);
final double m11 = earthAxisOrientation.entry(1, 1);
final double m12 = earthAxisOrientation.entry(1, 2);

final double m20 = earthAxisOrientation.entry(2, 0);
final double m21 = earthAxisOrientation.entry(2, 1);
final double m22 = earthAxisOrientation.entry(2, 2);

/// Normalized vector from center of the Earth to the North Pole.  Used to
/// calculate solar azimuth angle.  Note that the Earth's axis tilts towards the
/// First Point of Ares and not the coordinate system's +X axis.  That is why it
/// is then rotated about the z axis using the longitude of perihelion.
final Vector3 reNorthPole = Vector3(m02, m12, m22);

/// The actual function used to trigger the full year's orbital and solar
/// calculations given the provided inputs.
///
/// This function calculates some values that describe the context of the
/// calculations and set up the instant-by-instant calculations later on.  The
/// main parameter created is [hOffsetsFromJ2000] which is an [Iterable] that
/// defines how much time, in hours, has passed since J2000 for each instant
/// that will get an [OrbSolValues] object in the output.  It essentially acts
/// both to give those calculations their unique mathematical input and to
/// define an [Iterable] with the correct length so that [hOffsetsFromJ2000.map]
/// can be used to perform all the orbital and solar strength calculations for
/// each instant with a single pass.
///
/// This function explicitly uses an [Iterable] to store the instant-specific
/// data rather than a [List] in order to let Dart optimize calculation overhead
/// and memory usage.  In other words, doing this lets Dart define the many
/// calculations requuired for each parameter for each instant in this step but
/// then only actually execute those many functions when they are needed, and
/// all at once.
Iterable<OrbSolValues> calculateOrbSolValuesIter({
  required OrbSolInputs inputs,
  // required double k,
  // required double h,
  // required num lat,
  // required num lon,
  // required tz.Location timeZone,
  // required int year,
}) {
  /// The convention should be that lat and lon are in degrees while latRad and
  /// lonRad are in radians
  final double latRad = radians(inputs.lat.toDouble());

  /// The convention should be that lat and lon are in degrees while latRad and
  /// lonRad are in radians
  final double lonRad = radians(inputs.lon.toDouble());

  /// Midnight Jan first in the year provided and the timezone provided.
  final tz.TZDateTime dateTime0 = tz.TZDateTime(inputs.timeZone, inputs.year, 1, 1, 0, 0, 0);

  /// Number of days in the year provided (i.e., is it a leap year)
  final int nDays = isLeapYear(inputs.year) ? 366 : 365;

  /// Number of hours between J2000 and dateTime0
  final int initialHOffsetFromJ2000 = dateTime0.difference(date0J2000).inHours;

  /// List of offsets in hours from J2000 for each 15-minute interval of the
  /// year provided
  final Iterable<double> hOffsetsFromJ2000 = Iterable.generate(
    nDays * 24 * 4,
    (i) => initialHOffsetFromJ2000 + i / 4,
  );

  /// Calculation helper that runs some calculations now that only depend on
  /// latitude and longitude and then performs the rest required to calculate
  /// the unit Earth Radius vector when the instantaneous values are available.
  final EarthLocationProjector earthLocationProjector = EarthLocationProjector(
    latRad: latRad,
    lonRad: lonRad,
  );

  /// The output of this method is created in a single step using
  /// hOffsetsFromJ2000.map.  Any parameter that will be part of a resulting
  /// [OrbSolValues] but is needed also to calculate other output parameters
  /// is calculated first, before actually defining the [OrbSolValues] object.
  ///
  /// For code readability, each of the key parameters is calculated via a
  /// seperate function, which is defined outside this scope but called here.
  final Iterable<OrbSolValues> output = hOffsetsFromJ2000.map((
    hOffsetFromJ2000,
  ) {
    final tz.TZDateTime tzDateTime = calculateTZDateTime(
      dateTime0,
      initialHOffsetFromJ2000,
      hOffsetFromJ2000,
    );
    final double earthRotationAngle = calculateReducedEarthRotationAngle(
      hOffsetFromJ2000,
    );
    final double meanAnomaly = calculateMeanAnomaly(hOffsetFromJ2000);
    final double eccentricAnomaly = calculateEccentricAnomaly(meanAnomaly);
    final double trueAnomaly = calculateTrueAnomaly(eccentricAnomaly);
    final double orbitalRadiusMag = calculateOrbitalRadiusMag(trueAnomaly);

    final Vector3 unitEarthRadius = earthLocationProjector
        .computeUnitRadiusVector(earthRotationAngle);
    final Vector3 earthRadius = unitEarthRadius * rEarth;
    final Vector3 orbitalRadius = calculateOrbitalRadius(
      orbitalRadiusMag,
      trueAnomaly,
    );

    final double solarElevationAngle = calculateSolarElevationAngle(
      orbitalRadius: orbitalRadius,
      earthRadius: earthRadius,
      unitEarthRadius: unitEarthRadius,
    );

    final double solarAzimuthAngle = calculateSolarAzimuthAngle(
      orbitalRadiusVector: orbitalRadius,
      unitEarthRadius: unitEarthRadius,
      latitude: latRad,
    );

    final double solarStrengthsLocalRelativeToGlobalMax =
        calculateSolarStrengthRelativeToGlobalMax(
          solarElevationAngle: solarElevationAngle,
          k: inputs.k,
          h: inputs.h,
        );

    final OrbSolValues output = OrbSolValues(
      tzDateTime: tzDateTime,
      hOffsetFromJ2000: hOffsetFromJ2000,
      earthRotationAngle: earthRotationAngle,
      meanAnomaly: meanAnomaly,
      eccentricAnomaly: eccentricAnomaly,
      trueAnomaly: trueAnomaly,
      orbitalRadiusMag: orbitalRadiusMag,
      orbitalRadius: orbitalRadius,
      earthRadius: earthRadius,
      solarElevationAngle: solarElevationAngle,
      solarAzimuthAngle: solarAzimuthAngle,
      solarStrengthsLocalRelativeToGlobalMax:
          solarStrengthsLocalRelativeToGlobalMax,
    );
    return output;
  });

  return output;
}

/// A function that recalculates the full year's worth of [OrbSolValues] but
/// focuses only on the parameter(s) impacted when changing the k value.  This
/// way, when the user updates the k value only, this function can create a new
/// [Iterable] of [OrbSolValues] without having to repeat numerous calculations
/// needlessly.
Iterable<OrbSolValues> recalculateOrbSolValuesIterNewK({
  required double k,
  required double h,
  required Iterable<OrbSolValues> oldValues,
}) {
  final Iterable<OrbSolValues> newValues = oldValues.map((e) {
    final double updatedSolarStrengthRelativeToGlobalMax =
        calculateSolarStrengthRelativeToGlobalMax(
          k: k,
          solarElevationAngle: e.solarElevationAngle,
          h: h,
        );
    return e.copyWith(
      solarStrengthsLocalRelativeToGlobalMax:
          updatedSolarStrengthRelativeToGlobalMax,
    );
  });
  return newValues;
}

/// A function used to get a timezone-aware datetime for an instant during the
/// year in question.  The inputs [dateTime0] and [initialHOffsetFromJ2000] are
/// both calculated when the year's worth of data was initally created.  Using
/// only [hOffsetFromJ2000], which is a double, this function creates a
/// [tz.TZDateTime].
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
tz.TZDateTime calculateTZDateTime(
  tz.TZDateTime dateTime0,
  int initialHOffsetFromJ2000,
  double hOffsetFromJ2000,
) {
  final double thisHOffset = hOffsetFromJ2000 - initialHOffsetFromJ2000;
  final int thisHOffsetHours = thisHOffset.toInt();
  final int thisHOffsetMinutes = ((thisHOffset - thisHOffsetHours) * 60)
      .toInt();
  final int thisHOffsetSeconds =
      ((thisHOffset - thisHOffsetHours - (thisHOffsetMinutes / 60)) * 3600)
          .toInt();
  return dateTime0.add(
    Duration(
      hours: thisHOffsetHours,
      minutes: thisHOffsetMinutes,
      seconds: thisHOffsetSeconds,
    ),
  );
}

/// Calculates the angle between the first point of Ares and Earth's prime
/// meridian at any point in time, in radians.  Note that this is NOT measured
/// from the global X axis.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
double calculateReducedEarthRotationAngle(double hOffsetFromJ2000) {
  final double solarDaysSinceJ2000 = hOffsetFromJ2000 / 24;
  final double siderealDaysSinceJ2000 =
      solarDaysSinceJ2000 * siderealDaysPerSolarDay;
  final double radiansEarthRotationSinceJ2000 = siderealDaysSinceJ2000 * 2 * pi;
  final double currentEarthRotAngle =
      radiansEarthRotationSinceJ2000 + eraJ2000FPA;
  return currentEarthRotAngle.remainder(2 * pi);
}

/// Calculates Earth's mean anomaly in radians for any instant in time given how
/// many hours have passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
///
/// {@macro MA}
double calculateMeanAnomaly(double hOffsetFromJ2000) =>
    (meanAnomalyJ2000 +
            (2 * pi) * (hOffsetFromJ2000 / (solarDaysPerCompleteOrbit * 24)))
        .remainder(2 * pi);

/// Calculates Earth's eccentric anomaly in radians for any instant in time
/// given how many hours have passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
///
/// {@macro EA}
double calculateEccentricAnomaly(double meanAnomaly) =>
    newtonRaphson(meanAnomaly: meanAnomaly);

/// Calculates Earth's true anomaly in radians for any instant in time given how
/// many hours have passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
///
/// {@macro TA}
double calculateTrueAnomaly(double eccentricAnomaly) =>
    2 * atan(sqrt(rA / rP) * tan(eccentricAnomaly / 2));

/// Calculates Earth's orbital radius as a scalar value, i.e., the distance
/// between it and the sun, for any instant in time given how many hours have
/// passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
double calculateOrbitalRadiusMag(double trueAnomaly) =>
    2 * rA * rP / (rA * (1 + cos(trueAnomaly)) + rP * (1 - cos(trueAnomaly)));

Vector3 calculateOrbitalRadius(double rMag, double trueAnomaly) =>
    Vector3(rMag * cos(trueAnomaly), rMag * sin(trueAnomaly), 0);

/// Method that calculates the azimiuth angle of the sun, in other words, the
/// angle around an observer's location, somewhere on Earth, from North in a
/// clockwise direction to the location of the sun projected onto the Earth's
/// surface (i.e., the compass direction towards the sun).
///
/// * [orbitalRadiusVector]: The instantaneous 3D vector from the center of the
/// Sun to the center of the Earth.
/// * [earthRadiusVector]: The instantaneous 3D vector from the center of the
/// Earth to the observer.  The magnititude is always equal to the radius of the
/// Earth, but vector also encodes the relative location of the observer and the
/// Earth.
double calculateSolarAzimuthAngle({
  required Vector3 orbitalRadiusVector,
  required Vector3 unitEarthRadius,
  required double latitude,
}) {
  final Vector3 unnormalizedLocalEast = reNorthPole.cross(unitEarthRadius);
  final Vector3 unnormalizedLocalNorth =
      reNorthPole - unitEarthRadius * sin(latitude);
  final double eastComponent = (-orbitalRadiusVector).dot(
    unnormalizedLocalEast,
  );
  final double northComponent = (-orbitalRadiusVector).dot(
    unnormalizedLocalNorth,
  );
  final double azimthAngleRaw = atan2(eastComponent, northComponent);
  final double azimuthAngle = azimthAngleRaw > 0
      ? azimthAngleRaw
      : 2 * pi + azimthAngleRaw;
  return azimuthAngle;
}

double calculateSolarElevationAngle({
  required Vector3 orbitalRadius,
  required Vector3 earthRadius,
  required Vector3 unitEarthRadius,
}) {
  final Vector3 sunlightToEarthLocation = orbitalRadius + earthRadius;
  final double sinElevation =
      -unitEarthRadius.dot(sunlightToEarthLocation) /
      (sunlightToEarthLocation.length);
  final double elevationAngle = asin(sinElevation.clamp(-1.0, 1.0));
  return elevationAngle;
}

double calculateSolarStrengthRelativeToGlobalMax({
  required double solarElevationAngle,
  required double k,
  required double h,
}) {
  if (solarElevationAngle <= 0) return 0;
  final double airMassSeaLevel =
      1 /
      (cos(pi / 2 - solarElevationAngle) +
          0.50572 *
              pow(96.07995 - degrees(pi / 2 - solarElevationAngle), -1.6364));
  final double localSolarStrengthFactor = airMassSeaLevel >= 38
      ? 0
      : exp(-k * airMassSeaLevel * exp(-h / 8.5));
  final double globalMax = exp(-k);
  final double solarStrengthsLocalRelativeToGlobalMax =
      localSolarStrengthFactor / globalMax;
  return solarStrengthsLocalRelativeToGlobalMax;
}

// This is super dangerous because I am creating a loop that will NEVER end if
// no root is found.  I am intententionally letting this go here and intend to
// protect against this at a higher level somehow.  Since this is going to
// run SO MUCH, I want to keep this is light as possible. Performance
// improvement would be to code the function and prime function right in instead
// of passing them.
double newtonRaphson({required double meanAnomaly}) {
  double func(guess) => guess - eccen * sin(guess) - meanAnomaly;
  double funcPrime(guess) => 1 - eccen * cos(guess);
  double currentGuess = meanAnomaly;

  //For now, use this checking logic, but I can probably just pick a constant
  //number of times to run this and get a good enough value.
  while (true) {
    final double prevGuess = currentGuess;
    currentGuess =
        currentGuess - (func(currentGuess) / funcPrime(currentGuess));
    if ((currentGuess - prevGuess).abs() <= 0.000001) break;
  }

  return currentGuess;
}

// This is super dangerous because I am creating a loop that will NEVER end if
// no root is found.  I am intententionally letting this go here and intend to
// protect against this at a higher level somehow.  Since this is going to
// run SO MUCH, I want to keep this is light as possible. Performance
// improvement would be to code the function and prime function right in instead
// of passing them.
double newtonRaphsonInDirect({
  required double Function(double) func,
  required double Function(double) funcPrime,
  double? initialGuess,
}) {
  double currentGuess = initialGuess ?? 0;

  //For now, use this checking logic, but I can probably just pick a constant
  //number of times to run this and get a good enough value.
  while (true) {
    final double prevGuess = currentGuess;
    currentGuess =
        currentGuess - (func(currentGuess) / funcPrime(currentGuess));
    if ((currentGuess - prevGuess).abs() <= 0.000001) break;
  }

  return currentGuess;
}

/// This class optimizes the calculation process for the unit Earth radius
/// vector. It does this be allowing whatever calculation components only depend
/// on latitude and longitude to be calculated upon instantiation, which is
/// intended to occur prior to the instant-by-instant mapped calculations.
/// Then, inside the instant-by-instant map, the [computeUnitRadiusVector]
/// method references those values and adds the calculation components that are
/// different for each instant.
class EarthLocationProjector {
  EarthLocationProjector({required double latRad, required double lonRad})
    : _rx0 = cos(latRad) * cos(lonRad),
      _ry0 = cos(latRad) * sin(lonRad),
      _zTermX = m02 * sin(latRad),
      _zTermY = m12 * sin(latRad),
      _zTermZ = m22 * sin(latRad);

  final double _rx0;
  final double _ry0;

  // Since Earth's rotation around its own Z-axis doesn't change the local Z
  // coordinate (sinLat), its contribution to the final 3D vector is constant
  // for the entire 30,000-step batch.
  final double _zTermX;
  final double _zTermY;
  final double _zTermZ;

  // ==========================================================================
  // 3. PER-TIME-STEP CALCULATION (Called ~30,000 times per batch)
  // ==========================================================================
  Vector3 computeUnitRadiusVector(double eraRad) {
    final double cosERA = cos(eraRad);
    final double sinERA = sin(eraRad);

    // Step 1: Rotate surface vector around Earth's local Z-axis by ERA
    final double rx1 = _rx0 * cosERA - _ry0 * sinERA;
    final double ry1 = _rx0 * sinERA + _ry0 * cosERA;

    // Step 2: Apply precomputed axial tilt + North Pole orientation
    return Vector3(
      m00 * rx1 + m01 * ry1 + _zTermX,
      m10 * rx1 + m11 * ry1 + _zTermY,
      m20 * rx1 + m21 * ry1 + _zTermZ,
    );
  }
}
