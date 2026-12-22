///{@template MA}
///
/// Mean anomaly, measured in radians, is a measure of how far along an orbiting
/// object is in its orbit.  Rather than actually describing position, however,
/// it defines the how much of the object's orbital period has elapsed since
/// periapsis.  Mean anomaly will therefore always change linearly over time, by
/// definition, regardless of the orbital path's eccentricity.  In other words,
/// a mean anomaly of pi radians means that half of the object's orbital period
/// has passed since the reference point.  That essentially means that it is
/// halfway through its orbit, but only regarding time.  It has not necessarily
/// traveled exactly 180 degrees around its orbit, physically.
///
///{@endtemplate}
///{@template EA}
///
/// Eccentric anomaly, measured in radians, is a theoretical concept used only
/// to calculate true anomaly.  Technically, eccentric anomaly measures what the
/// actual, physical angle (i.e., true anomaly) would be if the object's orbit
/// were circular instead of elliptical.  Since an ellipse is essentially a
/// circle that has been squished in one direction, if you unsquished an
/// elliptical orbit back out to be circular, EA is the instantaneoud angle that
/// the object would be at.  That explains, intuititively, what EA is, but it
/// also shows why EA is only useful as a means to calculate other values.  The
/// concept, on its own, is essentially irrelevant.
///
///{@endtemplate}
///{@template TA}
///
/// True anomaly, measured in radians, is the actual physical, geometric
/// location of an orbiting object from periapsis.  Since this measure ignores
/// radius, true anomaly does not change linearlly over time in an elliptical
/// orbit.
///
///{@endtemplate}
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:color_map/color_map.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps/google_maps_core.dart' as gmaps;
import 'package:google_maps/google_maps_geocoding.dart' as gmaps_geo;
import 'package:google_maps/google_maps_places.dart' as gmaps_places;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sun_strength_app/models/helpers.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../main.dart';
import 'main_notifiers.dart';

/// Flag used throughout the app to toggle extra printing to console.
const kDebugMode = true;

/// Setting that defines how many data points will be calculated for each day.
const int dataPointsPerDay = 96;

/// Plenty of accuracy to define list of leap years
bool isLeapYear(int y) => (y % 4 == 0) && (y % 100 != 0 || y % 400 == 0);

/// Sets default [NamedColorMap] as backup throughout app
final NamedColorMap constMyColorScheme = namedColorMaps.first;

/// Outputs a vector with four [double] values from 0 to 255 representing r, g,
/// b, a.  [strength] must be between 0 and 1, inclusive.
Vector4 colorValuesFromMap(
  double strength, [
  bool debug = false,
  Colormap? colormap,
]) {
  strength = strength.clamp(0, 1);
  final Colormap localColorMap = colormap ?? constMyColorScheme.$2;
  final Vector4 vector = localColorMap(strength);
  final double r = vector.x * 255;
  final double g = vector.y * 255;
  final double b = vector.z * 255;
  final double a = vector.w * 255;
  final Vector4 output = Vector4(r, g, b, a);
  if (debug) {
    if (kDebugMode) {
      print('a: $a');
    }
    if (kDebugMode) {
      print('r: $r');
    }
    if (kDebugMode) {
      print('g: $g');
    }
    if (kDebugMode) {
      print('b: $b');
    }
    if (kDebugMode) {
      print('output: $output');
    }
  }
  return output;
}

/// Method that looks up a color according to [colormap] and [strength] and
/// outputs the appropriate [Uint8List] byte to define that color.
Uint8List pixelByte(double strength, Colormap? colormap, [bool debug = false]) {
  if (debug) {
    if (kDebugMode) {
      print('starting color work for next pixel');
    }
  }
  final Vector4 vector = colorValuesFromMap(strength, debug, colormap);
  if (debug) {
    if (kDebugMode) {
      print('vector: $vector');
    }
  }
  final Uint8List output = Uint8List(4);
  final int r = vector.x.toInt(); // R
  final int g = vector.y.toInt(); // G
  final int b = vector.z.toInt(); // B
  if (debug) {
    if (kDebugMode) {
      print('r:$r');
    }
    if (kDebugMode) {
      print('g:$g');
    }
    if (kDebugMode) {
      print('b:$b');
    }
  }

  output[0] = r; // R
  output[1] = g; // G
  output[2] = b; // B
  output[3] = 255; // A (Opaque)
  if (debug) {
    if (kDebugMode) {
      print('output: $output');
    }
  }
  return output;
}

extension LatFix on double {
  /// Method that converts latitudes in degrees that are in the incorrect range
  /// for this app
  double latitudeFix() => ((this + 90.0) % 360.0) - 180.0 < 0
      ? 90.0 + (((this + 90.0) % 360.0) - 180.0)
      : 90.0 - (((this + 90.0) % 360.0) - 180.0);

  /// Method that converts longitudes in degrees that are in the incorrect range
  /// for this app
  double longitudeFix() => ((this + 180.0) % 360.0) - 180.0;
}

/// Wrapper class that holds a latitude and longitude along with the name
/// associated with that place.  The class also provides convenience methods
/// that read or write this information in various formats
@immutable
class NamedLatLng implements LatLng {
  const NamedLatLng({
    required this.name,
    required this.latitudeRaw,
    required this.longitudeRaw,
    required this.placeType,
  });

  NamedLatLng.fromMap({required Map<String, dynamic> inputMap})
    : name = inputMap['name'],
      latitudeRaw = inputMap['lat'],
      longitudeRaw = inputMap['lon'],
      placeType = PlaceType.values.byName(
        inputMap['placeType'] as String? ?? 'coordinates',
      );

  NamedLatLng.fromLatLng({required LatLng latLng, required this.name})
    : latitudeRaw = latLng.latitude,
      longitudeRaw = latLng.longitude,
      placeType = PlaceType.coordinates;

  NamedLatLng.fromUnnamedLatLng({required LatLng latLng})
    : latitudeRaw = latLng.latitude,
      longitudeRaw = latLng.longitude,
      name = formatCoordinates(latLng.latitude, latLng.longitude),
      placeType = PlaceType.coordinates;

  NamedLatLng.fromJSLocation({
    required gmaps.LatLng jsLocation,
    required this.name,
    required this.placeType,
  }) : latitudeRaw = jsLatLngToFlutterLatLng(jsLocation).latitude,
       longitudeRaw = jsLatLngToFlutterLatLng(jsLocation).longitude;

  static LatLng jsLatLngToFlutterLatLng(gmaps.LatLng jsLocation) =>
      LatLng(jsLocation.lat.toDouble(), jsLocation.lng.toDouble());

  final String name;
  final double latitudeRaw;
  final double longitudeRaw;
  final PlaceType placeType;

  @override
  double get latitude => latitudeRaw.latitudeFix();
  @override
  double get longitude => longitudeRaw.longitudeFix();
  LatLng get latLng => LatLng(latitude, longitude);

  Map<String, dynamic> get toMap => {
    'name': name,
    'lat': latitude,
    'lon': longitude,
    'placeType': placeType.name,
  };
  Map<String, Object> get toObjMap => {
    'name': name,
    'lat': latitude,
    'lon': longitude,
    'placeType': placeType.name,
  };

  String get toJSONString => jsonEncode(toMap);

  @override
  String toString() =>
      'name: $name, lat: $latitude, lon: $longitude, '
      'placeType: ${placeType.name}';

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NamedLatLng &&
            other.name == name &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.placeType == placeType;
  }

  @override
  int get hashCode => Object.hash(name, latitude, longitude, placeType);

  @override
  Object toJson() => toMap;
}

/// {@template ChartSettings}
///
/// A container for the inputs driving the visualization(s) currently being
/// displayed.
///
/// When first loading the app, these are updated from the user's saved
/// defaults.  After that, the user can change these at will, completely
/// independently from the saved defaults.  These settings are meant to describe
/// the data currently being displayed rather than settings for how that data is
/// displayed.  This object does not, therefore, contain the
/// [AppSettings.twelveHour] boolean, but it does contain [timeZone].
///
/// Equality: Overrides [operator ==] and [hashCode] to use value-based equality
/// using [location], [year], and [timeZone] rather than instance identity.
///
/// Key properties:
/// * [location] [NamedLatLng] that defines the current place on Earth selected
/// * [year]
/// * [timeZone] [tz.Location] associated with this [location].  Rather than a
///   specific UTC offset, this allows the timezone to fluctuate throughout the
///   year however it is appropriate for that [tz.Location]
///
/// {@endtemplate}
class ChartSettings {
  /// {@macro ChartSettings}
  const ChartSettings({
    required this.location,
    required this.year,
    required this.timeZone,
  });

  final NamedLatLng location;
  final int year;
  final tz.Location timeZone;
  final double h = 0;

