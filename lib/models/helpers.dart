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

import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:color_map/color_map.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../main.dart';
import 'errors.dart';
import 'main_notifiers.dart';

/// Flag used throughout the app to toggle extra printing to console.
const kDebugMode = true;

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
  });

  NamedLatLng.fromMap({required Map<String, dynamic> inputMap})
    : name = inputMap['name'],
      latitudeRaw = inputMap['lat'],
      longitudeRaw = inputMap['lon'];

  NamedLatLng.fromLatLng({required LatLng latLng, required this.name})
    : latitudeRaw = latLng.latitude,
      longitudeRaw = latLng.longitude;

  final String name;
  final double latitudeRaw;
  final double longitudeRaw;

  @override
  double get latitude => latitudeRaw.latitudeFix();
  @override
  double get longitude => longitudeRaw.longitudeFix();
  LatLng get latLng => LatLng(latitude, longitude);

  Map<String, dynamic> get toMap => {
    'name': name,
    'lat': latitude,
    'lon': longitude,
  };
  Map<String, Object> get toObjMap => {
    'name': name,
    'lat': latitude,
    'lon': longitude,
  };

  String get toJSONString => jsonEncode(toMap);

  @override
  String toString() => 'name: $name, lat: $latitude, lon: $longitude';

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NamedLatLng &&
            other.name == name &&
            other.latitude == latitude &&
            other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(name, latitude, longitude);

  @override
  Object toJson() => toMap;
}

/// {@template ChartSettings}
///
/// A container for the inputs driving the
/// visualization(s) currently being displayed.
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
  }) : defaultYear = defaultYear ?? tz.TZDateTime.now(tz.UTC).year,
       twelveHour = twelveHour ?? true,
       colorScheme = colorScheme ?? namedColorMaps.first;

  final NamedLatLng? defaultLocation;
  final bool twelveHour;
  final int? defaultYear;
  final NamedColorMap colorScheme;

  factory AppSettings.fromSaved(SharedPreferences prefs) {
    NamedLatLng? newDefaultLocation;
    bool twelveHour = true;
    int? newDefaultYear;
    NamedColorMap? newColorScheme;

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
      twelveHour: twelveHour,
      defaultYear: newDefaultYear,
      colorScheme: newColorScheme,
    );
  }

  @override
  String toString() =>
      'SavedAppSettings, defaultLocation: $defaultLocation, twelveHour: $twelveHour, year: $defaultYear, colorScheme: $colorScheme)';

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
        other.colorScheme == colorScheme;
  }

  @override
  int get hashCode =>
      Object.hash(defaultLocation, twelveHour, defaultYear, colorScheme);
}

/// [Future] function that converts the raw data in OrbSolValues into an actual
/// [ui.Image] and packages that along with a structured list of the actual sun strength data.  Sometimes, this [ui.Image] is later wrapped inside of a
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

const double kButtonTapTargetPadding = 4.0;

