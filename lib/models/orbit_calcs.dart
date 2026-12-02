//Fix: I have some real problems in the math now.  I was trying to clean some
//things up, particularly regarding longitudes, anomalies, etc.  Then, I tried
//to clarify the coordinate system.  I thought I found two problems (using
//Gemini): in reNorthPole and ERA, I was acting as though the X axis was the
//First Point of Ares (or maybe the winter soltice), but it is actually the
//perihelion.  Not much of difference.  Since then, though, Gemini has gone back
//and forth multiple times with how to fix those things.  When should I subtract
//or add lPeri, when to rotate by tilt axis-angle, when to add/subract pi/2,
//etc.  Now, everything is off about 1:15 which acutally does seem to correspond
//to about 25.9 deg, which is 2 X the 12.9 degrees I am trying to adjust for.
//So, somehow I have a sign flipped or something.  I just need to step through
//these things myself and maybe also look at the last working version of the math.

/// 3D coordinates: All orbital calculations use the same 3D coordinate system
/// with the following definition:
/// *   Origin: the center of the sun, which is assumed to be
/// stationary.
/// * Positive X axis: Earth's perihelion
/// * Positive Y axis: perpindicular to Earth's perihelion with direction
///   defined by X axis, Z axis, and right-hand-rule.  As a result, at
///   perihelion, Earth's rotation vector +z.
/// * Positive Z axis: perpindicular to the Earth's orbital
/// plane and such that the North Pole is pointing mostly along the positive Z
/// axis.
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

/// Earth's orbital aphelion distance in km
const double rA = 152097701;

/// Earth's orbital perihelion distance in km
const double rP = 147098290;

/// Earth's orbital eccentricity
final double eccen = (rA - rP) / (rA + rP);

/// Mean longitude of Earth at J2000 in degrees
///
/// {@macro MA}
const double lMeanDeg = 100.46435;

/// Mean longitude of Earth at J2000 in radians
final double lMean = radians(lMeanDeg);

/// Longitude of perihelion at J2000 in degrees.  This is the geometric angle
/// between the +X axis (i.e., the vernal equinox) and Earth's perihelion.  With
/// this value, any angle measured from vernal equinox (i.e., a longitude) can
/// be converted to an anomaly (i.e., measured from perihelion).
const double lPeriDeg = 102.93735;

/// Longitude of perihelion at J2000 in radians.  This is the geometric angle
/// between the +X axis (i.e., Earth's perihelion) and the vernal equinox.  With
/// this value, any physical angle measured from vernal equinox (i.e., a
/// longitude) can be converted to a true anomaly (i.e., measured from
/// perihelion).
///
/// Note: mean longitude numbers given can also be converted to mean anomaly
/// using this value.  In that case, the mean longitude is NOT technically the
/// time-fraction of a body's orbit since it passed the first point of Ares.
/// Since mean anomaly and true anomaly progress at different rates, the mean
/// longitude is actually defined strictly as the mean anomaly - the longitude
/// or perihelion.  This means that, when Earth passes the First Point of Ares,
/// its true longitude is 0 while its mean longitude is 1.92 degrees.
final double lPeri = radians(lPeriDeg);

/// Mean anomaly at epoch in radians
///
/// {@macro MA}
final double tMeanAnomalyAtEpoch = lMean - lPeri;

/// Earth rotation angle at J2000 relative to Vernal Equinox in radians
final double eraJ2000VE = 4.89496121282376;

/// Earth's average radius in km
const double rEarth = 6371;

/// Technically, this is the number of days (i.e., 24 hour periods) it takes
/// Earth to revolve one complete rotation around the sun.  Note that, this is
/// NOT the number of times the Earth has actually rotated around its axis
/// during that time.  That would be this number plus one.  This is because we
/// measure a 24 hour period as the time it takes a point on Earth's surface to
/// rotate such that the sun returns to the same point (or, technically right
/// ascension), but because of Earth's revolution, the Earth has already rotated
/// more than one complete rotation around its axis in that time.
const double yearLength = 365.242190402;

/// Elevation to use in calculations.  This could later be made dynamic and
/// looked up by lat/lon.
const double h1 = 0;

