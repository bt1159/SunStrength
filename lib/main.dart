import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vector_math/vector_math_64.dart' as v;

import 'models/helpers.dart';
import 'models/main_notifiers.dart';
import 'screens/chart_route.dart';
import 'screens/location_selection_route.dart';
import 'models/orbit_calcs.dart';

late final SavedAppSettingsNot savedSettings;

void main() {
  print('running main()');

  // I don't remember the details, but this has to happen before initializing
  // SavedAppSettingsNot(), and this  is, however, the earliest possible time to
  // initialize SavedAppSettingsNot().
  WidgetsFlutterBinding.ensureInitialized();
  savedSettings = SavedAppSettingsNot();
  runApp(const MyApp());
}

/// Fundamental widget of the entire app.  It serves two basic, related
/// functions:
/// 1) provide SavedAppSettingsNot and ChartSettingsNot
/// 2) build the correct MaterialApp based on
/// savedSettingsNotifier.isInitialized.  False: MaterialApp with circular
/// progress indicator.  True: MaterialApp with [InitScreen].  This then remains
/// the active widget tree for the remainder of this session.
class MyApp extends StatelessWidget {
  Widget materialAppBuilder(Widget? home) => MaterialApp(
    title: 'TrueUV',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
    ),
    darkTheme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.deepPurple,
        brightness: Brightness.dark,
      ),
    ),
    themeMode: ThemeMode.dark,
    home: home,
  );

  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // return materialAppBuilder(Scaffold(body: const CalcTester()));
    if (kDebugMode) {
      print('Started build method for MyApp');
    }
    return MultiProvider(
      providers: [
        CNP<SavedAppSettingsNot>.value(value: savedSettings),
        CNPP<SavedAppSettingsNot, ChartSettingsNot>(
          create: (_) => ChartSettingsNot(),
          update: (_, savedLocationNotifier, previous) {
            if (previous == null) {
              throw 'previous CurrentChartSettingsNotifier is null';
            }

            // If the saved settings were not loaded last time this was updated
            // and now they are initialized and now it is not null, then make
            // the current chart location & year match the defaults
            if (!previous.savedChartSettingsLoaded &&
                savedLocationNotifier.isInitialized &&
                savedLocationNotifier.value != null) {
              return previous..updateWithInitialSaved(
                newLocation: savedLocationNotifier.value?.defaultLocation,
                newYear: savedLocationNotifier.value?.defaultYear,
              );
            }
            // The only time these two could be different is if it was already
            // loaded previously and matched and then the user changed the year.
            // The point to this is that the only time a user changes the
            // default location other than the default's initial load should NOT
            // result in a change to the current map location.
            else if (savedLocationNotifier.value?.defaultYear !=
                previous.value?.year) {
              return previous..updateCurrentChartSettings(
                newYear: savedLocationNotifier.value?.defaultYear,
              );
            } else {
              return previous;
            }
          },
        ),
      ],
      child: Selector<SavedAppSettingsNot, bool>(
        selector: (_, savedSettingsNotifier) =>
            savedSettingsNotifier.isInitialized,
        // Only rebuild if it was not initialized last time but this time it is
        shouldRebuild: (previousIsInitialized, nextIsInitialized) =>
            !previousIsInitialized && nextIsInitialized,
        builder: (context, isInitialized, child) {
          if (!isInitialized) {
            return materialAppBuilder(
              const Scaffold(body: Center(child: CircularProgressIndicator())),
            );
          } else {
            return materialAppBuilder(const InitScreen());
          }
        },
      ),
    );
  }
}

class CalcTester extends StatefulWidget {
  const CalcTester({super.key});

  @override
  State<CalcTester> createState() => _CalcTesterState();
}

class _CalcTesterState extends State<CalcTester> {
  List<dynamic> inputList = [];
  List<OrbSolValues> outputList = [];

  void reRunCalc() {
    final tz.Location tzLocation = ChartSettingsNot.getTZFromLatLng(
      LatLng(40, -70),
    );
    final List<OrbSolValues> fullList = calculateOrbSolValuesIter(
      k: 2.0,
      h: 0,
      lat: 40,
      lon: -40,
      timeZone: tzLocation,
      year: 2026,
    ).toList();

    // final List<OrbSolValues> filteredList = fullList
    //     .where(
    //       (element) =>
    //           element.tzDateTime.day == 1 ||
    //           (element.tzDateTime.month == 6 && element.tzDateTime.day == 21),
    //     )
    //     .toList();
    setState(() {
      outputList = fullList;
    });
  }

  @override
  void initState() {
    super.initState();
    reRunCalc();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: outputList.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ElevatedButton(
            onPressed: reRunCalc,
            child: Text('Re-run calcs'),
          );
        } else if (index == 1) {
          return Row(
            children: [
              SizedBox(width: 400, child: SelectableText('DateTime')),
              SizedBox(width: 200, child: SelectableText('Azimuth')),
              SizedBox(width: 200, child: SelectableText('Elevation')),
            ],
          );
        } else {
          final OrbSolValues values = outputList[index - 2];
          return Row(
            children: [
              SizedBox(
                width: 400,
                child: SelectableText(values.tzDateTime.toString()),
              ),
              SizedBox(
                width: 200,
                child: SelectableText(
                  v.degrees(values.solarAzimuthAngle).toString(),
                ),
              ),
              SizedBox(
                width: 200,
                child: SelectableText(
                  v.degrees(values.solarElevationAngle).toString(),
                ),
              ),
            ],
          );
        }
      },
    );
  }
}

/// {@template InitScreen} Once [SavedAppSettingsNot.isInitialized], the
/// progress indicator disappears and this widget is built to serve the rest of
/// the app.
///
/// This widget's primary function is to decide whether to start the user at
/// [LocationSelectionRoute] or [ChartPageRoute] based on whether there is a
/// saved default location in this user's saved settings.
///
/// {@endtemplate}
class InitScreen extends StatefulWidget {
  /// {@macro InitScreen}
  const InitScreen({super.key});

  @override
  State<InitScreen> createState() => _InitScreenState();
}

class _InitScreenState extends State<InitScreen> {
  @override
  void initState() {
    super.initState();

    // Wait for the first frame to finish before navigating
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentSettingsNotNull =
          context.read<ChartSettingsNot>().value != null;

      if (currentSettingsNotNull) {
        // Replaces InitScreen with ChartPageRoute as the base route
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ChartPageRoute()),
        );
      } else {
        // Replaces InitScreen with LocationSelectionRoute as the base route
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const LocationSelectionRoute(isInitialLoad: true),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