/// {@template MainScaffoldDrawer}
///
/// Widget re-used as [Scaffold.drawer] in any screen in the app.
///
/// {@endtemplate}
class MainScaffoldDrawer extends StatelessWidget {
  /// {@macro MainScaffoldDrawer}
  const MainScaffoldDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        children: [
          ListTile(
            onTap: () {
              final bool currentTwelveHour =
                  context.read<SavedAppSettingsNot>().value?.twelveHour ?? true;
              if (kDebugMode) {
                print('currentTwelveHour: $currentTwelveHour');
              }
              context.read<SavedAppSettingsNot>().updateTwelveHour(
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
          ExpansionTile(
            title: Text('Dev only'),
            children: [
              ListTile(
                onTap: () =>
                    context.read<SavedAppSettingsNot>().clearSettings(),
                title: Text('Wipe defaults'),
              ),
              ListTile(
                onTap: () {
                  WidgetsFlutterBinding.ensureInitialized();
                  // savedSettings = SavedSettingsNotifier();
                  runApp(MyApp(key: UniqueKey()));
                },
                title: Text('Restart app'),
              ),
            ],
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
  /// to [SavedAppSettingsNot] if the users selects the OK button.
  DateTime currentYear = DateTime.now();

  @override
  void initState() {
    super.initState();
    int? potentialSavedYear = context
        .read<SavedAppSettingsNot>()
        .value
        ?.defaultYear;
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
            context.read<SavedAppSettingsNot>().updateYear(currentYear.year);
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

// @JS('Object')
// extension type JSObjectClass._(JSObject _) implements JSObject {
//   external static JSArray<JSString> keys(JSObject object);
// }

// List<String> inspectObject(JSObject someJsObject) {
//   // Get the keys as a JavaScript Array of JS Strings
//   final JSArray<JSString> jsKeys = JSObjectClass.keys(someJsObject);

//   // Convert it cleanly to a standard Dart List<String> to view or loop over
//   final List<String> dartKeys = jsKeys.toDart
//       .map((jsStr) => jsStr.toDart)
//       .toList();

//   // Now you can safely use it like a regular list:

//   return dartKeys;
// }

typedef C<T> = Consumer<T>;
typedef S<A, S> = Selector<A, S>;
typedef CNP<T extends ChangeNotifier?> = ChangeNotifierProvider<T>;
typedef CNPP<T, R extends ChangeNotifier?> = ChangeNotifierProxyProvider<T, R>;
typedef CNPP2<T, T2, R extends ChangeNotifier?> =
    ChangeNotifierProxyProvider2<T, T2, R>;

/// {@template FlexibleSometimesWidget}
///
/// This widget is inteded to be a child of a [RowToColumnRenderWidget].  It
/// allows its child to be flexible in the Row layout, the Column layout, both,
/// or neither.
///
/// {@endtemplate}
class FlexibleSometimesWidget
    extends ParentDataWidget<RowToColumnRenderParentData> {
  /// The flex value when this widget is laid out horizontally.  This is ignored
  /// if rowColumnCutoffWidth or maxWidthRow is set.
  final int flexH;

  /// The FlexFit setting when this widget is laid out horizontally.  This is
  /// ignored if rowColumnCutoffWidth or maxWidthRow is set.
  final FlexFit? fitH;

  /// The flex value when this widget is laid out vertically.  This is never
  /// ignored.
  final int flexV;

  /// The FlexFit setting when this widget is laid out vertically.  This is
  /// never ignored.
  final FlexFit? fitV;

  /// Theoretically, a manually set minimum width this widget needs before it
  /// triggers a column layout.  The widget could easily be laid out than this
  /// if it requests to be. Setting this causes flexH and fitH to be ignored.
  final double? rowColumnCutoffWidth;

  /// An artificial cap on the width of this widget when laid out in a row.
  /// Even if it asks to be more, it will not be allowed to be, when laid out in
  /// a row. Setting this causes flexH and fitH to be ignored.
  final double? maxWidthRow;

  /// Constructor to create [FlexibleSometimesWidget] that has a
  /// [rowColumnCutOffWidth] and a [maxWidthRow] (i.e., a min and a max) instead
  /// of defining a FlexFit
  const FlexibleSometimesWidget.minMax({
    super.key,
    this.rowColumnCutoffWidth,
    this.maxWidthRow,
    this.flexV = 1,
    this.fitV,
    required super.child,
  }) : fitH = null,
       flexH = 1;

  /// Constructor to create [FlexibleSometimesWidget] that has a
  /// defines a FlexFit horizontally instead of the min/max approach
  const FlexibleSometimesWidget.flexH({
    super.key,
    this.flexH = 1,
    required this.fitH,
    this.flexV = 1,
    this.fitV,
    required super.child,
  }) : rowColumnCutoffWidth = null,
       maxWidthRow = null;

  /// Constructor to create [FlexibleSometimesWidget] that lays out as a
  /// standard widget, not using FlexFit or the min/max approach
  const FlexibleSometimesWidget.rigidH({
    super.key,
    this.flexV = 1,
    this.fitV,
    required super.child,
  }) : fitH = null,
       flexH = 1,
       rowColumnCutoffWidth = null,
       maxWidthRow = null;

  /// This method updates the parentData member of the passed renderObject
  /// according to this widget's values.  The [RenderObject] passed to this
  /// method is that created by this widget's child widget.  This method,
  /// however, is called by parent [RowToColumnRenderObject].
  @override
  void applyParentData(RenderObject renderObject) {
    // This is where the magic happens. This method is called automatically by
    // the framework.

    // 1. Grab the child's ParentData object and cast it to your custom type
    final RowToColumnRenderParentData parentData =
        renderObject.parentData as RowToColumnRenderParentData;

    bool needsLayout = false;

    // 2. Update your custom fields, checking if they actually changed

    if (parentData.rowColumnCutoffWidth != rowColumnCutoffWidth) {
      parentData.rowColumnCutoffWidth = rowColumnCutoffWidth;
      needsLayout = true;
    }

    if (parentData.maxWidthRow != maxWidthRow) {
      parentData.maxWidthRow = maxWidthRow;
      needsLayout;
    }

    if (parentData.flexH != flexH) {
      parentData.flexH = flexH;
      needsLayout = true;
    }

    if (parentData.fitH != fitH) {
      parentData.fitH = fitH;
      needsLayout = true;
    }
    if (parentData.flexV != flexV) {
      parentData.flexV = flexV;
      needsLayout = true;
    }

    if (parentData.fitV != fitV) {
      parentData.fitV = fitV;
      needsLayout = true;
    }

    // 3. If any values changed, alert the parent (the RowToColumnRenderObject)
    // that it needs to recalculate its layout on the next frame.
    if (needsLayout) {
      final RenderObject targetParent = renderObject.parent!;
      targetParent.markNeedsLayout();
    }
  }

  // (Optional but highly recommended) This tells Flutter to throw a helpful
  // error if a developer tries to use this widget outside of your specific
  // custom MultiChildRenderObjectWidget.
  @override
  Type get debugTypicalAncestorWidgetClass => RowToColumnRenderWidget;
}

/// {@template RowToColumnRenderWidget}
/// 
/// Widget associated with [RowToColumnRenderObject].  All parameters passed
/// through directly, or nearly so, to that Render Object.
///
/// This widget is designed to lay its children out in a simulated [Row] if
/// there is enough width available.  If not, it lays them out similar to a
/// [Column].
///
/// Because of these two potential layout options, there are two sets of the
/// typical Row/Column configuring parameters, [MainAxisAlignment],
/// [MainAxisSize], [CrossAxisAlignment], and spacing.
///
/// Any standard widget can be used as a child, but subclasses of [Flexible]
/// will not work the way they would in a Row or Column.  Instead, for widgets
/// that should be flexible or are sometimes flexible, use
/// [FlexibleSometimesWidget].
///
/// Overview or layout process:
/// - First, object checks if there is enough width available to lay out as a
///   row.   To do this, it ignores flexible widgets, adds the widths of rigid
///   widgets and the minimum cutoff widths of min/max widgets.  If there is
///   enough width, this object will definitely lay out as a row.
/// - Laying out as a row:
/// -- Check if there is enough wdith available for rigid children and for
/// min/max children to get their fulll cutoff widths.
/// -- If so:
/// --- Size rigid children and min/max children.  Then, size expanded and loose children according
/// to remaining size.
/// --- If there is no size left over, flexible children get no size.
/// --- After sizing, determine location based on alignments.
/// -- If not:
/// --- Size rigid children.  All the remaining width will be given to the
/// min/max children.  Go through an iterative process to distribute width so
/// that each min/max child gets the same amount until it hits its cutoff.  At
/// that point, it stops and gets that width.  The remaining width continues to
/// be handed out to min/max children that have not yet hit their min/max
/// widths.
/// - Laying out as a columne:
/// 
///
/// {@endtemplate}
class RowToColumnRenderWidget extends MultiChildRenderObjectWidget {
  /// {@macro RowToColumnRenderWidget}
  const RowToColumnRenderWidget({
    super.key,
    this.rowMainAxisAlignment = MainAxisAlignment.start,
    this.rowMainAxisSize = MainAxisSize.max,
    this.rowCrossAxisAlignment = CrossAxisAlignment.start,
    this.columnMainAxisAlignment = MainAxisAlignment.start,
    this.columnMainAxisSize = MainAxisSize.max,
    this.columnCrossAxisAlignment = CrossAxisAlignment.start,
    this.rowSpacing = 0,
    this.columnSpacing = 0,
    super.children,
  });

  /// [MainAxisAlignment] to use if laying out as a [Row].  See also
  /// [Row.mainAxisAlignment]
  final MainAxisAlignment rowMainAxisAlignment;

  /// [MainAxisSize] to use if laying out as a [Row].  See also
  /// [Row.mainAxisSize]
  final MainAxisSize rowMainAxisSize;

  /// [CrossAxisAlignment] to use if laying out as a [Row].  See also
  /// [Row.crossAxisAlignment]
  final CrossAxisAlignment rowCrossAxisAlignment;

  /// [MainAxisAlignment] to use if laying out as a [Column].  See also
  /// [Column.mainAxisAlignment]
  final MainAxisAlignment columnMainAxisAlignment;

  /// [MainAxisSize] to use if laying out as a [Column].  See also
  /// [Column.mainAxisSize]
  final MainAxisSize columnMainAxisSize;

  /// [CrossAxisAlignment] to use if laying out as a [Column].  See also
  /// [Column.crossAxisAlignment]
  final CrossAxisAlignment columnCrossAxisAlignment;

  /// [double] to use if laying out as a [Row].  See also [Row.spacing]
  final double rowSpacing;

  /// [double] to use if laying out as a [Column].  See also [Column.spacing]
  final double columnSpacing;

  @override
  RowToColumnRenderObject createRenderObject(BuildContext context) {
    if (kDebugMode) {
      print('Running RowToColumnRenderWidget.creatRenderObject for key: $key');
    }
    return RowToColumnRenderObject(
      rowMainAxisAlignment: rowMainAxisAlignment,
      rowMainAxisSize: rowMainAxisSize,
      rowCrossAxisAlignment: rowCrossAxisAlignment,
      columnMainAxisAlignment: columnMainAxisAlignment,
      columnMainAxisSize: columnMainAxisSize,
      columnCrossAxisAlignment: columnCrossAxisAlignment,
      rowSpacing: rowSpacing,
      columnSpacing: columnSpacing,
      keyText: key.toString(),
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RowToColumnRenderObject renderObject,
  ) {
    if (kDebugMode) {
      print('Running RowToColumnRenderWidget.updateRenderObject for key: $key');
    }
    renderObject
      ..rowMainAxisAlignment = rowMainAxisAlignment
      ..rowMainAxisSize = rowMainAxisSize
      ..rowCrossAxisAlignment = rowCrossAxisAlignment
      ..columnMainAxisAlignment = columnMainAxisAlignment
      ..columnMainAxisSize = columnMainAxisSize
      ..columnCrossAxisAlignment = columnCrossAxisAlignment
      ..rowSpacing = rowSpacing
      ..columnSpacing = columnSpacing
      ..keyText = key.toString();
  }
}

/// {@template RowToColumnRenderParentData}
/// 
/// Customized version of [FlexParentData] that is intended to be used for
/// children of [RowToColumnRenderWidget].  See [FlexibleSometimesWidget] for
/// definitions of parameters.
///
/// Note that this class has overriden setters that handle the occurence when
/// Flexible or Expanded widgets set their flex or fit values.
/// 
/// {@endtemplate}
class RowToColumnRenderParentData extends FlexParentData {
  /// {@macro RowToColumnRenderParentData}
  RowToColumnRenderParentData({
    this.flexV = 0,
    this.fitV,
    this.flexH = 0,
    this.fitH,
    double? rowColumnCutoffWidth,
    double? maxWidthRow,
  }) : _rowColumnCutoffWidth = rowColumnCutoffWidth ?? 0,
       _maxWidthRow = maxWidthRow ?? double.infinity;

  int flexV;
  FlexFit? fitV;
  int flexH;
  FlexFit? fitH;
  double _rowColumnCutoffWidth;
  double _maxWidthRow;

  double get maxWidthRow => _maxWidthRow;
  set maxWidthRow(double? value) {
    if (value == _maxWidthRow) return;
    _maxWidthRow = value ?? double.infinity;
  }

  double get rowColumnCutoffWidth => _rowColumnCutoffWidth;
  set rowColumnCutoffWidth(double? value) {
    if (value == _rowColumnCutoffWidth) return;
    _rowColumnCutoffWidth = value ?? 0;
  }

  // Intercept the Expanded widget writing to 'flex'
  @override
  set flex(int? value) {
    super.flex = value;
    flexH = value ?? 0;
    flexV = value ?? 0;
  }

  // Intercept the Expanded widget writing to 'fit'
  @override
  set fit(FlexFit? value) {
    super.fit = value;
    fitH = value;
    fitV = value;
  }
}

/// {@template RowToColumnRenderObject}
///
/// Render Object configured by [RowToColumnRenderWidget].  All parameters
/// passed directly, or nearly so, from that widget.
///
///
/// {@endtemplate}
/// 
/// Note from widget:
/// 
/// {@macro RowToColumnRenderWidget}
class RowToColumnRenderObject extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, RowToColumnRenderParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          RowToColumnRenderParentData
        > {
  /// {@macro RowToColumnRenderObject}
  RowToColumnRenderObject({
    required this._rowMainAxisAlignment,
    required this._rowMainAxisSize,
    required this._rowCrossAxisAlignment,
    required this._columnMainAxisAlignment,
    required this._columnMainAxisSize,
    required this._columnCrossAxisAlignment,
    required this._rowSpacing,
    required this._columnSpacing,
    this.keyText,
  });

  /// The key of the widget passed as a string.  This is for tracking/debugging
  /// purposes only.
  String? keyText;

  MainAxisAlignment _rowMainAxisAlignment;
  MainAxisAlignment get rowMainAxisAlignment => _rowMainAxisAlignment;
  set rowMainAxisAlignment(MainAxisAlignment value) {
    _rowMainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _rowMainAxisSize;
  MainAxisSize get rowMainAxisSize => _rowMainAxisSize;
  set rowMainAxisSize(MainAxisSize value) {
    _rowMainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _rowCrossAxisAlignment;
  CrossAxisAlignment get rowCrossAxisAlignment => _rowCrossAxisAlignment;
  set rowCrossAxisAlignment(CrossAxisAlignment value) {
    _rowCrossAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisAlignment _columnMainAxisAlignment;
  MainAxisAlignment get columnMainAxisAlignment => _columnMainAxisAlignment;
  set columnMainAxisAlignment(MainAxisAlignment value) {
    _columnMainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _columnMainAxisSize;
  MainAxisSize get columnMainAxisSize => _columnMainAxisSize;
  set columnMainAxisSize(MainAxisSize value) {
    _columnMainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _columnCrossAxisAlignment;
  CrossAxisAlignment get columnCrossAxisAlignment => _columnCrossAxisAlignment;
  set columnCrossAxisAlignment(CrossAxisAlignment value) {
    _columnCrossAxisAlignment = value;
    markNeedsLayout();
  }

  double _rowSpacing;
  double get rowSpacing => _rowSpacing;
  set rowSpacing(double value) {
    _rowSpacing = value;
    markNeedsLayout();
  }

  double _columnSpacing;
  double get columnSpacing => _columnSpacing;
  set columnSpacing(double value) {
    _columnSpacing = value;
    markNeedsLayout();
  }

  /// This method is critical.  This makes sure that any child of this render
  /// object whose ParentData is not already a RowToColumnParentData becomes one
  /// now.  I have already made sure
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! RowToColumnRenderParentData) {
      child.parentData = RowToColumnRenderParentData();
    }
  }

  @override
  void performLayout() {
    if (kDebugMode) {
      print(
        'starting performLayout for RowToColumnRenderObject tied to widget with key: $keyText, maxWidth: ${constraints.maxWidth}, minWidth: ${constraints.minWidth}',
      );
    }
    if (kDebugMode) {
      print('Constraints: $constraints');
    }
    if (kDebugMode) {
      print('Attached: $attached');
    }
    if (kDebugMode) {
      print('Parent data dirty/null: ${parentData == null}');
    }

    RenderBox? child = firstChild;
    int totalFlexH = 0;

    // Lists to keep track of who is who / These children are laid out simply
    //and directly.
    List<RenderBox> rigidHChildren = [];

    /// These children are flexible with flexfit loose when in a row layout.
    List<RenderBox> looseHChildren = [];

    /// These children are flexible with flexfit expanded when in a row layout.
    List<RenderBox> expandedHChildren = [];

    /// These children are flexible when in a row layout.
    List<RenderBox> flexibleHChildren() => [
      ...looseHChildren,
      ...expandedHChildren,
    ];

    /// These children have either a rowColumnCutoffWidth or a maxWidthRow.  A
    /// rowColumnCutoffWidth is a minimum width that, if they are only allowed
    /// less width, they force this Render object to layout as a column.  A
    /// maxWidthRow defines that max width this child should be allowed to have
    /// regardless of how much is available.
    List<RenderBox> minMaxHChildren = [];

    // Group children by whether flexible
    while (child != null) {
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      if (kDebugMode) {
        print(
          '$keyText: categorizing a child at the start.  Child data: '
          'childParentData.fitH: ${childParentData.fitH}, childParentData.flexH: ${childParentData.flexH}.',
        );
      }
      if (childParentData.rowColumnCutoffWidth > 0 ||
          childParentData.maxWidthRow < double.infinity) {
        minMaxHChildren.add(child);
      } else if (childParentData.fitH == FlexFit.loose &&
          childParentData.flexH > 0) {
        // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
        looseHChildren.add(child);
        totalFlexH += childParentData.flexH;
      } else if (childParentData.fitH == FlexFit.tight &&
          childParentData.flexH > 0) {
        // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
        expandedHChildren.add(child);
        totalFlexH += childParentData.flexH;
      } else {
        // This child is rigid. It is safe to use unbounded constraints.
        rigidHChildren.add(child);
      }
      child = childParentData.nextSibling;
    }

    final int qtyAllChildren =
        rigidHChildren.length +
        minMaxHChildren.length +
        flexibleHChildren().length;

    double Function(double height, double rowLargestChildHeight) calcY;
    final double rowChildMinHeight;

    switch (rowCrossAxisAlignment) {
      case CrossAxisAlignment.start:
        calcY = (double height, double rowLargestChildHeight) => 0;
        rowChildMinHeight = 0;
        break;
      case CrossAxisAlignment.stretch:
        calcY = (double height, double rowLargestChildHeight) => 0;
        rowChildMinHeight = constraints.maxHeight;
        break;
      case CrossAxisAlignment.end:
        calcY = (double height, double rowLargestChildHeight) =>
            rowLargestChildHeight - height;
        rowChildMinHeight = 0;
        break;
      case CrossAxisAlignment.center:
      case CrossAxisAlignment.baseline:
        rowChildMinHeight = 0;
        calcY = (double height, double rowLargestChildHeight) =>
            (rowLargestChildHeight - height) / 2;
        break;
    }

    /// This is the smallest total parent width that would allow this to be laid
    /// out as a row.
    double minRowWidthRequiredByAllChildren = 0;

    if (kDebugMode) {
      print(
        '$keyText: first step after categorizing children is to lay out minMaxChildren with given cutoff row width and rigid children to determine if it can be a row',
      );
    }

    /// Decide if row or column by laying out min/max Children and rigid
    /// children.   Loose and Expanded children are allowed to be given zero
    /// width.
    for (final RenderBox child in minMaxHChildren) {
      if (kDebugMode) {
        print(
          '$keyText: beginning to lay out a minMaxChild with rowColumnCutoffWidth, child.runtimeType: ${child.runtimeType}',
        );
      }
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      minRowWidthRequiredByAllChildren += childParentData.rowColumnCutoffWidth;
    }

    for (final RenderBox child in rigidHChildren) {
      if (kDebugMode) {
        print(
          '$keyText: beginning to lay out a rigid child, child.runtimeType: ${child.runtimeType}',
        );
      }
      child.layout(
        BoxConstraints(
          minWidth: 0,
          maxWidth: double.infinity,
          minHeight: rowChildMinHeight,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      minRowWidthRequiredByAllChildren += child.size.width;
    }

    minRowWidthRequiredByAllChildren += rowSpacing * (qtyAllChildren - 1);

    if (kDebugMode) {
      print(
        '$keyText: calculated minRowWidth: $minRowWidthRequiredByAllChildren, and constraints.maxWidth: $constraints.maxWidth, and anyFlexible: ${flexibleHChildren().isNotEmpty}',
      );
    }

    MainAxisSize effectiveRowMainAxisSize =
        rowMainAxisSize; // Move this into the if statements for better clarity

    if (minRowWidthRequiredByAllChildren <= constraints.maxWidth) {
      // layout as a row

      if (kDebugMode) {
        print(
          '$keyText, going to lay out as a row because minRowWidthRequiredByAllChildren <= constraints.maxWidth',
        );
      }

      double takenWidth = 0; // This value tracks how much width is used by children and then is used in layout out their x locations.

      // Now that we know it will be a row, check for row-specific throw
      // conditions
      if (expandedHChildren.isNotEmpty) {
        effectiveRowMainAxisSize = MainAxisSize.max;
        if (constraints.maxWidth.isInfinite) {
          throw 'RowToColumnRenderObject is trying to be a row but was given inifinite width also given at least one expanded child';
        }
      } else if (constraints.maxWidth.isInfinite) {
        effectiveRowMainAxisSize = MainAxisSize.min;
      }
      if (rowCrossAxisAlignment == CrossAxisAlignment.stretch &&
          constraints.maxHeight.isInfinite) {
        throw 'RowToColumnRenderOject is trying to be a row but given infinite maxHeight and rowCrossAxisAlingment of stretch and is trying to lay out as a row.  This is not possible.';
      }

      /// Figure out situation of width, compared to minMax children's
      /// preferences, for instance.
      double rowWidthRequestedByRigidAndMinMaxChildren = 0;

      if (kDebugMode) {
        print(
          '$keyText: now we need to know if there is enough width for all minMaxChildren to get their desired widths.  So, we will lay them each out as big as thier self-imposed maxRowWidth is to see what they actually WANT to be.  Then, we will check that against the space we have.',
        );
      }

      for (final RenderBox child in minMaxHChildren) {
        if (kDebugMode) {
          print(
            '$keyText: laying out a minMaxChild with min at rowColumnCutoffWidth and max at maxWidthRow, child.runtimeType: ${child.runtimeType}',
          );
        }
        final RowToColumnRenderParentData childParentData =
            child.parentData as RowToColumnRenderParentData;
        child.layout(
          BoxConstraints(
            minWidth: childParentData.rowColumnCutoffWidth,
            maxWidth: childParentData.maxWidthRow,
            minHeight: rowChildMinHeight,
            maxHeight: constraints.maxHeight,
          ),
          parentUsesSize: true,
        );
        rowWidthRequestedByRigidAndMinMaxChildren += child.size.width;
      }

      double rowLargestChildHeight = 0;
      final double renderObjectWidth;

      for (final RenderBox child in rigidHChildren) {
        rowWidthRequestedByRigidAndMinMaxChildren += child.size.width;
        rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
      }

      rowWidthRequestedByRigidAndMinMaxChildren +=
          rowSpacing * (qtyAllChildren - 1);

      final bool minMaxHChildrenGetRequestedWidths =
          rowWidthRequestedByRigidAndMinMaxChildren <= constraints.maxWidth;

      MainAxisAlignment effectiveRowMainAxisAlignment = rowMainAxisAlignment;

      if (kDebugMode) {
        print(
          '$keyText: minMaxHChildrenGetRequestedWidths: $minMaxHChildrenGetRequestedWidths, rowWidthRequestedByRigidAndMinMaxChildren: $rowWidthRequestedByRigidAndMinMaxChildren',
        );
      }

      if (minMaxHChildrenGetRequestedWidths) {
        /// There is enough available width for minmax children to get their
        /// full requested widths.  They will get exactly that and not be forced
        /// bigger. Any extra width will therefore need to be allocated to
        /// flexible and/or expanded children, if they exist.

        for (final child in minMaxHChildren) {
          rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
        }

        if (effectiveRowMainAxisSize == MainAxisSize.min) {
          /// Since effectiveRowMainAxisSize is min, we know that there are NO
          /// Expanded children.  There still could be flexible loose children,
          /// however.  If they are able to reach their desired widths, then
          /// they function like non-flexible children. We also know that, if
          /// maxWidth was finite and MainAxisSize.max, MainAxisSize would have
          /// been forced to become min.

          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisSize: $effectiveRowMainAxisSize, now inside .min.  takenWidth will be set equal to rowWidthRequestedByRigidAndMinMaxChildren.  If there are looseHChildren, they will be laid out and their widths added to it.  If not, takenWidth is done.',
            );
          }

          effectiveRowMainAxisAlignment = MainAxisAlignment
              .start; // Since MainAxisSize.min, MainAxisAlignment becomes moot.

          takenWidth = rowWidthRequestedByRigidAndMinMaxChildren;

          if (looseHChildren.isNotEmpty) {
            if (kDebugMode) {
              print(
                '$keyText: looseHChildren.isNotEmpty: $looseHChildren.isNotEmpty, looseHChildren.isNotEmpty found to be true',
              );
            }
            if (takenWidth < constraints.maxWidth) {
              if (kDebugMode) {
                print(
                  '$keyText: after laying our rigid children, and given MainAxisSize.min, there is remaining width allocatable to loose children',
                );
              }
              List<RenderBox> flexibleHChildrenRequiringLayout =
                  flexibleHChildren();
              int nextIterationTotalFlexH = totalFlexH;
              int thisIterationTotalFlexH = 0;

              /// During this loop, thisIterationTotalFlexH tracks the sum of
              /// flex values for children that have not yet hit a maximum in
              /// previous iterations.  nextIterationTotalFlexH keeps a running
              /// tally of children who, after this iteration still have not hit
              /// their max.  These values will be different at the end of an
              /// iteration if and only if at least one child hits its maximum.
              /// If that doesn't happen during an iteration, you can stop
              /// looping because nothing will change any more.
              while (flexibleHChildrenRequiringLayout.isNotEmpty &&
                  thisIterationTotalFlexH != nextIterationTotalFlexH) {
                thisIterationTotalFlexH = nextIterationTotalFlexH;
                nextIterationTotalFlexH = 0;
                double remainingWidth = max(
                  0,
                  constraints.maxWidth - takenWidth,
                );
                double widthPerFlex =
                    remainingWidth / max(thisIterationTotalFlexH, 1);
                for (final RenderBox child in [
                  ...flexibleHChildrenRequiringLayout,
                ]) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double maxWidthThisChild =
                      widthPerFlex * childParentData.flexH;
                  child.layout(
                    BoxConstraints(
                      minWidth: 0,
                      maxWidth: maxWidthThisChild,
                      minHeight: rowChildMinHeight,
                      maxHeight: constraints.maxHeight,
                    ),
                    parentUsesSize: true,
                  );
                  if (child.size.width < maxWidthThisChild) {
                    flexibleHChildrenRequiringLayout.remove(child);
                    takenWidth += child.size.width;
                    rowLargestChildHeight = max(
                      rowLargestChildHeight,
                      child.size.height,
                    );
                  } else {
                    nextIterationTotalFlexH += childParentData.flexH;
                  }
                }
              }
              for (final RenderBox child in flexibleHChildrenRequiringLayout) {
                takenWidth += child.size.width;
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
              if (kDebugMode) {
                print(
                  '$keyText: finished laying out flexible loose children.  now, takenWidth: $takenWidth',
                );
              }
            } else {
              if (kDebugMode) {
                print(
                  '$keyText: after laying our rigid children, there is no space left for flexible loose children.  They will now be laid out with 0 width.',
                );
              }
              for (final RenderBox child in looseHChildren) {
                child.layout(
                  BoxConstraints(
                    minWidth: 0,
                    maxWidth: 0,
                    minHeight: rowChildMinHeight,
                    maxHeight: constraints.maxHeight,
                  ),
                  parentUsesSize: true,
                );
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
            }
          } else {
            if (kDebugMode) {
              print('$keyText: no looseHChildren found');
            }
          }

          if (kDebugMode) {
            print(
              '$keyText: takenWidth: $takenWidth, rowLargestChildHeight: $rowLargestChildHeight',
            );
          }

          renderObjectWidth = takenWidth;

          size = constraints.constrainDimensions(
            renderObjectWidth,
            rowLargestChildHeight,
          );

          if (kDebugMode) {
            print('$keyText: size: $size');
          }
        } else {
          // effectiveMainAxisSize is max

          if (kDebugMode) {
            print(
              '$keyText: effectiveMainAxisSize is max, effectiveRowMainAxisSize: $effectiveRowMainAxisSize.  This means that there COULD be expanded children and that contraints.maxWidth CANNOT be infinite',
            );
          }

          // There is enough available width for minmax children to get their
          // full requested widths and there may be additional space available.
          // All of that additional space, if available, will be given to the
          // flexible children, if they exist.  The minmax children will not be
          // forced bigger.  Since MainAxisSize.max, we know maxWidth is finite.

          renderObjectWidth = constraints.maxWidth;
          takenWidth = rowWidthRequestedByRigidAndMinMaxChildren;
          if (kDebugMode) {
            print(
              '$keyText: before checking for flexible children, takenWidth: $takenWidth and renderObjectWidth/constraints.maxWidth: $renderObjectWidth',
            );
          }
          if (flexibleHChildren().isNotEmpty) {
            if (kDebugMode) {
              print(
                '$keyText: flexibleHChildren is NOT empty.  Since rigid and minMax children were already laid out and get their entire desired widths, we will no just lay out the flexible children with the algorithm',
              );
            }

            if (takenWidth < constraints.maxWidth) {
              if (kDebugMode) {
                print(
                  '$keyText: after laying out rigid children, and given MainAxisSize.max, there is remaining width allocatable to flexbile children',
                );
              }
              if (looseHChildren.isNotEmpty) {
                if (kDebugMode) {
                  print(
                    '$keyText: there are more than zero loose children, so the full looping algorithm must be used',
                  );
                }
                List<RenderBox> flexibleHChildrenRequiringLayout =
                    flexibleHChildren();
                int nextIterationTotalFlexH = totalFlexH;
                int thisIterationTotalFlexH = 0;

                /// During this loop, thisIterationTotalFlexH tracks the sum of
                /// flex values for children that have not yet hit a maximum in
                /// previous iterations.  nextIterationTotalFlexH keeps a
                /// running tally of children who, after this iteration still
                /// have not hit their max.  These values will be different at
                /// the end of an iteration if and only if at least one child
                /// hits its maximum.  If that doesn't happen during an
                /// iteration, you can stop looping because nothing will change
                /// any more.
                while (flexibleHChildrenRequiringLayout.isNotEmpty &&
                    thisIterationTotalFlexH != nextIterationTotalFlexH) {
                  thisIterationTotalFlexH = nextIterationTotalFlexH;
                  nextIterationTotalFlexH = 0;
                  double remainingWidth = max(
                    0,
                    constraints.maxWidth - takenWidth,
                  );
                  double widthPerFlex =
                      remainingWidth / max(thisIterationTotalFlexH, 1);
                  for (final RenderBox child in [
                    ...flexibleHChildrenRequiringLayout,
                  ]) {
                    final RowToColumnRenderParentData childParentData =
                        child.parentData as RowToColumnRenderParentData;
                    final double maxWidthThisChild =
                        widthPerFlex * childParentData.flexH;
                    child.layout(
                      BoxConstraints(
                        minWidth: childParentData.fitH == FlexFit.loose
                            ? 0
                            : maxWidthThisChild,
                        maxWidth: maxWidthThisChild,
                        minHeight: rowChildMinHeight,
                        maxHeight: constraints.maxHeight,
                      ),
                      parentUsesSize: true,
                    );
                    if (childParentData.fitH == FlexFit.loose &&
                        child.size.width < maxWidthThisChild) {
                      flexibleHChildrenRequiringLayout.remove(child);
                      takenWidth += child.size.width;
                      rowLargestChildHeight = max(
                        rowLargestChildHeight,
                        child.size.height,
                      );
                    } else {
                      nextIterationTotalFlexH += childParentData.flexH;
                    }
                  }
                }
                for (final RenderBox child
                    in flexibleHChildrenRequiringLayout) {
                  takenWidth += child.size.width;
                  rowLargestChildHeight = max(
                    rowLargestChildHeight,
                    child.size.height,
                  );
                }
              } else {
                if (kDebugMode) {
                  print(
                    '$keyText: there are no loose children, only expanded, so the looping algorithm is not necessary',
                  );
                }
                final double remainingWidth = max(
                  0,
                  constraints.maxWidth - takenWidth,
                );
                final double widthPerFlex = remainingWidth / max(totalFlexH, 1);
                for (final RenderBox child in expandedHChildren) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double widthThisChild =
                      widthPerFlex * childParentData.flexH;
                  child.layout(
                    BoxConstraints(
                      minWidth: 0,
                      maxWidth: widthThisChild,
                      minHeight: rowChildMinHeight,
                      maxHeight: constraints.maxHeight,
                    ),
                    parentUsesSize: true,
                  );
                  takenWidth += child.size.height;
                  rowLargestChildHeight = max(
                    rowLargestChildHeight,
                    child.size.height,
                  );
                }
              }
            } else {
              if (kDebugMode) {
                print(
                  '$keyText: after laying out rigid children, there is no space left for flexible children.  They will now be laid out with 0 width.',
                );
              }
              for (final RenderBox child in flexibleHChildren()) {
                child.layout(
                  BoxConstraints(
                    minWidth: 0,
                    maxWidth: 0,
                    minHeight: rowChildMinHeight,
                    maxHeight: constraints.maxHeight,
                  ),
                  parentUsesSize: true,
                );
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
            }
            if (kDebugMode) {
              print(
                '$keyText: finished laying out flexible children.  Now takenWidth: $takenWidth',
              );
            }
          } else {
            if (kDebugMode) {
              print(
                '$keyText: flexibleHChildren IS EMPTY.  Since rigid and minMax children were already laid out and get to have their entire width, no more layouts required.',
              );
            }
          }

          size = constraints.constrainDimensions(
            renderObjectWidth,
            rowLargestChildHeight,
          );
          if (kDebugMode) {
            print('$keyText: size: $size');
          }
        }
      } else {
        // Since there is NOT enough room for ALL the minmax children to get
        // their requested widths, they will each get the same amount or their
        // own requesated amount, whichever is smaller.  This RenderObject will
        // take the entire contraints.maxWidth, which means that MainAxisSize
        // has become irrelevant.  I do still need to layout the flex children,
        // if they exist, but give them 0 width.  Their height could still
        // impact the other children's location and if
        // CrossAxisAlignment.stretch, size.

        if (kDebugMode) {
          print(
            '$keyText: there is NOT enough width for the minMaxChildren to get their full widths.  They will split up the available width, but flexible children will get 0 width.  This also means that effectiveRowMainAxisAlignment becomes start no matter what',
          );
        }

        effectiveRowMainAxisAlignment = MainAxisAlignment.start;
        renderObjectWidth = constraints.maxWidth;
        takenWidth =
            (rigidHChildren.map((e) => e.size.width)).sum +
            rowSpacing * (qtyAllChildren - 1);

        final List<MinMaxChildTableRow> listMinMaxChildTableRow =
            minMaxHChildren.createCalculationTableRows(
              constraints,
              rowChildMinHeight,
            );

        // Using map objects set up above, determine current scenario using
        // maxWidth.  This step actually decides what width each minMaxChild
        //will get, but it doesn't lay it out.
        final List<MinMaxChildTableRowWithFinalWidth>
        listMinMaxChildTableRowWithFinalWidth = listMinMaxChildTableRow
            .allocateWidth(constraints.maxWidth - takenWidth);

        // Given current scenario, layout minMaxChildren such that those below
        // the threshold get their full requested width and those above it
        // equally split what remains
        for (final MinMaxChildTableRowWithFinalWidth childWithStuff
            in listMinMaxChildTableRowWithFinalWidth) {
          final RenderBox child = childWithStuff.minMaxChildTableRow.child;
          if (childWithStuff.maxedOut) {
            child.layout(
              BoxConstraints(
                minWidth: childWithStuff.finalWidth,
                maxWidth: childWithStuff.finalWidth,
                minHeight: rowChildMinHeight,
                maxHeight: constraints.maxHeight,
              ),
              parentUsesSize: true,
            );
            takenWidth += child.size.width;
            rowLargestChildHeight = max(
              rowLargestChildHeight,
              child.size.height,
            );
          } else {
            // No need to layout since child already was laid out with its
            // intrinsic desired width
            rowLargestChildHeight = max(
              rowLargestChildHeight,
              child.size.height,
            );
            takenWidth += child.size.width;
          }
        }

        // Now lay out flexible children with zero width.
        for (final RenderBox child in flexibleHChildren()) {
          child.layout(
            BoxConstraints(
              minWidth: 0,
              maxWidth: 0,
              minHeight: rowChildMinHeight,
              maxHeight: constraints.maxHeight,
            ),
            parentUsesSize: true,
          );

          rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
        }

        if (kDebugMode) {
          print(
            '$keyText: now finished allocating widths to minMaxChildren, laying them out, and laying out any flexible children with 0 width, takenWidth should be the same as renderObjectWidth and constraints.maxWidth, takenWidth: $takenWidth, renderObjectWidth: $renderObjectWidth, constraints.maxWidth: ${constraints.maxWidth}',
          );
        }

        size = constraints.constrainDimensions(
          renderObjectWidth,
          rowLargestChildHeight,
        );
      }

      /// Now that all children have a set size (particularly width), proceed by
      /// setting offsets. If takenWidth greater than or equal to
      /// constraints.maxWidth, there is no extra space to allocate to children,
      /// and the code for any RowMainAxisAlignment would yield the same,
      /// correct results.  For simplicity, we force it to use
      /// MainAxisAlignment.start

      if (takenWidth >= renderObjectWidth || expandedHChildren.isNotEmpty) {
        effectiveRowMainAxisAlignment = MainAxisAlignment.start;
      }

      if (kDebugMode) {
        print(
          'about to start setting offsets.  rowMainAxisAlignment: $rowMainAxisAlignment, effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
        );
      }

      double runningDx = 0;
      switch (effectiveRowMainAxisAlignment) {
        case MainAxisAlignment.start:
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print('just set child offset.dx: ${childParentData.offset.dx}');
            }
            runningDx += child.size.width + rowSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.end:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = lastChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            runningDx += child.size.width;
            childParentData.offset = Offset(
              renderObjectWidth - runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print('just set child offset.dx: ${childParentData.offset.dx}');
            }
            runningDx += rowSpacing;
            child = childParentData.previousSibling;
          }
          break;
        case MainAxisAlignment.center:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          runningDx = (renderObjectWidth - takenWidth) / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print(
                'just set child offset.dx: ${childParentData.offset.dx}, and size: ${child.size}',
              );
            }
            runningDx += child.size.width + rowSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceBetween:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren - 1);
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print('just set child offset.dx: ${childParentData.offset.dx}');
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceAround:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren);
          runningDx += nominalSpaceAllocation / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print('just set child offset.dx: ${childParentData.offset.dx}');
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceEvenly:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (kDebugMode) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren + 1);
          runningDx += nominalSpaceAllocation;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (kDebugMode) {
              print('just set child offset.dx: ${childParentData.offset.dx}');
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
      }
      if (kDebugMode) {
        print(
          '$keyText: just finished setting offsets, and now finished performLayout, as a row',
        );
      }
    } else {
      /// layout as column

      if (kDebugMode) {
        print('$keyText: beginning to layout as a column');
      }

      MainAxisSize effectiveColumnMainAxisSize = columnMainAxisSize;

      RenderBox? child = firstChild;
      int totalFlexV = 0;

      // Lists to keep track of who is who
      List<RenderBox> rigidVChildren = [];
      List<RenderBox> looseVChildren = [];
      List<RenderBox> expandedVChildren = [];
      List<RenderBox> flexibleVChildren() => [
        ...looseVChildren,
        ...expandedVChildren,
      ];

      // IT SEEMS LIKE, ONCE WE MOVE TO COLUMN, MINMAXHCHILDREN ARE TREATED
      // IDENTICALLY TO EXPANDED OR LOOSE CHILDREN.  SOMETHING FEELS WEIRD ABOUT
      // THAT.

      if (kDebugMode) {
        print('$keyText: the first step is to categorize children');
      }

      // Group children by whether flexible
      while (child != null) {
        final RowToColumnRenderParentData childParentData =
            child.parentData as RowToColumnRenderParentData;

        if (childParentData.fitV == FlexFit.loose &&
            childParentData.flexV > 0) {
          // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
          looseVChildren.add(child);
          totalFlexV += childParentData.flexV;
        } else if (childParentData.fitV == FlexFit.tight &&
            childParentData.flexV > 0) {
          // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
          looseVChildren.add(child);
          totalFlexV += childParentData.flexV;
        } else {
          // This child is rigid. It is safe to use unbounded constraints.
          rigidVChildren.add(child);
        }
        child = childParentData.nextSibling;
      }

      if (kDebugMode) {
        print('$keyText: next, look for throw conditions');
      }

      /// Now that we know it will be a column, check for column-specific throw
      /// conditions
      if (expandedVChildren.isNotEmpty) {
        if (constraints.maxHeight.isInfinite) {
          throw 'RowToColumnRenderObject is trying to be a column but was given inifinite height also given at least one flexible child';
        } else {
          effectiveColumnMainAxisSize = MainAxisSize.max;
        }
      } else if (constraints.maxHeight.isInfinite) {
        effectiveColumnMainAxisSize = MainAxisSize.min;
      }
      if (columnCrossAxisAlignment == CrossAxisAlignment.stretch &&
          constraints.maxWidth.isInfinite) {
        throw 'RowToColumnRenderOject is trying to lay out as column but given infinite maxHeight and rowCrossAxisAlingment of stretch and is trying to lay out as a row.  This is not possible.';
      }

      if (kDebugMode) {
        print(
          '$keyText: next, define calcX and columnChildMinWidth based on columnCrossAxisAlignment',
        );
      }

      double Function(double width, double columnLargestChildWidth) calcX;
      final double columnChildMinWidth;

      switch (columnCrossAxisAlignment) {
        case CrossAxisAlignment.start:
          calcX = (double width, double columnLargestChildWidth) => 0;
          columnChildMinWidth = 0;
          break;
        case CrossAxisAlignment.stretch:
          calcX = (double width, double columnLargestChildWidth) => 0;
          columnChildMinWidth = constraints.maxWidth;
          break;
        case CrossAxisAlignment.end:
          calcX = (double width, double columnLargestChildWidth) =>
              columnLargestChildWidth - width;
          columnChildMinWidth = 0;
          break;
        case CrossAxisAlignment.center:
        case CrossAxisAlignment.baseline:
          columnChildMinWidth = 0;
          calcX = (double width, double columnLargestChildWidth) =>
              (columnLargestChildWidth - width) / 2;
          break;
      }

      if (kDebugMode) {
        print(
          '$keyText: now that all the column set up is done, start by laying out the rigid children since this will be the same regardless of MainAxisSize',
        );
      }

      double columnHeightRequiredByRigidChildren = 0;
      double takenHeight = 0;
      double columnLargestChildWidth = 0;
      final double renderObjectHeight;
      MainAxisAlignment effectiveColumnMainAxisAlignment =
          columnMainAxisAlignment;

      /// In column mode, there is no such thing an minMaxChildren. That means
      /// that we can follow the typical Row/Column 2 pass system where there
      /// second pass is actually an algorithm.
      for (final RenderBox child in rigidVChildren) {
        child.layout(
          BoxConstraints(
            minWidth: columnChildMinWidth,
            maxWidth: constraints.maxWidth,
            minHeight: 0,
            maxHeight: double.infinity,
          ),
          parentUsesSize: true,
        );
        columnHeightRequiredByRigidChildren += child.size.height;
        columnLargestChildWidth = max(
          columnLargestChildWidth,
          child.size.width,
        );
      }
      columnHeightRequiredByRigidChildren +=
          columnSpacing * (qtyAllChildren - 1);

      if (effectiveColumnMainAxisSize == MainAxisSize.min) {
        if (kDebugMode) {
          print(
            '$keyText: effectiveColumnMainAxisSize is min, which means there are not any Expanded children.',
          );
        }

        effectiveColumnMainAxisAlignment = MainAxisAlignment
            .start; // Since MainAxisSize.min, MainAxisAlignemnt becomes moot.

        takenHeight = columnHeightRequiredByRigidChildren;
        if (looseVChildren.isNotEmpty) {
          if (kDebugMode) {
            print(
              '$keyText: looseVChildren is NOT empty, so they will now be laid out',
            );
          }

          if (takenHeight < constraints.maxHeight) {
            if (kDebugMode) {
              print(
                '$keyText: after laying our rigid children, and given MainAxisSize.min, there is remaining height allocatable to loose children',
              );
            }
            List<RenderBox> flexibleVChildrenRequiringLayout =
                flexibleVChildren();
            int nextIterationTotalFlexV = totalFlexV;
            int thisIterationTotalFlexV = 0;

            /// During this loop, thisIterationTotalFlexV tracks the sum of flex
            /// values for children that have not yet hit a maximum in previous
            /// iterations.  nextIterationTotalFlexV keeps a running tally of
            /// children who, after this iteration still have not hit their max.
            /// These values will be different at the end of an iteration if and
            /// only if at least one child hits its maximum.  If that doesn't
            /// happen during an iteration, you can stop looping because nothing
            /// will change any more.
            while (flexibleVChildrenRequiringLayout.isNotEmpty &&
                thisIterationTotalFlexV != nextIterationTotalFlexV) {
              thisIterationTotalFlexV = nextIterationTotalFlexV;
              nextIterationTotalFlexV = 0;
              double remainingHeight = max(
                0,
                constraints.maxHeight - takenHeight,
              );
              double heightPerFlex =
                  remainingHeight / max(thisIterationTotalFlexV, 1);
              for (final RenderBox child in [
                ...flexibleVChildrenRequiringLayout,
              ]) {
                final RowToColumnRenderParentData childParentData =
                    child.parentData as RowToColumnRenderParentData;
                final double maxHeightThisChild =
                    heightPerFlex * childParentData.flexV;
                child.layout(
                  BoxConstraints(
                    minWidth: columnChildMinWidth,
                    maxWidth: constraints.maxWidth,
                    minHeight: 0,
                    maxHeight: maxHeightThisChild,
                  ),
                  parentUsesSize: true,
                );
                if (child.size.height < maxHeightThisChild) {
                  flexibleVChildrenRequiringLayout.remove(child);
                  takenHeight += child.size.height;
                  columnLargestChildWidth = max(
                    columnLargestChildWidth,
                    child.size.width,
                  );
                } else {
                  nextIterationTotalFlexV += childParentData.flexV;
                }
              }
            }
            for (final RenderBox child in flexibleVChildrenRequiringLayout) {
              takenHeight += child.size.height;
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
            if (kDebugMode) {
              print(
                '$keyText: finished laying our flexible loose children.  now, takenHeight: $takenHeight',
              );
            }
          } else {
            if (kDebugMode) {
              print(
                '$keyText: after laying our rigid children, there is no space left for flexible loose children.  They will now be laid out with 0 height.',
              );
            }
            for (final RenderBox child in looseVChildren) {
              child.layout(
                BoxConstraints(
                  minWidth: columnChildMinWidth,
                  maxWidth: constraints.maxWidth,
                  minHeight: 0,
                  maxHeight: 0,
                ),
                parentUsesSize: true,
              );
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
          }
        } else {
          if (kDebugMode) {
            print(
              '$keyText: looseVChildren is empty.  rigid children have already been laid out.',
            );
          }
        }

        if (kDebugMode) {
          print(
            '$keyText: takenHeight: $takenHeight, columnLargestChildWidth: $columnLargestChildWidth',
          );
        }

        renderObjectHeight = takenHeight;

        size = constraints.constrainDimensions(
          columnLargestChildWidth,
          renderObjectHeight,
        );

        if (kDebugMode) {
          print('$keyText: size: $size');
        }
      } else {
        if (kDebugMode) {
          print(
            '$keyText: effectiveColumnMainAxisSize is max, which means that maxHeight is finite.  Also, there may be expanded children.',
          );
        }

        renderObjectHeight = constraints.maxHeight;
        takenHeight = columnHeightRequiredByRigidChildren;
        if (kDebugMode) {
          print(
            '$keyText: before checking for flexible children, takenHeight: $takenHeight and renderObjectHeight/constraints.maxHeight: $renderObjectHeight',
          );
        }
        if (flexibleVChildren().isNotEmpty) {
          if (kDebugMode) {
            print(
              '$keyText: flexibleVChildren is NOT empty.  Since rigid children were already laid out, we will now just lay out the flexible children with the algorithm',
            );
          }

          if (takenHeight < constraints.maxHeight) {
            if (kDebugMode) {
              print(
                '$keyText: after laying out rigid children, and given MainAxisSize.max, there is remaining height allocatable to flexbile children',
              );
            }
            if (looseVChildren.isNotEmpty) {
              if (kDebugMode) {
                print(
                  '$keyText: there are more than zero loose children, so the full looping algorithm must be used',
                );
              }
              List<RenderBox> flexibleVChildrenRequiringLayout =
                  flexibleVChildren();
              int nextIterationTotalFlexV = totalFlexV;
              int thisIterationTotalFlexV = 0;

              /// During this loop, thisIterationTotalFlexV tracks the sum of
              /// flex values for children that have not yet hit a maximum in
              /// previous iterations.  nextIterationTotalFlexV keeps a running
              /// tally of children who, after this iteration still have not hit
              /// their max.  These values will be different at the end of an
              /// iteration if and only if at least one child hits its maximum.
              /// If that doesn't happen during an iteration, you can stop
              /// looping because nothing will change any more.
              while (flexibleVChildrenRequiringLayout.isNotEmpty &&
                  thisIterationTotalFlexV != nextIterationTotalFlexV) {
                thisIterationTotalFlexV = nextIterationTotalFlexV;
                nextIterationTotalFlexV = 0;
                double remainingHeight = max(
                  0,
                  constraints.maxHeight - takenHeight,
                );
                double heightPerFlex =
                    remainingHeight / max(thisIterationTotalFlexV, 1);
                for (final RenderBox child in [
                  ...flexibleVChildrenRequiringLayout,
                ]) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double maxHeightThisChild =
                      heightPerFlex * childParentData.flexV;
                  child.layout(
                    BoxConstraints(
                      minWidth: columnChildMinWidth,
                      maxWidth: constraints.maxWidth,
                      minHeight: 0,
                      maxHeight: maxHeightThisChild,
                    ),
                    parentUsesSize: true,
                  );
                  if (child.size.height < maxHeightThisChild) {
                    flexibleVChildrenRequiringLayout.remove(child);
                    takenHeight += child.size.height;
                    columnLargestChildWidth = max(
                      columnLargestChildWidth,
                      child.size.width,
                    );
                  } else {
                    nextIterationTotalFlexV += childParentData.flexV;
                  }
                }
              }
              for (final RenderBox child in flexibleVChildrenRequiringLayout) {
                takenHeight += child.size.height;
                columnLargestChildWidth = max(
                  columnLargestChildWidth,
                  child.size.width,
                );
              }
            } else {
              if (kDebugMode) {
                print(
                  '$keyText: there are no loose children, only expanded, so the looping algorithm is not necessary',
                );
              }
              final double remainingHeight = max(
                0,
                constraints.maxHeight - takenHeight,
              );
              final double heightPerFlex = remainingHeight / max(1, totalFlexV);
              for (final RenderBox child in expandedVChildren) {
                final RowToColumnRenderParentData childParentData =
                    child.parentData as RowToColumnRenderParentData;
                final double heightThisChild =
                    heightPerFlex * childParentData.flexV;
                child.layout(
                  BoxConstraints(
                    minWidth: columnChildMinWidth,
                    maxWidth: constraints.maxWidth,
                    minHeight: 0,
                    maxHeight: heightThisChild,
                  ),
                  parentUsesSize: true,
                );
                takenHeight += child.size.height;
                columnLargestChildWidth = max(
                  columnLargestChildWidth,
                  child.size.width,
                );
              }
            }
          } else {
            if (kDebugMode) {
              print(
                '$keyText: after laying out rigid children, there is no space left for flexible children.  They will now be laid out with 0 height.',
              );
            }
            for (final RenderBox child in flexibleVChildren()) {
              child.layout(
                BoxConstraints(
                  minWidth: columnChildMinWidth,
                  maxWidth: constraints.maxWidth,
                  minHeight: 0,
                  maxHeight: 0,
                ),
                parentUsesSize: true,
              );
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
          }
          if (kDebugMode) {
            print(
              '$keyText: finished laying out flexible children.  now, takenHeight: $takenHeight',
            );
          }
        } else {
          if (kDebugMode) {
            print(
              '$keyText: flexibleVChildren IS EMPTY.  Since rigid children were already laid out, no more layouts required.',
            );
          }
        }

        size = constraints.constrainDimensions(
          columnLargestChildWidth,
          renderObjectHeight,
        );
        if (kDebugMode) {
          print('$keyText: size: $size');
        }
      }

      /// Now that all children have a set size (particularly height), proceed
      /// by setting offsets. If takenHeight is greater than or equal to
      /// constraints.maxHeight, there is no extra space to allocate to
      /// children, and the code for any RowMainAxisAlignment would yield the
      /// same, correct results.  For simplicity, we force it to use
      /// MainAxisAlignment.start

      if (takenHeight >= renderObjectHeight || expandedVChildren.isNotEmpty) {
        effectiveColumnMainAxisAlignment = MainAxisAlignment.start;
      }

      if (kDebugMode) {
        print(
          'about to start setting offsets.  columnMainAxisAlignment: $columnMainAxisAlignment, effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
        );
      }

      double runningDy = 0;

      switch (effectiveColumnMainAxisAlignment) {
        case MainAxisAlignment.start:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy += child.size.height + columnSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.end:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = lastChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            runningDy += child.size.height;
            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              renderObjectHeight - runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy += columnSpacing;
            child = childParentData.previousSibling;
          }
          break;
        case MainAxisAlignment.center:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          runningDy = (renderObjectHeight - takenHeight) / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy += child.size.height + columnSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceBetween:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren - 1);
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceAround:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren);
          runningDy += nominalSpaceAllocation / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceEvenly:
          if (kDebugMode) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren + 1);
          runningDy += nominalSpaceAllocation;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (kDebugMode) {
              print('just set child offset.dy: ${childParentData.offset.dy}');
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
      }
      if (kDebugMode) {
        print(
          '$keyText: just finished setting offsets, and now finished performLayout, as a column',
        );
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      EnumProperty<MainAxisAlignment>(
        'rowMainAxisAlignment',
        rowMainAxisAlignment,
      ),
    );
  }
}

class MinMaxChildTableRow {
  const MinMaxChildTableRow({
    required this.child,
    required this.maxDesiredWidth,
    required this.qtyAtOrBigger,
    required this.sumOfSmallerMaxes,
  });

  /// The actual renderbox that this row applies to
  final RenderBox child;

  /// This MinMaxChild's maximum desired width.  The final list is sorted on
  /// this, ascending
  final double maxDesiredWidth;

  /// The number of MinMaxChildren with this same maxWidth or bigger
  final int qtyAtOrBigger;

  /// The total width that would be used if this row's maxWidth was the biggest
  /// width allowed
  // final double qtyAtOrBiggerTimesThisMax;
  double get qtyAtOrBiggerTimesThisMax => qtyAtOrBigger * maxDesiredWidth;

  /// Sum of the maxWidths below this one.  In other words, the width used by
  /// all smaller children than this, if they are all maxed out.
  final double sumOfSmallerMaxes;

  /// Sum of the smaller actual maxWidths and all children at or bigger using
  /// this row's maxWidth
  double get runningTotalWidthsUsed =>
      sumOfSmallerMaxes + qtyAtOrBiggerTimesThisMax;

  @override
  String toString() =>
      'MinMaxChildTableRow: maxWidth: $maxDesiredWidth, qtyAtOrBigger: $qtyAtOrBigger, qtyAtOrBiggerTimesThisMax: $qtyAtOrBiggerTimesThisMax, sumOfSmallerMaxes: $sumOfSmallerMaxes, child: ${child.toStringSunStrength()},';
}

extension ListMinMaxChildTableRow on List<RenderBox> {
  List<MinMaxChildTableRow> createCalculationTableRows(
    BoxConstraints constraints,
    double rowChildMinHeight,
  ) {
    final List<RenderBox> sortedList = sorted(
      (a, b) => (a.size.width).compareTo(b.size.width),
    );
    double previousSumOfMaxes = 0;
    final List<MinMaxChildTableRow> output = sortedList.mapIndexed((
      index,
      child,
    ) {
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      child.layout(
        BoxConstraints(
          minWidth: childParentData.rowColumnCutoffWidth,
          maxWidth: childParentData.maxWidthRow,
          minHeight: rowChildMinHeight,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      final double maxDesiredWidth = child.size.width;
      final MinMaxChildTableRow output = MinMaxChildTableRow(
        child: child,
        maxDesiredWidth: maxDesiredWidth,
        qtyAtOrBigger: sortedList.length - index,
        sumOfSmallerMaxes: previousSumOfMaxes,
      );
      previousSumOfMaxes += output.maxDesiredWidth;
      return output;
    }).toList();
    return output;
  }
}

class MinMaxChildTableRowWithFinalWidth {
  const MinMaxChildTableRowWithFinalWidth({
    required this.minMaxChildTableRow,
    required this.finalWidth,
  });

  final MinMaxChildTableRow minMaxChildTableRow;

  /// The width allocated to this child
  final double finalWidth;

  /// If true, this child will get as much of the remaining space as it can and
  /// will still not reach its own max
  bool get maxedOut => finalWidth <= minMaxChildTableRow.maxDesiredWidth;

  @override
  String toString() =>
      'finalWidth: $finalWidth, maxedOut: $maxedOut: minMaxChildTableRow: $minMaxChildTableRow';
}

extension SizingCalculations on List<MinMaxChildTableRow> {
  List<MinMaxChildTableRowWithFinalWidth> allocateWidth(double maxWidth) {
    final int firstIndexOverAllowedSize = indexWhere(
      (element) => element.runningTotalWidthsUsed > maxWidth,
    );
    if (firstIndexOverAllowedSize > -1) {
      final double unallocatedWidth =
          maxWidth - elementAt(firstIndexOverAllowedSize).sumOfSmallerMaxes;
      final int qtyChildrenSplittingUnallocatedWidth =
          length - firstIndexOverAllowedSize;
      final double widthPerRemainingChildren =
          unallocatedWidth / qtyChildrenSplittingUnallocatedWidth;
      final List<MinMaxChildTableRowWithFinalWidth> output = mapIndexed(
        (index, e) => index < firstIndexOverAllowedSize
            ? MinMaxChildTableRowWithFinalWidth(
                minMaxChildTableRow: e,
                finalWidth: e.maxDesiredWidth,
              )
            : MinMaxChildTableRowWithFinalWidth(
                minMaxChildTableRow: e,
                finalWidth: widthPerRemainingChildren,
              ),
      ).toList();
      return output;
    } else {
      // they all get their maxWidth
      final List<MinMaxChildTableRowWithFinalWidth> output = map(
        (e) => MinMaxChildTableRowWithFinalWidth(
          minMaxChildTableRow: e,
          finalWidth: e.maxDesiredWidth,
        ),
      ).toList();
      return output;
    }
  }
}

extension RenderBoxToString on RenderBox {
  String toStringSunStrength() =>
      'RenderBox: runtimeType: $runtimeType, constraints: $constraints, attached: $attached, Parent data dirty/null: ${parentData == null}';
}

class CelestialAngles {
  const CelestialAngles({required this.elevation, required this.azimuth});

  final double elevation;
  final double azimuth;

  @override
  bool operator ==(Object other) {
    if (other is CelestialAngles) {
      return other.elevation == elevation && other.azimuth == azimuth;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(elevation, azimuth);

  @override
  String toString() {
    return 'AngleMap(alpha: $elevation, theta: $azimuth)';
  }
}

// At the top of this page is this line: import
// 'package:vector_math/vector_math_64.dart' hide Colors;

extension Vector2ToOffset on Vector2 {
  Offset get toOffset => Offset(x, y);
}

extension Vector3ToOffset on Vector3 {
  Offset get toOffset => Offset(x, y);
}

extension Vector4ToColor on Vector4 {
  Color get toColor =>
      Color.fromARGB(w.toInt(), x.toInt(), y.toInt(), z.toInt());
}

typedef SolarPathHourlyData = ({
  tz.TZDateTime tzDateTime,
  Offset centerPoint,
  Offset normalVHat,
});

enum AzChartSize { small, medium, large }

class AzChartSizeNotifier extends ValueNotifier<AzChartSize> {
  AzChartSizeNotifier(super.value);
}

typedef AzChartSizeComplete = ({double width, AzChartSize azChartSize});

extension ColorManipulations on Color {
  /// Method that generates a new color based on this one except with its
  /// saturation reduced by [amount]%.  If the original color only has 50%, if
  /// deafults are used, it will then have 25%.
  Color desaturated([double amount = 0.5]) {
    final HSLColor hsl = HSLColor.fromColor(this);
    // Clamp ensures saturation stays within the valid 0.0 to 1.0 range
    final HSLColor desaturated = hsl.withSaturation(
      (hsl.saturation * (1 - (amount.clamp(0.0, 1.0)))),
    );
    return desaturated.toColor();
  }

  Color darkened([double amount = 0.5]) {
    final HSLColor hsl = HSLColor.fromColor(this);
    // Clamp ensures saturation stays within the valid 0.0 to 1.0 range
    final HSLColor darkened = hsl.withLightness(
      (hsl.lightness * (1 - (amount.clamp(0.0, 1.0)))),
    );
    return darkened.toColor();
  }
}

class GreatCircleXFormedData {
  const GreatCircleXFormedData({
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

extension PathDrawingSugar on Canvas {
  void drawPathFromRecord(SolarPathAndPaint input) {
    drawPath(input.path, input.paint);
  }
}

extension type const SolarXFormedPosAndData._(
  ({Offset screenPos, OrbSolValues data}) _value,
) {
  const SolarXFormedPosAndData({
    required Offset screenPos,
    required OrbSolValues data,
  }) : _value = (screenPos: screenPos, data: data);

  Offset get screenPos => _value.screenPos;
  OrbSolValues get data => _value.data;
}

extension type const SolarPathAndPaint._(({Path path, Paint paint}) _value) {
  const SolarPathAndPaint({required Path path, required Paint paint})
    : _value = (path: path, paint: paint);

  Path get path => _value.path;
  Paint get paint => _value.paint;
}

class MouseFollowingTooltipDelegate extends SingleChildLayoutDelegate {
  final Offset hoverBoxPosition;
  static const Offset toolTipFormattingOffset = Offset(0, 40);

  MouseFollowingTooltipDelegate({required this.hoverBoxPosition});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    // Converts tight constraints (forced size) into loose constraints (0 to max
    // size), allowing the tooltip Container to shrink to exactly the size of
    // its text.
    return constraints.loosen();
  }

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

    toolTipFormattingOffset.dy;
    // Clamp to the bottom edge
    if (y + childSize.height > size.height) {
      y = hoverBoxPosition.dy - toolTipFormattingOffset.dy - childSize.height;
    }

    print('inside getPositionForChild, x: $x, y: $y');

    print(
      'inside getPositionForChild, size.width: ${size.width}, size.height: ${size.height}',
    );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(MouseFollowingTooltipDelegate oldDelegate) {
    // Only recalculate layout if the mouse has actually moved
    return oldDelegate.hoverBoxPosition != hoverBoxPosition;
  }
}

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