/// Mathematically maximum solar strength on Earth at 0 elevation and at the
/// equator. This value is used as the denominator for relative solar strength
/// values throughout the app.
final num maxRelativeSolarStrengthAtEquator = pow(0.7, pow(1, 0.678));

/// Vector from center of the Earth to the North Pole.  Used to calculate solar
/// azimuth angle.  Note that the Earth's axis tilts towards the First Point of
/// Ares and not the coordinate system's +X axis.  That is why it is then
/// rotated about the z axis using the longitude of perihelion.
final Vector3 reNorthPole = Quaternion.axisAngle(
  Vector3(0, 0, 1),
  pi / 2 - lPeri,
).rotated(Vector3(rEarth * sin(tilt), 0, rEarth * cos(tilt)));

// Vector3(rEarth * sin(tilt), 0, rEarth * cos(tilt));

/// The actual function used to trigger the full year's orbital and solar
/// calculations given the provided inputs.
///
/// This function calculates some values that describe the context of the
/// calculations and set up the instant-by-instant calculations later on.  The
/// main parameter created is [hOffsetsFromJ2000] which is an [Iterable]
/// that defines how much time, in hours, has passed since J2000 for each
/// instant that will get an [OrbSolValues] object in the output.  It
/// essentially acts both to give those calculations their key, unique
/// mathematical input and to define an [Iterable] with the correct length so
/// that [hOffsetsFromJ2000.map] can be used to perform all the orbital and
/// solar strength calculations for each instant with a single pass.
///
/// This function explicitly uses [Iterable] objets to store the
/// instant-specific data rather than a [List] in order to let Dart optimize
/// calculation overhead and memory usage.  In other words, do this lets Dart
/// define the many calculations requuired for each parameter for each instant
/// in this step but then only actually execute those many functions when they
/// are needed, and all at once.
Iterable<OrbSolValues> calculateOrbSolValuesIter({
  required double k,
  required double h,
  required num lat,
  required num lon,
  required tz.Location timeZone,
  required int year,
}) {
  /// The convention should be that lat and lon are in degrees while latRad and
  /// lonRad are in radians
  final double latRad = radians(lat.toDouble());

  /// The convention should be that lat and lon are in degrees while latRad and
  /// lonRad are in radians
  final double lonRad = radians(lon.toDouble());

  /// Midnight Jan first in the year provided and the timezone provided.
  final tz.TZDateTime dateTime0 = tz.TZDateTime(timeZone, year, 1, 1, 0, 0, 0);

  /// Number of days in the year provided (i.e., is it a leap year)
  final int nDays = isLeapYear(year) ? 366 : 365;

  /// Number of hours between J2000 and dateTime0
  final int initialHOffsetFromJ2000 = dateTime0.difference(date0J2000).inHours;

  /// List of offsets in hours from J2000 for each 15-minute interval of the
  /// year provided
  final Iterable<double> hOffsetsFromJ2000 = Iterable.generate(
    nDays * 24 * 4,
    (i) => initialHOffsetFromJ2000 + i / 4,
  );

  /// The output of this method is created in a single step using
  /// hOffsetsFromJ2000.map.  Any parameter that will be part of a resulting
  /// [OrbSolValues] but is needed also to calculation other output parameters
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
    final double earthRotationAngle = calculateERA(hOffsetFromJ2000);
    final double meanAnomaly = calculateMeanAnomaly(hOffsetFromJ2000);
    final double eccentricAnomaly = calculateEccentricAnomaly(meanAnomaly);
    final double trueAnomaly = calculateTrueAnomaly(eccentricAnomaly);
    final double orbitalRadiusMag = calculateOrbitalRadiusMag(trueAnomaly);
    final Vector3 earthRadius = calculateEarthRadius(
      latRad: latRad,
      lonRad: lonRad,
      earthRotationAngle: earthRotationAngle,
    );
    final Vector3 orbitalRadius = calculateOrbitalRadius(
      orbitalRadiusMag,
      trueAnomaly,
    );
    final double solarElevationAngle = calculateSolarElevationAngle(
      latRad: latRad,
      lonRad: lonRad,
      earthRotationAngle: earthRotationAngle,
      trueAnomaly: trueAnomaly,
      orbitalRadiusMag: orbitalRadiusMag,
      orbitalRadius: orbitalRadius,
      earthRadius: earthRadius,
    );
    final double solarAzimuthAngle = calculateSolarAzimuthAngle(
      latRad: latRad,
      lonRad: lonRad,
      earthRotationAngle: earthRotationAngle,
      trueAnomaly: trueAnomaly,
      orbitalRadiusMagnitude: orbitalRadiusMag,
      orbitalRadiusVector: orbitalRadius,
      earthRadiusVector: earthRadius,
    );
    final double solarStrengthsLocalRelativeToGlobalMax =
        calculateSolarStrengthRelativeToGlobalMax(
          solarElevationAngle: solarElevationAngle,
          k: k,
          h: h,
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

  if (kDebugMode) {
    final int firstSolticeDayIndex = output.indexed
        .firstWhere(
          (element) =>
              element.$2.tzDateTime.month == 6 &&
              element.$2.tzDateTime.day == 21,
        )
        .$1;
    final List<OrbSolValues> solticeDaySubList = output.toList().sublist(
      firstSolticeDayIndex,
      firstSolticeDayIndex + 96,
    );
    final timeStringFirstLight = solticeDaySubList
        .firstWhere((element) => element.solarElevationAngle > 0.0001)
        .tzDateTime
        .toString();
    final timeStringLastLight = solticeDaySubList
        .lastWhere((element) => element.solarElevationAngle > 0.0001)
        .tzDateTime
        .toString();
    print(
      'timeStringFirstLight: $timeStringFirstLight, timeStringLastLight: $timeStringLastLight',
    );

    final int firstTodayDayIndex = output.indexed
        .firstWhere(
          (element) =>
              element.$2.tzDateTime.month == 12 &&
              element.$2.tzDateTime.day == 2,
        )
        .$1;
    final List<OrbSolValues> todayDaySubList = output.toList().sublist(
      firstTodayDayIndex,
      firstTodayDayIndex + 96,
    );
    final timeStringFirstLightToday = todayDaySubList
        .firstWhere((element) => element.solarElevationAngle > 0.0001)
        .tzDateTime
        .toString();
    final timeStringLastLightToday = todayDaySubList
        .lastWhere((element) => element.solarElevationAngle > 0.0001)
        .tzDateTime
        .toString();
    print(
      'timeStringFirstLightToday: $timeStringFirstLightToday, timeStringLastLightToday: $timeStringLastLightToday',
    );
  }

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

/// Calculates Earth rotation angle, ERA, in radians for any instant in time,
/// given how many hours have passed since J2000.  By convention, ERA is
/// relative to the first point of Ares.  That means that the x Axis is not 0
/// degrees.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
double calculateERA(double hOffsetFromJ2000) =>
    (2 * pi * (yearLength + 1) / yearLength * (hOffsetFromJ2000 / 24) +
            eraJ2000VE)
        .remainder(2 * pi);

/// Calculates Earth's mean anomaly in radians for any instant in time given how
/// many hours have passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
///
/// {@macro MA}
double calculateMeanAnomaly(double hOffsetFromJ2000) =>
    (tMeanAnomalyAtEpoch + (2 * pi) * (hOffsetFromJ2000 / (yearLength * 24)))
        .remainder(2 * pi);

/// Calculates Earth's eccentric anomaly in radians for any instant in time
/// given how many hours have passed since J2000.
///
/// This is primarily intended to be called from inside
/// [calculateOrbSolValuesIter] when mapping the output.
///
/// {@macro EA}
double calculateEccentricAnomaly(double meanAnomaly) => newtonRaphson(
  func: (guess) => guess - eccen * sin(guess) - meanAnomaly,
  funcPrime: (guess) => 1 - eccen * cos(guess),
  initialGuess: meanAnomaly,
);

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

Vector3 calculateEarthRadius({
  required double latRad,
  required double lonRad,
  required double earthRotationAngle,
}) {
  final double tiltAzimuth = pi / 2 - lPeri;
  final double spinAngle = earthRotationAngle + lonRad - pi / 2;
  final relativeToAres = Vector3(
    rEarth * cos(latRad) * cos(tilt) * cos(spinAngle) +
        rEarth * sin(latRad) * sin(tilt),
    rEarth * cos(latRad) * sin(spinAngle),
    -rEarth * cos(latRad) * sin(tilt) * cos(spinAngle) +
        rEarth * sin(latRad) * cos(tilt),
  );
  return Quaternion.axisAngle(
    Vector3(0, 0, 1),
    tiltAzimuth,
  ).rotated(relativeToAres);
}

Vector3 calculateOrbitalRadius(double rMag, double trueAnomaly) =>
    Vector3(rMag * cos(trueAnomaly), rMag * sin(trueAnomaly), 0);

double calculateSolarElevationAngleTrig({
  required double latRad,
  required double lonRad,
  required double earthRotationAngle,
  required double trueAnomaly,
  required double orbitalRadiusMag,
}) {
  final double intermediateTerm =
      orbitalRadiusMag *
      ((sin(lPeri) * cos(trueAnomaly) + cos(lPeri) * sin(trueAnomaly)) *
              (cos(latRad) * cos(tilt) * cos(earthRotationAngle + lonRad) +
                  sin(latRad) * sin(tilt)) +
          (-cos(lPeri) * cos(trueAnomaly) + sin(lPeri) * sin(trueAnomaly)) *
              (cos(latRad) * sin(earthRotationAngle + lonRad)));
  final double output = -asin(
    (rEarth + intermediateTerm) /
        sqrt(
          pow(rEarth, 2) +
              pow(orbitalRadiusMag, 2) +
              2 * rEarth * intermediateTerm,
        ),
  );
  return output;
}

double calculateSolarElevationAngle({
  required double latRad,
  required double lonRad,
  required double earthRotationAngle,
  required double trueAnomaly,
  required double orbitalRadiusMag,
  required Vector3 orbitalRadius,
  required Vector3 earthRadius,
}) {
  final double oPDotRe = orbitalRadius.dot(earthRadius);
  final double sinTheta =
      (pow(rEarth, 2) - oPDotRe) /
      (rEarth * sqrt(pow(rEarth, 2) + pow(orbitalRadiusMag, 2) - 2 * oPDotRe));
  final double theta = asin(sinTheta.clamp(-1.0, 1.0));
  return theta;
}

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
  required double latRad,
  required double lonRad,
  required double earthRotationAngle,
  required double trueAnomaly,
  required double orbitalRadiusMagnitude,
  required Vector3 orbitalRadiusVector,
  required Vector3 earthRadiusVector,
}) {
  /// Vector from center of Earth to the Sun
  final Vector3 opNeg = -orbitalRadiusVector;

  /// Vector from the observer to the North Pole.  Note: This full 3D vector is
  /// not particularly useful since it is NOT tangent to the surface of the
  /// Earth.  To be an observer's actual North direction vector, this vector
  /// needs to be projected onto the observer's tangent plane to the surface.
  final Vector3 rN = reNorthPole - earthRadiusVector;

  /// Vector from the observer, tangent to the surface of the Earth, pointing
  /// North.  This is the correct vector to use to measure azimuth.
  final Vector3 rNTang =
      rN -
      earthRadiusVector * earthRadiusVector.dot(rN) / pow(rEarth, 2).toDouble();

  final Vector3 observerNorthAxis = rNTang.normalized();
  final Vector3 observerUpAxis = earthRadiusVector.normalized();
  final Vector3 observerEastAxis = observerNorthAxis.cross(observerUpAxis);

  final double opNegNorthComponent = opNeg.dot(observerNorthAxis);
  final double opNegEastComponent = opNeg.dot(observerEastAxis);
  // atan2(y, x) with (East, North) naturally gives clockwise angle from North
  // in [-pi, pi]
  double azimuth = atan2(opNegEastComponent, opNegNorthComponent);
  if (azimuth < 0) {
    azimuth += 2 * pi;
  }
  return azimuth;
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
// protect against this with at a higher level somehow.  Since this is going to
// run SO MUCH, I want to keep this is light as possible. Performance
// improvement would be to code the function and prime function right in instead
// of passing them.
double newtonRaphson({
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