  ChartSettings.updateWithSyncedSettings({
    required ChartSettings original,
    required SyncedSettings settingsToSync,
  }) : location = original.location,
       timeZone = original.timeZone,
       year = settingsToSync.year;

  bool syncRequired({required SyncedSettings settingsToSync}) =>
      year != settingsToSync.year;

  double get lat => location.latitude;
  double get lon => location.longitude;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChartSettings &&
        other.location == location &&
        other.year == year &&
        other.timeZone == timeZone &&
        other.h == h;
  }

  @override
  int get hashCode => Object.hash(location, year, timeZone, h);
}

/// {@template AppSettings}
///
/// This class is a container for all the settings that a user will store
/// between app sessions.
///
/// Keep in mind that these are not necessarily the same as what is displayed in
/// the chart currently.  Currently, [defaultYear] and [defaultLocation] are the
/// two that can currently be different in the visualization vs. the saved
/// defaults.  For the others, when the user changes them for the current
/// session, it automatically saves them as the new default.
///
/// Key properties:
/// * [defaultLocation]: The initial [NamedLatLng] loaded on startup, if set.
/// * [twelveHour]: Whether timestamps display in 12-hour (`true`) or 24-hour
///       (`false`) format.
/// * [defaultYear]: The nullable calendar year selected by default when the app
///       opens.
/// * [colorScheme]: The active [NamedColorMap] palette for rendering charts.
/// {@endtemplate}
class AppSettings {
  /// {@macro AppSettings}
  AppSettings({
    this.defaultLocation,
    bool? twelveHour,
    int? defaultYear,
    NamedColorMap? colorScheme,
    PlaceType? placeType,
  }) : defaultYear = defaultYear ?? tz.TZDateTime.now(tz.UTC).year,
       twelveHour = twelveHour ?? true,
       colorScheme = colorScheme ?? namedColorMaps.first,
       placeType = placeType ?? PlaceType.address;

  final NamedLatLng? defaultLocation;
  final bool twelveHour;
  final int? defaultYear;
  final NamedColorMap colorScheme;
  final PlaceType placeType;

  factory AppSettings.fromSaved(SharedPreferences prefs) {
    NamedLatLng? newDefaultLocation;
    bool twelveHour = true;
    int? newDefaultYear;
    NamedColorMap? newColorScheme;
    PlaceType newPlaceType = PlaceType.address;

    // Parse out location
    final String? savedLocJsonString = prefs.getString(
      'default_solar_location',
    );
    if (savedLocJsonString != null) {
      final Map<String, dynamic> savedLocJson =
          jsonDecode(savedLocJsonString) as Map<String, dynamic>;
      newDefaultLocation = NamedLatLng.fromMap(inputMap: savedLocJson);
    }

    // Parse out twelveHour
    final String? savedTwelveHourJsonString = prefs.getString('twelveHour');
    if (savedTwelveHourJsonString != null) {
      twelveHour = jsonDecode(savedTwelveHourJsonString) as bool;
    }

    // Parse out placeType
    final String? savedPlaceTypeString = prefs.getString('placeType');
    if (savedPlaceTypeString != null) {
      newPlaceType = PlaceType.values.firstWhere(
        (element) => element.name == savedPlaceTypeString,
        orElse: () => PlaceType.address,
      );
    }

    // Parse out year
    final String? savedYearJsonString = prefs.getString('default_solar_year');
    if (savedYearJsonString != null) {
      newDefaultYear = int.tryParse(savedYearJsonString);
    }

    // Parse out colorScheme
    final String? savedColorSchemeJsonString = prefs.getString('colorScheme');
    if (savedColorSchemeJsonString != null) {
      newColorScheme = namedColorMaps.firstWhereOrNull(
        (element) => element.$1 == savedColorSchemeJsonString,
      );
    }

    return AppSettings(
      defaultLocation: newDefaultLocation,
      placeType: newPlaceType,
      twelveHour: twelveHour,
      defaultYear: newDefaultYear,
      colorScheme: newColorScheme,
    );
  }

  /// Creates a [SyncedSettings] object to simplify the process of updating
  /// [ChartSettingsNot] from an updated [AppSettings]
  SyncedSettings? settingsToSync() =>
      defaultYear != null ? SyncedSettings(year: defaultYear!) : null;

  @override
  String toString() =>
      'SavedAppSettings, defaultLocation: $defaultLocation, twelveHour: $twelveHour, year: $defaultYear, colorScheme: $colorScheme, placeType: ${placeType.name})';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is AppSettings &&
        other.runtimeType == runtimeType &&
        other.defaultLocation?.name == defaultLocation?.name &&
        other.defaultLocation?.latitude == defaultLocation?.latitude &&
        other.defaultLocation?.longitude == defaultLocation?.longitude &&
        other.twelveHour == twelveHour &&
        other.defaultYear == defaultYear &&
        other.colorScheme == colorScheme &&
        other.placeType == placeType;
  }

  @override
  int get hashCode => Object.hash(
    defaultLocation,
    twelveHour,
    defaultYear,
    colorScheme,
    placeType,
  );
}

/// {@template SyncedSettings}
///
/// This class holds the settings that must be kept in sync between
/// [AppSettings] and [ChartSettings].  This way, in the
/// [ChangeNotifierProxyProvider] used to expose [ChartSettingsNot], the update
/// function used to pass updates of [AppSettings] along to [ChartSettings] does
/// not need to contain the logic to decide which settings must be kept in sync
/// and which should not.  That logic is defined by adding those settings to
/// this object.  Then, when [AppSettingsNot.notifyListeners] is called, this
/// object is created from it and passed to
/// [ChartSettingsNot.updateCurrentChartSettings]
///
/// {@endtemplate}
class SyncedSettings {
  /// {@macro SyncedSettings}
  const SyncedSettings({required this.year});

  final int year;

  @override
  bool operator ==(Object other) {
    return other is SyncedSettings && other.year == year;
  }

  @override
  int get hashCode => year.hashCode;
}

/// [Future] function that converts the raw data in OrbSolValues into an actual
/// [ui.Image] and packages that along with a structured list of the actual sun
/// strength data.  Sometimes, this [ui.Image] is later wrapped inside of a
/// [ChartImageContainer] in the [generateColorImageInContainer] method.
///
/// The main work of this function is to receive the long, one-dimensional list
/// of [double] sun strength values, reshape them into the correct rows and
/// columns, convert them into the correct color bytes, and then create an
/// [ui.Image] from that two-dimensional list of color bytes.
///
/// Note: [orbitAndSolarValuesList] should be ordered as if it were a
/// Iterable&lt;Iterable&lt;double&gt;&gt; that has been flattened where each
/// inner list is a vertical column of pixels.  In those vertical lists of
/// pixels, the bottom-most pixel is first.  The left-most column of pixels is
/// first.  This ordering is driven by the calculation of solar strength where
/// the morning is at the bottom of the chart.
Future<ChartImageContainer> generateChartImage({
  required List<OrbSolValues> orbitAndSolarValuesList,
  required int pixelWidth,
  Colormap? colormap,
  bool debug = false,
  bool chart = false,
}) async {
  const int bytesPerPixel = 4; // RGBA
  final int pixelHeight = (orbitAndSolarValuesList.length / pixelWidth).toInt();

  // 1. Allocate the final flat byte buffer upfront.
  final Uint8List pixelBuffer = Uint8List(
    pixelWidth * pixelHeight * bytesPerPixel,
  );
  final List<List<double>> rawMatrixData = List.generate(
    pixelWidth,
    (_) => List.filled(pixelHeight, 0.0),
  );

  int horIndex = -1;
  int vertIndex = 0;

  // 2. Iterate once. This triggers the lazy evaluation item-by-item. Memory
  // overhead remains incredibly low because we don't store intermediate lists.
  for (final OrbSolValues orbitAndSolarValues in orbitAndSolarValuesList) {
    final double strength =
        orbitAndSolarValues.solarStrengthsLocalRelativeToGlobalMax;
    // For rawMatrixData, x will index the outer list, or day, and y will index
    // each inner list, or time.
    if (vertIndex == 0) {
      horIndex++;
    }

    // Invert Y because ui.decodeImageFromPixels expects Y=0 at the TOP, but
    // your math treats midnight morning as the BOTTOM.
    int vertIndexReversed = pixelHeight - 1 - vertIndex;

    // Calculate the exact target starting byte in row-major order
    int targetByteIndex = (vertIndexReversed * pixelWidth + horIndex) * 4;
    // final bool debug = horIndex == (pixelWidth / 2).toInt();

    if (debug) {
      if (kDebugMode) {
        print(
          'about to overwrite pixels, strength: $strength, starting at targetByteIndex: $targetByteIndex',
        );
      }
      if (kDebugMode) {
        print('about to setRange');
      }
    }
    pixelBuffer.setRange(
      targetByteIndex,
      targetByteIndex + 4,
      pixelByte(strength, colormap, debug),
    );
    if (debug) {
      if (kDebugMode) {
        print('just setRange');
      }
    }

    rawMatrixData[horIndex][vertIndexReversed] = strength;

    vertIndex++;

    if (vertIndex == pixelHeight) {
      vertIndex = 0;
    }
  }

  // 3. Hand the perfectly ordered buffer over to the engine
  final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(
    pixelBuffer,
  );
  final ui.ImageDescriptor descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: pixelWidth,
    height: pixelHeight,
    pixelFormat: ui.PixelFormat.rgba8888,
  );

  final ui.Codec codec = await descriptor.instantiateCodec();
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ChartImageContainer output = ChartImageContainer(
    image: frame.image,
    rawMatrixData: rawMatrixData,
  );

  return output;
}

