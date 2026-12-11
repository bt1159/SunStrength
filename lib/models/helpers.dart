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
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:color_map/color_map.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../main.dart';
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

// @JS('Object') extension type JSObjectClass._(JSObject _) implements JSObject
// { external static JSArray<JSString> keys(JSObject object); }

// List<String> inspectObject(JSObject someJsObject) { // Get the keys as a
//   JavaScript Array of JS Strings final JSArray<JSString> jsKeys =
//   JSObjectClass.keys(someJsObject);

//   // Convert it cleanly to a standard Dart List<String> to view or loop over
//   final List<String> dartKeys = jsKeys.toDart .map((jsStr) => jsStr.toDart)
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

/// {@template _SectionHeading}
/// 
/// Simple widget that wraps a [Text] that is formatted as a heading for the
/// informational pop up.
/// 
/// {@endtemplate}
class SectionHeading extends StatelessWidget {
  /// {@macro _SectionHeading}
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

/// {@template _BodyParagraph}
/// 
/// Simple widget that wraps a [Text] that is formatted as body text for the
/// informational pop up.
/// 
/// {@endtemplate}
class BodyParagraph extends StatelessWidget {
  
  /// {@macro _BodyParagraph}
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