/// Wrapper class that packages a [ui.Image] along with the raw sun strength
/// data that it projects.
///
/// Note that the structure of [rawMatrixData] should match that of [image]
class ChartImageContainer {
  ChartImageContainer({required this.image, required this.rawMatrixData});

  final ui.Image image;
  final List<List<double>> rawMatrixData;
}

/// Convenience class that simplified selecting a [Colormap] using the [String]
/// name, and vice versa
abstract class ColorMapPicker {
  ColorMapPicker();

  static String getName(Colormap colormap) => namedColorMaps
      .firstWhere(
        (element) => element.$2 == colormap,
        orElse: () => ('turbo', Colormaps.turbo),
      )
      .$1;

  static Colormap getMap(String? name) => namedColorMaps
      .firstWhere(
        (element) => element.$1 == name,
        orElse: () => ('turbo', Colormaps.turbo),
      )
      .$2;
}

/// Typedef that bundles [Colormap] with its "official" name
typedef NamedColorMap = (String name, Colormap colormap);

/// Immutable list of the color schemes available in this app
final List<NamedColorMap> namedColorMaps = [
  ('turbo', Colormaps.turbo),
  ('gist_heat', Colormaps.gist_heat),
  ('hot', Colormaps.hot),
];

/// J2000 epoch
final tz.TZDateTime date0J2000 = tz.TZDateTime.utc(2000, 1, 1, 12, 0, 0);

/// {@template OrbSolInputs}
///
/// Object that contains all the inputs to run this app's core calculation and
/// generate a List of [OrbSolValues].  This object can then be used to test for
/// equality so that the gigantic list itself doesn't need to be.
///
/// {@endtemplate}
class OrbSolInputs {
  /// {@macro OrbSolInputs}
  const OrbSolInputs({
    required this.k,
    required this.h,
    required this.lat,
    required this.lon,
    required this.timeZone,
    required this.year,
  });

  OrbSolInputs.fromChartSettings({required this.k, required ChartSettings chartSettings}) :
  h = chartSettings.h,
  lat = chartSettings.lat,
  lon = chartSettings.lon,
  timeZone = chartSettings.timeZone,
  year = chartSettings.year;

  OrbSolInputs newK(double k) => OrbSolInputs(
    k: k,
    h: h,
    lat: lat,
    lon: lon,
    timeZone: timeZone,
    year: year,
  );
  OrbSolInputs newChartSettings(ChartSettings chartSettings) => OrbSolInputs(
    k: k,
    h: chartSettings.h,
    lat: chartSettings.lat,
    lon: chartSettings.lon,
    timeZone: chartSettings.timeZone,
    year: chartSettings.year,
  );

  final double k;
  final double h;
  final num lat;
  final num lon;
  final tz.Location timeZone;
  final int year;

  // Need a way to compare to determine if all match, only k is different, or more stuff is different

  @override
  bool operator ==(Object other) {
    return other is OrbSolInputs &&
        other.k == k &&
        other.h == h &&
        other.lat == lat &&
        other.lon == lon &&
        other.timeZone == timeZone &&
        other.year == year;
  }

  @override
  int get hashCode => Object.hash(k, h, lat, lon, timeZone, year);

  bool anyNonKDifference(ChartSettings? chartSettings) =>
      chartSettings == null ||
      chartSettings.lat != lat ||
      chartSettings.lon != lon ||
      chartSettings.year != year ||
      chartSettings.timeZone != timeZone ||
      chartSettings.h != h;

  bool kDifferent(double otherK) => otherK != k;
}

/// {@template OrbSolValues} The final solar strength and all the supporting
/// orbital values for a single moment
/// {@endtemplate}
class OrbSolValues {
  /// {@macro OrbSolValues}
  const OrbSolValues({
    required this.tzDateTime,
    required this.hOffsetFromJ2000,
    required this.earthRotationAngle,
    required this.meanAnomaly,
    required this.eccentricAnomaly,
    required this.trueAnomaly,
    required this.orbitalRadiusMag,
    required this.orbitalRadius,
    required this.earthRadius,
    required this.solarElevationAngle,
    required this.solarAzimuthAngle,
    required this.solarStrengthsLocalRelativeToGlobalMax,
  });

  OrbSolValues copyWith({
    tz.TZDateTime? tzDateTime,
    double? hOffsetFromJ2000,
    double? earthRotationAngle,
    double? meanAnomaly,
    double? eccentricAnomaly,
    double? trueAnomaly,
    double? orbitalRadiusMag,
    Vector3? orbitalRadius,
    Vector3? earthRadius,
    double? solarElevationAngle,
    double? solarAzimuthAngle,
    double? solarStrengthsLocalRelativeToGlobalMax,
  }) => OrbSolValues(
    tzDateTime: tzDateTime ?? this.tzDateTime,
    hOffsetFromJ2000: hOffsetFromJ2000 ?? this.hOffsetFromJ2000,
    earthRotationAngle: earthRotationAngle ?? this.earthRotationAngle,
    meanAnomaly: meanAnomaly ?? this.meanAnomaly,
    eccentricAnomaly: eccentricAnomaly ?? this.eccentricAnomaly,
    trueAnomaly: trueAnomaly ?? this.trueAnomaly,
    orbitalRadiusMag: orbitalRadiusMag ?? this.orbitalRadiusMag,
    orbitalRadius: orbitalRadius ?? this.orbitalRadius,
    earthRadius: earthRadius ?? this.earthRadius,
    solarElevationAngle: solarElevationAngle ?? this.solarElevationAngle,
    solarAzimuthAngle: solarAzimuthAngle ?? this.solarAzimuthAngle,
    solarStrengthsLocalRelativeToGlobalMax:
        solarStrengthsLocalRelativeToGlobalMax ??
        this.solarStrengthsLocalRelativeToGlobalMax,
  );

  /// Creates OrbSolValues object in which only the strength is valid.  This is
  /// used when create these objects to go along with a color scale chart.
  OrbSolValues.strengthOnly({
    required this.solarStrengthsLocalRelativeToGlobalMax,
  }) : tzDateTime = date0J2000,
       hOffsetFromJ2000 = 0,
       earthRotationAngle = 0,
       meanAnomaly = 0,
       eccentricAnomaly = 0,
       trueAnomaly = 0,
       orbitalRadiusMag = 0,
       orbitalRadius = Vector3.zero(),
       earthRadius = Vector3.zero(),
       solarElevationAngle = 0,
       solarAzimuthAngle = 0;

  /// Timezone-aware datetime for the instant of these calculations
  final tz.TZDateTime tzDateTime;

  /// Hours elapsed between J2000 epoch and [tzDateTime]
  final double hOffsetFromJ2000;

  /// Angle in radians of rotation (reduced) between prime meridian and first
  /// point of Ares as of this instant.  This is used to orient the location on
  /// Earth defined by longitude into the 3D coordinate system
  final double earthRotationAngle;

  /// {@macro MA}
  final double meanAnomaly;

  /// {@macro EA}
  final double eccentricAnomaly;

  /// {@macro TA}
  final double trueAnomaly;

  /// Instantaneous distance from sun to Earth, a scalar
  final double orbitalRadiusMag;

  /// Vector from sun to center of Earth
  final Vector3 orbitalRadius;

  /// Vector from center of Earth to location for this data point
  final Vector3 earthRadius;

  /// Angle of sun above horizon at this location and instant, in radians
  final double solarElevationAngle;

  /// Compass direction of sun in radians, North is 0
  final double solarAzimuthAngle;

  /// Ratio of sun's strength at location and instant relative to its max
  /// strength at Equator at sea level
  final double solarStrengthsLocalRelativeToGlobalMax;

  @override
  bool operator ==(Object other) {
    if (other is OrbSolValues) {
      return other.tzDateTime == tzDateTime &&
          other.hOffsetFromJ2000 == hOffsetFromJ2000 &&
          other.earthRotationAngle == earthRotationAngle &&
          other.meanAnomaly == meanAnomaly &&
          other.eccentricAnomaly == eccentricAnomaly &&
          other.trueAnomaly == trueAnomaly &&
          other.orbitalRadiusMag == orbitalRadiusMag &&
          other.orbitalRadius == orbitalRadius &&
          other.earthRadius == earthRadius &&
          other.solarElevationAngle == solarElevationAngle &&
          other.solarAzimuthAngle == solarAzimuthAngle &&
          other.solarStrengthsLocalRelativeToGlobalMax ==
              solarStrengthsLocalRelativeToGlobalMax;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hashAll([
    tzDateTime,
    hOffsetFromJ2000,
    earthRotationAngle,
    meanAnomaly,
    eccentricAnomaly,
    trueAnomaly,
    orbitalRadiusMag,
    orbitalRadius,
    earthRadius,
    solarElevationAngle,
    solarAzimuthAngle,
    solarStrengthsLocalRelativeToGlobalMax,
  ]);
}

/// {@template OrbSolInputsAndOutputs}
///
/// Wrapper class that combines the inputs and the outputs for the core values
/// of this app's calculation.
///
/// {@endtemplate}
class OrbSolInputsAndOutputs {
  /// {@macro OrbSolInputsAndOutputs}
  const OrbSolInputsAndOutputs({required this.outputs, required this.inputs});

  final List<OrbSolValues> outputs;
  final OrbSolInputs inputs;

  @override
  bool operator ==(Object other) {
    return other is OrbSolInputsAndOutputs && other.inputs == inputs && outputs.equals(other.outputs);    
  }

  @override  
  int get hashCode => Object.hash(inputs, outputs);

  bool quickEquals(Object other) => other is OrbSolInputsAndOutputs && other.inputs == inputs && identityHashCode(outputs) == identityHashCode(other.outputs);


  
}

/// {@template ImagePainter}
///
/// Widget that actually "paints" an [ui.Image] object . This way, this widget
/// is given a canvas and a size and applies the [image] to that.
///
/// {@endtemplate}
class ImagePainter extends CustomPainter {
  final ui.Image? image;

  /// {@macro ImagePainter}
  ImagePainter(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    if (image != null) {
      // 1. Define the full bounds of the raw source image pixels
      final Rect src = Rect.fromLTWH(
        0,
        0,
        image!.width.toDouble(),
        image!.height.toDouble(),
      );

      // 2. Define the full layout bounds allocated to your CustomPaint
      //    (600x300)
      final Rect dst = Rect.fromLTWH(0, 0, size.width, size.height);

      // 3. Create a paint object. Optional: Set filterQuality to determine how
      // pixels blend when stretched
      final Paint paint = Paint()..filterQuality = FilterQuality.medium; // Use .none for crisp pixel blocks, .medium for smooth blending

      // 4. Draw it stretched!
      canvas.drawImageRect(image!, src, dst, paint);
    }
  }

  @override
  bool shouldRepaint(covariant ImagePainter oldDelegate) {
    // Optimization: Only repaint if the image object has actually changed
    return oldDelegate.image != image;
  }
}

/// Typedef of information relevant when looking up the data for a current
/// hover-based tooltip
typedef TooltipInfo = ({
  Offset hoverBoxPosition,
  String tooltipText12,
  String tooltipText24,
});

/// Central app value for buttons to use as padding value.
const double kButtonTapTargetPadding = 4.0;

/// {@template MainScaffoldDrawer}
///
/// Widget re-used as [Scaffold.drawer] in any screen in the app.
///
/// {@endtemplate}
class MainScaffoldDrawer extends StatelessWidget {
  /// {@macro MainScaffoldDrawer}
  const MainScaffoldDrawer({super.key, this.placeTypeExpansibleCont});

  /// {@macro placeTypeExpansibleCont}
  final ExpansibleController? placeTypeExpansibleCont;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.pop(context),
      child: Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onTap: () {},
          child: Drawer(
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: 100),
                  child: DrawerHeader(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      ListTile(
                        onTap: () {
                          final bool currentTwelveHour =
                              context
                                  .read<AppSettingsNot>()
                                  .value
                                  ?.twelveHour ??
                              true;
                          if (kDebugMode) {
                            print('currentTwelveHour: $currentTwelveHour');
                          }
                          context.read<AppSettingsNot>().updateTwelveHour(
                            !currentTwelveHour,
                          );
                          Navigator.of(context).pop();
                        },
                        title: Text('Toggle AM/PM vs. 24 hour display'),
                      ),
                      ListTile(
                        onTap: () async {
                          final bool? yearChanged = await showDialog<bool>(
                            context: context,
                            builder: (BuildContext context) => YearPickerTile(),
                          );
                          if ((yearChanged ?? false) && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        title: Text('Change Year'),
                      ),
                      placeTypeExpansibleCont == null
                          ? const PlaceTypeRadioList()
                          : PlaceTypeRadioList(
                              placeTypeExpansibleCont: placeTypeExpansibleCont,
                            ),
                      ExpansionTile(
                        title: Text('Dev only'),
                        children: [
                          ListTile(
                            onTap: () =>
                                context.read<AppSettingsNot>().clearSettings(),
                            title: Text('Wipe defaults'),
                          ),
                          ListTile(
                            onTap: () {
                              WidgetsFlutterBinding.ensureInitialized();
                              runApp(MyApp(key: UniqueKey()));
                            },
                            title: Text('Restart app'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Material(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      child: SizedBox(
                        height: 56.0, // Matches standard ListTile height
                        width: double.infinity,
                        child: Center(
                          child: Icon(
                            Icons.arrow_forward,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// {@template PlaceTypeRadioList}
///
/// Widget that holds all the widgets needed for the radio button method to
/// change the setting for narrowest accepted [PlaceType].
///
/// This widget first contains a [RadioGroup], which manages the coordination
/// between the separate radio button widgets.  That widget does not display
/// anything.  Then, there is an [ExpansionTile] to open & close the radio
/// button list.  After that is the list of [RadioListTile] widgets, each of
/// which holds an option for [PlaceType].
///
/// {@endtemplate}
class PlaceTypeRadioList extends StatefulWidget {
  /// {@macro PlaceTypeRadioList}
  const new({super.key, this.placeTypeExpansibleCont});

  /// {@template placeTypeExpansibleCont}
  ///
  /// Controller used to expand & collapse ExpansionTile for PlaceType setting.
  /// Defined externally when loaded from the location selection route so that
  /// it can be expanded when a user clicks something else.
  ///
  /// {@endtemplate}
  final ExpansibleController? placeTypeExpansibleCont;

  @override
  State<PlaceTypeRadioList> createState() => _PlaceTypeRadioListState();
}

/// {@macro PlaceTypeRadioList}
class _PlaceTypeRadioListState extends State<PlaceTypeRadioList> {
  /// {@macro PlaceTypeRadioList}
  PlaceType? placeType;

  /// Sets the initially-selected radio button to the current app default
  @override
  void initState() {
    super.initState();
    placeType = context.read<AppSettingsNot>().value?.placeType;
  }

  @override
  Widget build(BuildContext context) {
    return RadioGroup<PlaceType>(
      onChanged: (value) {
        if (value != null) {
          context.read<AppSettingsNot>().updatePlaceType(value);
          context.read<ChartSettingsNot>().considerNewPlaceTypeFilter(value);
        }
        setState(() {
          placeType = value;
        });
        Navigator.pop(context);
      },
      groupValue: placeType,
      child: ExpansionTile(
        controller: widget.placeTypeExpansibleCont,
        title: Text('Narrowest location type'),
        children: [
          RadioListTile(
            value: PlaceType.coordinates,
            title: Text(PlaceType.coordinates.levelDescription),
          ),
          RadioListTile(
            value: PlaceType.address,
            title: Text(PlaceType.address.levelDescription),
          ),
          RadioListTile(
            value: PlaceType.locality,
            title: Text(PlaceType.locality.levelDescription),
          ),
        ],
      ),
    );
  }
}

/// {@template YearPickerTile}
///
/// Widget used in [MainScaffoldDrawer] to pick the year to illustrate by
/// launching a dialog box
///
/// {@endtemplate}
class YearPickerTile extends StatefulWidget {
  /// {@macro YearPickerTile}
  const YearPickerTile({super.key});

  @override
  State<YearPickerTile> createState() => _YearPickerTileState();
}

/// {@macro YearPickerTile}
class _YearPickerTileState extends State<YearPickerTile> {
  /// The currently selected year inside the launched [AlertDialog].  This value
  /// gets updated as soon as the user selects a new value.  It only gets sent
  /// to [AppSettingsNot] if the users selects the OK button.
  DateTime currentYear = DateTime.now();

  @override
  void initState() {
    super.initState();
    int? potentialSavedYear = context.read<AppSettingsNot>().value?.defaultYear;
    if (potentialSavedYear != null) {
      currentYear = DateTime(potentialSavedYear);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select Year'),
      content: SizedBox(
        width: 300,
        height: 300,
        child: YearPicker(
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
          selectedDate: currentYear,
          onChanged: (DateTime dateTime) => setState(() {
            currentYear = dateTime;
          }),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            context.read<AppSettingsNot>().updateYear(currentYear.year);
            Navigator.of(context).pop<bool>(true);
          },
          child: const Text('Ok'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop<bool>(false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

typedef C<T> = Consumer<T>;
typedef S<A, S> = Selector<A, S>;
typedef CNP<T extends ChangeNotifier?> = ChangeNotifierProvider<T>;
typedef CNPP<T, R extends ChangeNotifier?> = ChangeNotifierProxyProvider<T, R>;
typedef CNPP2<T, T2, R extends ChangeNotifier?> =
    ChangeNotifierProxyProvider2<T, T2, R>;

/// Simple wrapper class for a pair of [elevation] angle and [azimuth] angle,
/// both in radians.  These are used to define a point in the sky above Earth.
/// Specifically, in this app, these are used to define the direction of the sun
/// (i.e., the sun's light) from a specific point on Earth's surface.
///
/// Properties:
/// * [elevation]- angle, in radians, above the horizon.  This angle is measure
///   directly in the plane created by the observer, the thing in the sky, and
///   the center of the Earth.  In other words, elevation angle assumes you are
///   facing the thing directly.  It is therefore measured between 0 and pi/2.
///   Technically, an object could have a value between -pi/2 and 0 if it was
///   below the horizon.  If the math results in a value outside of -pi/2 to
///   pi/2, that value should be wrapped such that 3pi/4 becomes pi/4.  In
///   practice, this means that an elevation angle of 135 degrees really just
///   means an elevation angle of 45 degrees.  It probably also means that you
///   will need to flip your azimuth 180 degrees, but we will handle that
///   seperately if it happens.  Since we treat elevation and azimuth
///   independently, an elevation of 135 degrees should just be converted to 45
///   degrees with no other action required.
/// * [azimuth]- angle, in radians, from North that describes the direction of
///   the thing in the sky.  This is independent of elvation.  So, if a thing is
///   up in the sky, the azimuth is technically measuring the compass direction
///   to the item's projected location on Earth surface, if that location was
///   projected from its apparent location on the celestial sphere down
///   perpindicularly to Earth's surface.  Since azimuth is based on compass
///   directions, with North being 0 degrees, azimuth values should be between 0
///   and 2pi with values outside of that reduced according to typical circluar
///   angle mapping (i.e., 9pi/4 becomes pi/4 and -3pi/2 becomes pi/2).
class CelestialAngles {
  const CelestialAngles({required this.elevation, required this.azimuth});

  final double elevation;
  final double azimuth;

  @override
  bool operator ==(Object other) =>
      other is CelestialAngles &&
      other.azimuth == azimuth &&
      other.elevation == elevation;

  @override
  int get hashCode => Object.hash(elevation, azimuth);

  @override
  String toString() {
    return 'AngleMap(alpha: $elevation, theta: $azimuth)';
  }
}

/// {@macro Vector2ToOffset}
extension Vector2ToOffset on Vector2 {
  /// {@template Vector2ToOffset}
  ///
  /// Simple conversion from [Vector2] to [Offset]
  ///
  /// {@endtemplate}
  Offset get toOffset => Offset(x, y);
}

/// {@macro Vector3ToOffset}
extension Vector3ToOffset on Vector3 {
  /// {@template Vector3ToOffset}
  ///
  /// Simple conversion from [Vector3] to [Offset] that ignores [z]
  ///
  /// {@endtemplate}
  Offset get toOffset => Offset(x, y);
}

/// {@macro Vector4ToColor}
extension Vector4ToColor on Vector4 {
  /// {@template Vector4ToColor}
  ///
  /// Simple conversion from [Vector4] to [Color] that maps the following:
  /// * [w] to [Color.a]
  /// * [x] to [Color.r]
  /// * [y] to [Color.g]
  /// * [z] to [Color.b]
  ///
  /// {@endtemplate}
  Color get toColor =>
      Color.fromARGB(w.toInt(), x.toInt(), y.toInt(), z.toInt());
}

/// Extension that provides two simple methods to make quick HSL-based
/// conversios to colors.
///
/// Since [Color] is immutable, these technically create new objects based on
/// the this one with the changes described.
extension ColorManipulations on Color {
  /// Method that generates a new color based on this one except with its
  /// saturation reduced by [amount]%.  If the original color only has 50% and
  /// if deafults are used it will then have 25%.
  Color desaturated([double amount = 0.5]) {
    final HSLColor hsl = HSLColor.fromColor(this);
    // Clamp ensures saturation stays within the valid 0.0 to 1.0 range
    final HSLColor desaturated = hsl.withSaturation(
      (hsl.saturation * (1 - (amount.clamp(0.0, 1.0)))),
    );
    return desaturated.toColor();
  }

  /// Method that generates a new color based on this one except with its
  /// lightness reduced by [amount]%.  If the original color only has 50% and if
  /// defaults are used, it will then have 25%.
  Color darkened([double amount = 0.5]) {
    final HSLColor hsl = HSLColor.fromColor(this);
    // Clamp ensures saturation stays within the valid 0.0 to 1.0 range
    final HSLColor darkened = hsl.withLightness(
      (hsl.lightness * (1 - (amount.clamp(0.0, 1.0)))),
    );
    return darkened.toColor();
  }
}

/// Simple class the contains the relevation information for any Great Circle
/// (e.g., the equator) that has been transformed by the 3D transformation
/// matrix in order to then be painted onto the globe widget visualization.
class GreatCircleTransformedData {
  const GreatCircleTransformedData({
    required this.minorRadius,
    required this.tiltAngle,
    required this.frontFacing,
    required this.normalVectorTransformed,
  });
  final double minorRadius;
  final double tiltAngle;
  final bool frontFacing;
  final Vector3 normalVectorTransformed;
}

/// {@template SolarTransformedPosAndData}
///
/// Single data point in a solar path that encodes its orbital/solar values as
/// well as the data points 2D position on the screen.
///
/// This is an extension type, which is a lightweight faux-class, and is
/// intended to enforce some safety and clarity around the coupling of data that
/// define a single point in a solar path.  The information encoded is screen
/// position, [screenPos], and the orbital and solar values, [data].
///
/// {@endtemplate}
extension type const SolarTransformedPosAndData._(
  ({Offset screenPos, OrbSolValues data}) _value,
) {
  /// {@macro SolarTransformedPosAndData}
  const SolarTransformedPosAndData({
    required Offset screenPos,
    required OrbSolValues data,
  }) : _value = (screenPos: screenPos, data: data);

  /// 2D location to display this solar path point on the screen.  This location
  /// has already been fully transformed.
  Offset get screenPos => _value.screenPos;

  /// Full set of orbital and solar data for this datapoint.  This is included
  /// primarily for the strength to define the color.
  OrbSolValues get data => _value.data;
}

/// {@template SolarPathAndPaint}
///
/// Single [Path], which spans between two adjacant datapoints in a solar path,
/// and the [Paint] that should be used for it.
///
/// This is an extension type, which is a lightweight faux-class, and is
/// intended to enforce some safety and clarity around the coupling of [Path]
/// and [Paint] objects for one of many that make up the full solar path in a
/// chart.
///
/// {@endtemplate}
extension type const SolarPathAndPaint._(({Path path, Paint paint}) _value) {
  /// {@macro SolarPathAndPaint}
  const SolarPathAndPaint({required Path path, required Paint paint})
    : _value = (path: path, paint: paint);

  Path get path => _value.path;
  Paint get paint => _value.paint;

  void drawPathFromRecord(Canvas canvas) {
    canvas.drawPath(path, paint);
  }
}

/// {@template MouseFollowingTooltipDelegate}
///
/// This delegate handles the laying out of the tool tips inside of a blank
/// Positioned.fill widget that fully overlays a chart.
///
/// ### Why a delegate?
/// A delegate structure is required because the position of the tooltip needs
/// to depend on its size.  Specifically, there is a default position relative
/// to the user's mouse location.  But, if that location and the current size of
/// the tooltip would cause it to overflow the chart to the right or bottom, its
/// position is adjusted accordingly.  Off-the-shelf widgets cannot make
/// positioning decisions based on a child's size.  If the tooltip had a
/// hardcoded size, this positioning logic could be encoded using standard
/// widgets.  If, on the other hand, the size was flexible but the position was
/// based purely on the mouse location (not at all on the tooltip's size),
/// standard widgets could be used.  Doing both, however, requires a delegate
/// set up.
///
/// ### Delegate process and method order
/// 1. Delegate's [getSize] is called to get the size with incoming constraints
///    and immediately assigns output as its own size.
/// 1. Delegate's [getConstraintsForChild] is called to convert incoming
///    constraints into the constraints that will passed to the child.
/// 1. Child is laid out using the constraints determined in the previous step
///    and using parentUsesSize: true.
/// 1. Delegate's [getPositionForChild] is called with the delegates size
///    determined at the start of this process and the child's size determined
///    in the previous step. That position is then stored in the child's parent
///    data by the render object.
///
/// {@endtemplate}
class MouseFollowingTooltipDelegate extends SingleChildLayoutDelegate {
  final Offset hoverBoxPosition;
  static const Offset toolTipFormattingOffset = Offset(0, 40);

  /// {@macro MouseFollowingTooltipDelegate}
  MouseFollowingTooltipDelegate({required this.hoverBoxPosition});

  /// Method that determines the [BoxConstraints] to pass to the child during
  /// layout given this delegate's incoming [constraints]
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    // Converts tight constraints (forced size) into loose constraints (0 to max
    // size), allowing the tooltip Container to shrink to exactly the size of
    // its text.
    return constraints.loosen();
  }

  /// Method that determines the child's position given this delegate's
  /// associated widget's [size] and that child's size [childSize].  This
  /// position will be saved to the child's parent data by this delgate's
  /// associated render object.
  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // Start with the ideal position next to the cursor
    double x = hoverBoxPosition.dx;
    double y = hoverBoxPosition.dy;
    if (kDebugMode) {
      print('inside getPositionForChild, x: $x, y: $y');
    }

    // Clamp to the right edge (prevent overflowing the screen) If the tooltip's
    // right edge goes past the screen width, lock it to the max allowed X.
    if (x + childSize.width > size.width) {
      x = size.width - childSize.width;
    }

    // Clamp to the left edge (just in case)
    if (x < 0) {
      x = 0;
    }

    // Clamp to the bottom edge
    if (y + childSize.height > size.height) {
      y = hoverBoxPosition.dy - toolTipFormattingOffset.dy - childSize.height;
    }

    if (kDebugMode) {
      print('inside getPositionForChild, x: $x, y: $y');
      print(
        'inside getPositionForChild, size.width: ${size.width}, size.height: ${size.height}',
      );
    }

    return Offset(x, y);
  }

  /// Method that determines whether the inputs or configuration stored in this
  /// delegate itself change in a way that necessitates a new layout.  If the
  /// child is rebuilt, that will trigger a relayout on its own.
  @override
  bool shouldRelayout(MouseFollowingTooltipDelegate oldDelegate) {
    // Only recalculate layout if the mouse has actually moved
    return oldDelegate.hoverBoxPosition != hoverBoxPosition;
  }
}

/// Enhanced enum that cleans references to specific axes and their associated
/// [Vector3].
///
/// [normalVector] has to be a getter instead of hard-coded in each constructor
/// since [Vector3] has no const constructor
enum CoordinateAxis(
  final double xValue,
  final double yValue,
  final double zValue,
) {
  posX(1, 0, 0),
  negX(-1, 0, 0),
  posY(0, 1, 0),
  negY(0, -1, 0),
  posZ(0, 0, 1),
  negZ(0, 0, -1);

  Vector3 get normalVector => Vector3(xValue, yValue, zValue);
}

/// {@template SectionHeading}
///
/// Simple widget that wraps a [Text] that is formatted as a heading for the
/// informational pop up.
///
/// {@endtemplate}
class SectionHeading extends StatelessWidget {
  /// {@macro SectionHeading}
  const SectionHeading(this.text, {super.key, this.spaceBefore = true});

  final String text;
  final bool spaceBefore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: spaceBefore
          ? const EdgeInsets.only(top: 16, bottom: 6)
          : const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// {@template BodyParagraph}
///
/// Simple widget that wraps a [Text] that is formatted as body text for the
/// informational pop up.
///
/// {@endtemplate}
class BodyParagraph extends StatelessWidget {
  /// {@macro BodyParagraph}
  const BodyParagraph(this.text, {super.key, this.spaceAfter = false});

  final String text;
  final bool spaceAfter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: spaceAfter ? const EdgeInsets.only(bottom: 12) : EdgeInsets.zero,
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

/// {@template BulletList}
///
/// Simple widget that creates a bulleted list by creating a [Column] of [Row]
/// objects with each containing an [Icon] and a [BodyParagraph].
///
/// {@endtemplate}
class BulletedList extends StatelessWidget {
  /// {@macro BulletList}
  const BulletedList({
    super.key,
    required this.items,
    this.icon,
    this.bulletColor,
    this.itemSpacing = 8.0,
  });
  final List<String> items;
  final IconData? icon;
  final Color? bulletColor;
  final double itemSpacing;

  @override
  Widget build(BuildContext context) {
    final defaultColor = bulletColor ?? Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items.map((text) {
        return Padding(
          padding: EdgeInsets.only(bottom: itemSpacing),
          child: Row(
            crossAxisAlignment:
                CrossAxisAlignment.start, // Aligns bullet to top line
            children: [
              // 1. The Bullet (either a custom Icon or a clean circular dot)
              Padding(
                padding: const EdgeInsets.only(top: 6.0, right: 10.0),
                child: icon != null
                    ? Icon(icon, size: 16, color: defaultColor)
                    : Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: defaultColor,
                          shape: BoxShape.circle,
                        ),
                      ),
              ),
              // 2. Your existing BodyParagraph wrapped in Expanded
              Expanded(child: BodyParagraph(text)),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Convenionce method to create a good-looking string to use as the chart page
/// title from a set of coordinates.
String formatCoordinates(
  double latitude,
  double longitude, {
  int decimals = 6,
}) {
  final latDir = latitude >= 0 ? 'N' : 'S';
  final lngDir = longitude >= 0 ? 'E' : 'W';

  final formattedLat = latitude.abs().toStringAsFixed(decimals);
  final formattedLng = longitude.abs().toStringAsFixed(decimals);

  return '$formattedLat°$latDir, $formattedLng°$lngDir';
}

/// Convenience method to call [formatCoordinates] from a [LatLng] object
String formatLatLng(LatLng latLng) =>
    formatCoordinates(latLng.latitude, latLng.longitude);

/// {@template PlaceType}
///
/// enum used to define the "smallest" level of granularity that a user wants to
/// see when selecting locations.  coordinates are the most accurate, but are
/// not very helpful to read.  Similar, addresses can be handy, especially when
/// typing them in to the search bar, but sometimes, a user wants to be able to
/// click the map and just get a city back instead of a long and detailed
/// address string, most of which means nothing to them.
///
/// {@endtemplate}
enum PlaceType {
  coordinates(levelDescription: 'Exact coordinates'),
  address(levelDescription: 'Street level'),
  locality(levelDescription: 'City/zip level');

  /// {@macro PlaceType}
  const PlaceType({required this.levelDescription});

  final String levelDescription;

  /// method that encodes the logic around whether a current location is still
  /// acceptable when the user sets a new value for [PlaceType].  For instance,
  /// if the setting was previously [PlaceType.coordinates], the user might have
  /// a default location that is just a set of coordinates.  If they then change
  /// this setting to [PlaceType.locality], that location would no longer be
  /// acceptable.  If, however, the opposite happened and they had a city as
  /// their default location and then changed the setting to
  /// [PlaceType.coordinates], there is no problem.   Calling something like
  /// currentLocation.placeType.accepts(newPlaceType) will result in a bool that
  /// describes the above.  False means the location needs to change.
  bool accepts(PlaceType newPlaceType) {
    switch (newPlaceType) {
      case PlaceType.coordinates:
        return true;
      case PlaceType.address:
        return this == PlaceType.address || this == PlaceType.locality;
      case PlaceType.locality:
        return this == PlaceType.locality;
    }
  }
}

/// {@template GoogleMapsPageHelpers}
///
/// Helper class designed for [_LocationSelectionBodyState] that holds most of
/// the map- and search-related functions.
///
/// Functions extracted to this object for code readability.
///
/// The [GoogleMapController] is automatically instantiated by the [GoolgeMap]
/// widget when it is built, but that controller is then passed here to be used.
/// This object is responsible for disposing of that controller, which is does
/// in [dispose].  Since this objet is NOT a widget, its [dispose] function is
/// called in [_LocationSelectionBodyState.dispose].
///
/// {@endtemplate}
class GoogleMapsPageHelpers {
  /// {@macro GoogleMapsPageHelpers}
  GoogleMapsPageHelpers();

  /// Controller created by the [GoogleMap] widget
  GoogleMapController? mapController;

  /// Method to dispose of [mapController].  This is called by
  /// [_LocationSelectionBodyState.dispose].
  void dispose() {
    mapController?.dispose();
  }

  // Make sure that is only accessed after the app's main() is completed
  // because, as a web app, the Google Maps JS script in web/index.html must
  // already be run before trying to instantiate AutoCompleteService here.  The
  // only time this might be a problem is if this field was defined as static or
  // this class was instatiated at the app's top level.  In either of those
  // cases, Dart loads those lazily as soon as it begins running the app.  At
  // that point, it is a race condition or similar whether the JS script has run
  // or not.
  final gmaps_places.AutocompleteService _service =
      gmaps_places.AutocompleteService();

  /// Pans the map visual inside [GoogleMap] to a given latitude and longitude.
  /// Currently, the only time the map moves is when the user clicks an
  /// autocomplete suggestion.
  Future<void> moveMapTo(LatLng position) async {
    double currentZoomeLevel = await mapController?.getZoomLevel() ?? 0;
    mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: position, zoom: currentZoomeLevel),
      ),
    );
  }

  Future<List<Map<String, String>>?> getAutocompleteSuggestions({
    required String input,
    required NamedLatLng currentPosition,
    required PlaceType placeTypeFilter,
  }) async {
    final String trimmedInput = input.trim();
    if (trimmedInput.isEmpty) {
      return null;
    }

    try {
      final gmaps.LatLng centerLatLng = gmaps.LatLng(
        currentPosition.latLng.latitude,
        currentPosition.latLng.longitude,
      );

      gmaps.CircleLiteral? locationBias;
      if (mapController != null) {
        final LatLngBounds visibleRegion = await mapController!
            .getVisibleRegion();
        final LatLng farLeft = visibleRegion.southwest;
        final LatLng farRight = visibleRegion.northeast;

        final double distanceInMeters = Geolocator.distanceBetween(
          farLeft.latitude,
          farLeft.longitude,
          farLeft.latitude,
          farRight.longitude,
        );

        locationBias = gmaps.CircleLiteral(
          center: centerLatLng,
          radius: distanceInMeters,
        );
      }

      final bool isZipCode = RegExp(r'^\d{5}$').hasMatch(trimmedInput);
      final List<String>? filterTypes = _getAutocompleteTypesForFilter(
        placeTypeFilter,
      );

      final List<gmaps_places.AutocompletePrediction> combinedPredictions = [];

      // Fire two parallel calls on a 5-digit input unless the filter is already
      // using the '(regions)' bundle (in which case a second call would be
      // identical).
      final bool alreadyRegions =
          filterTypes != null &&
          filterTypes.length == 1 &&
          filterTypes.first == '(regions)';

      if (isZipCode && !alreadyRegions) {
        // Since user entered zip code and PlaceType allows not only regions, we
        // need two API calls
        final gmaps_places.AutocompletionRequest regionRequest =
            gmaps_places.AutocompletionRequest()
              ..input = trimmedInput
              ..locationBias = locationBias
              ..types = const ['(regions)'];

        final gmaps_places.AutocompletionRequest generalRequest =
            gmaps_places.AutocompletionRequest()
              ..input = trimmedInput
              ..locationBias = locationBias;

        if (filterTypes != null) {
          generalRequest.types = filterTypes;
        }

        final List<gmaps_places.AutocompleteResponse> responses =
            await Future.wait([
              _service.getPlacePredictions(regionRequest),
              _service.getPlacePredictions(generalRequest),
            ]);

        // Region/zip predictions first, followed by general filtered predictions
        combinedPredictions
          ..addAll(responses[0].predictions)
          ..addAll(responses[1].predictions);
      } else {
        // Normal, single call to API
        final gmaps_places.AutocompletionRequest request =
            gmaps_places.AutocompletionRequest()
              ..input = trimmedInput
              ..locationBias = locationBias;

        if (filterTypes != null) {
          request.types = filterTypes;
        }

        final gmaps_places.AutocompleteResponse response = await _service
            .getPlacePredictions(request);

        combinedPredictions.addAll(response.predictions);
      }

      if (combinedPredictions.isEmpty) {
        return <Map<String, String>>[];
      }

      final Set<String> seenPlaceIds = <String>{};
      final List<Map<String, String>> results = [];

      for (final gmaps_places.AutocompletePrediction p in combinedPredictions) {
        // Deduplicate predictions across the two parallel calls
        if (!seenPlaceIds.add(p.placeId)) {
          continue;
        }

        // Post-filter using individual Google table types (since '(regions)' is
        // never returned in p.types)
        if (!_predictionMatchesPlaceType(p.types, placeTypeFilter)) {
          continue;
        }

        results.add({'description': p.description, 'place_id': p.placeId});
      }

      return results;
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching autocomplete suggestions: $e');
      }
      return <Map<String, String>>[];
    }
  }

  /// Maps PlaceType to valid Google Places Autocomplete request.types.
  List<String>? _getAutocompleteTypesForFilter(PlaceType placeTypeFilter) {
    switch (placeTypeFilter) {
      case PlaceType.coordinates:
        return null;
      case PlaceType.address:
        return const ['street_address', 'premise', 'subpremise'];
      case PlaceType.locality:
        // Using '(regions)' keeps cities, towns, and postal codes eligible.
        return const ['(regions)'];
    }
  }

  /// Post-filters predictions using the individual Google table types.
  bool _predictionMatchesPlaceType(
    List<String>? predictionTypes,
    PlaceType placeTypeFilter,
  ) {
    if (predictionTypes == null || predictionTypes.isEmpty) {
      return false;
    }

    switch (placeTypeFilter) {
      case PlaceType.coordinates:
        return true;
      case PlaceType.address:
        return predictionTypes.contains('street_address') ||
            predictionTypes.contains('premise') ||
            predictionTypes.contains('subpremise');
      case PlaceType.locality:
        return predictionTypes.contains('locality') ||
            predictionTypes.contains('sublocality') ||
            predictionTypes.contains('postal_code') ||
            predictionTypes.contains('administrative_area_level_1') ||
            predictionTypes.contains('administrative_area_level_2') ||
            predictionTypes.contains('country');
    }
  }

  /// Given the string in the search bar, fetches a list of autocomplete
  /// suggestions from the Google service.
  Future<List<Map<String, String>>?> getAutocompleteSuggestions2({
    required String input,
    required NamedLatLng currentPosition,
    required PlaceType placeTypeFilter,
  }) async {
    if (input.trim().isEmpty) {
      return null;
    }
    try {
      final request = gmaps_places.AutocompletionRequest()..input = input;
      final gmaps.LatLng centerLatLng = gmaps.LatLng(
        currentPosition.latLng.latitude,
        currentPosition.latLng.longitude,
      );
      if (mapController != null) {
        LatLngBounds visibleRegion = await mapController!.getVisibleRegion();
        LatLng farLeft =
            visibleRegion.southwest; // Bottom-left or far-left corner
        LatLng farRight =
            visibleRegion.northeast; // Top-right or far-right corner

        double distanceInMeters = Geolocator.distanceBetween(
          farLeft.latitude,
          farLeft.longitude,
          farLeft
              .latitude, // Keep latitude constant to measure horizontal width
          farRight.longitude,
        );

        request.locationBias = gmaps.CircleLiteral(
          center: centerLatLng,
          radius: distanceInMeters,
        );
      }

      // If user enters a 5 digit number, we assume it is a zip code and only
      // look for regions, which includes zip codes.
      if (RegExp(r'^\d{5}$').hasMatch(input.trim())) {
        request.types = ['(regions)'];
      }

      //THIS IS WHERE I NEED TO ADD THE STUFF TO INCORPORATE PLACETYPE, with placeTypeFilter.

      final gmaps_places.AutocompleteResponse response = await _service
          .getPlacePredictions(request);

      // If no response or no predictions, return empty list
      if (response.predictions.isEmpty) {
        return [];
      }

      final List<Map<String, String>> results = [];

      // 6. Loop through and extract what TypeAheadField needs
      for (final p in response.predictions) {
        results.add({'description': p.description, 'place_id': p.placeId});
      }

      return results;
    } catch (e) {
      // Catch network errors or API quota limits silently so the UI doesn't
      // crash
      if (kDebugMode) {
        print('Error fetching autocomplete suggestions: $e');
      }
      return [];
    }
  }

  /// Method to convert [placeId] from google autocomplete service to latitude
  /// and longitude
  static Future<LatLng?> getLatLngFromPlaceId(String placeId) async {
    if (kDebugMode) {
      print(
        'starting _getLatLngFromPlaceId.  placeId: $placeId.  This is only ever called from TypeAheadField.onSelected',
      );
    }

    try {
      // Set up the API call.  You first instantiate the [gmaps_places.Place]
      // using [gmaps_places.PlaceOptions] to define the placeID.  Then, execute
      // the API call to actually fetch the information we want using
      // [gmaps_places.FetchFieldsRequest] and then
      // [gmaps_places.Place.fetchFields].  In this case, we want the location
      // field.
      final gmaps_places.PlaceOptions placeOptions = gmaps_places.PlaceOptions()
        ..id = placeId;
      final gmaps_places.Place place = gmaps_places.Place(placeOptions);
      final gmaps_places.FetchFieldsRequest fieldsRequest =
          gmaps_places.FetchFieldsRequest()..fields = ['location'];
      final JSAny? jsPromise = place.fetchFields(fieldsRequest);

      // Now that we have the promise of a response, we await it to get the
      // actual response. Then, since we know the response will be the
      // equivalent of a Dart Map, we use dartify() to convert the response to a
      // Dart [Map].  Keep in mind, we are manipulating the direct API response.
      // That response has one field that we care about, 'place'.  That holds
      // the actual Place object that was returned by the API.  Keep in mind,
      // though, that this Place object ONLY has the location property since
      // that was the only property we asked for. Instead of dartify(), we could
      // instead use the .hasProperty method for the JS Interop, but that does
      // not actually seem better.
      if (jsPromise != null) {
        // 4. Await the JS Promise conversion into a usable Dart response
        final JSAny? jsResponseAny = await (jsPromise as JSPromise).toDart;
        if (jsResponseAny == null) {
          if (kDebugMode) {
            print('inside _getLatLngFromPlaceId, jsResponseAny == null');
          }
          return null;
        } else {
          final dynamic dartResponse = jsResponseAny.dartify();
          if (dartResponse is Map && dartResponse.containsKey('place')) {
            final JSAny? dartPlaceAny = dartResponse['place'];
            if (dartPlaceAny == null) {
              if (kDebugMode) {
                print('dartPlaceAny is null');
              }
              return null;
              // I should actually do something here.  Why would it return null?
              // If there is a legitimate reason, I need to accomodate that in
              // the app.
            } else {
              final JSObject placeJSObject = dartPlaceAny as JSObject;
              final gmaps_places.Place placeGoogleObject =
                  placeJSObject as gmaps_places.Place;

              // Now that the response is a [gmaps_places.Place] object, we can
              // simply refer to its location property with a strongly typed
              // getter.  The only type safety issue is to handle nulls.
              if (placeGoogleObject.location != null) {
                // Because resolvedPlace.location is a LegacyJavaScriptObject,
                // we treat it as a JSObject, although we know that it is a
                // LatLng.(_JSObject_)
                final JSObject locationObj =
                    placeGoogleObject.location! as JSObject;

                // Since we know that locationObj is actually a
                // LatLng.(_JSObject_), we know we can use these getter methods
                // to get the coordinates.
                final JSNumber jsLat = locationObj.callMethod('lat'.toJS);
                final JSNumber jsLng = locationObj.callMethod('lng'.toJS);

                if (kDebugMode) {
                  print(
                    'inside _getLatLngFromPlaceId, placeGoogleObject.location worked...about to return LatLng',
                  );
                }
                return LatLng(jsLat.toDartDouble, jsLng.toDartDouble);
              } else {
                if (kDebugMode) {
                  print('placeGoogleObject did not work');
                }
              }
            }
          } else {
            if (dartResponse is Map) {
              if (kDebugMode) {
                print('dartPlace is Map: true');
              }
              if (kDebugMode) {
                print(
                  'dartPlace.containsKey('
                  'place'
                  '): ${dartResponse.containsKey('place')}',
                );
              }
              if (kDebugMode) {
                print('dartPlace.keys.toList(): ${dartResponse.keys.toList()}');
              }
            } else {
              if (kDebugMode) {
                print('dartPlace is Map: false');
              }
            }
          }
        }
      } else {
        if (kDebugMode) {
          print('inside _getLatLngFromPlaceId, jsPromise == null');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print("Error fetching modern place coordinates: $e");
      }
    }
    if (kDebugMode) {
      print('about to leave _getLatLngFromPlaceId');
    }
    return null;
  }

  /// Method to convert a [LatLng] to an actual address, [NamedLatLng], taking
  /// into account the [PlaceType] filter.  This method is called, for instance,
  /// when a user taps a place on the map or when there is a place already
  /// selected and then the user changes the [PlaceType] filter app setting.
  static Future<NamedLatLng> getNamedLatLngFromLatLng(
    LatLng position,
    PlaceType placeTypeFilter,
  ) async {
    if (kDebugMode) {
      print(
        'starting getNamedLatLngFromLatLng.  position.latitude: '
        '${position.latitude},   position.longitude: ${position.longitude}.  '
        'This is called from GoogleMaps.onTap among other places.',
      );
    }
    try {
      final gmaps_geo.Geocoder geocoder = gmaps_geo.Geocoder();

      final gmaps.LatLng latLng = gmaps.LatLng(
        position.latitude,
        position.longitude,
      );

      final gmaps_geo.GeocoderRequest request = gmaps_geo.GeocoderRequest()
        ..location = latLng;

      final Future<gmaps_geo.GeocoderResponse> jsPromise = geocoder.geocode(
        request,
      );

      final gmaps_geo.GeocoderResponse jsResponseAny = await jsPromise;

      final dynamic dartResponse = jsResponseAny.dartify();

      if (dartResponse is Map && dartResponse.containsKey('results')) {
        final dynamic resultsList = dartResponse['results'];
        if (resultsList is List && resultsList.isNotEmpty) {
          switch (placeTypeFilter) {
            case PlaceType.address:
              final Object? streetResult = resultsList.firstWhereOrNull((r) {
                if (r is Map && r['types'] is List) {
                  final List types = r['types'] as List;
                  return types.contains('street_address') ||
                      types.contains('route');
                } else {
                  return false;
                }
              });

              if (streetResult != null) {
                if (streetResult is Map &&
                    streetResult.containsKey('formatted_address') &&
                    streetResult.containsKey('geometry') &&
                    streetResult['geometry'].containsKey('location')) {
                  final NamedLatLng result = NamedLatLng.fromJSLocation(
                    name: streetResult['formatted_address'].toString(),
                    jsLocation: streetResult['geometry']['location'],
                    placeType: PlaceType.address,
                  );
                  return result;
                }
              }

            case PlaceType.locality:
              if (kDebugMode) {
                print('about to look through results for a locality type');
                print('resultsList: $resultsList');
              }

              const List<String> cityLevelTypes = [
                'locality',
                'administrative_area_level_3',
                'postal_code',
                'sublocality',
                'neighborhood',
                'administrative_area_level_2',
              ];

              Object? cityResult;
              for (final String targetType in cityLevelTypes) {
                cityResult = resultsList.firstWhereOrNull((r) {
                  if (r is Map && r['types'] is List) {
                    return (r['types'] as List).contains(targetType);
                  }
                  return false;
                });
                if (cityResult != null) break;
              }

              print('found this: cityResult: $cityResult');

              if (cityResult != null) {
                if (cityResult is Map &&
                    cityResult.containsKey('formatted_address') &&
                    cityResult.containsKey('geometry') &&
                    cityResult['geometry'].containsKey('location')) {
                  if (kDebugMode) {
                    print('cityResult[\'types\']: ${cityResult['types']}');
                    print(
                      'cityResult[\'formatted_address\']: ${cityResult['formatted_address']}',
                    );
                    print(
                      'cityResult[\'geometry\'][\'location\']: ${cityResult['geometry']['location']}',
                    );
                    print(
                      'cityResult[\'formatted_address\']: ${cityResult['formatted_address']}',
                    );
                  }
                  final NamedLatLng result = NamedLatLng.fromJSLocation(
                    name: cityResult['formatted_address'].toString(),
                    jsLocation: cityResult['geometry']['location'],
                    placeType: PlaceType.locality,
                  );
                  if (kDebugMode) {
                    print('result: $result');
                  }
                  return result;
                }
              }

              // final Object? nonPlusCodeResult =
              //   resultsList.firstWhereOrNull(( r, ) { if (r is Map &&
              // r['types'] is List) { return !(r['types'] as
              //   List).contains('plus_code'); } return false; }); if
              //     (nonPlusCodeResult is Map &&
              //   nonPlusCodeResult.containsKey('formatted_address') &&
              //   nonPlusCodeResult.containsKey('geometry') &&
              // nonPlusCodeResult['geometry'].containsKey('location')) { final
              // NamedLatLng result = NamedLatLng.fromJSLocation( name:
              //     nonPlusCodeResult['formatted_address'].toString(),
              //     jsLocation: nonPlusCodeResult['geometry']['location'], );
              //     return result; }
              break;

            case PlaceType.coordinates:
              break;
          }
        }
      }
    } catch (e) {
      print(e);
    }
    final NamedLatLng result = NamedLatLng.fromUnnamedLatLng(latLng: position);
    return result;
  }
}

/// Global class with static fields that tracks frames built by the Flutter
/// architecture.  This is primarily intended to be used in print() calls for
/// easier debugging.
abstract final class LayoutFrameTracker {
  static int frame = 0;
  static bool _hooked = false;

  static void ensureInstalled() {
    if (!kDebugMode || _hooked) return;
    _hooked = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      frame++;
    });
  }
}
