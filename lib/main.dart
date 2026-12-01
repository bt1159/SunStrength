import 'package:material_ui/material_ui.dart';
import 'package:sun_strength_app/models/helpers.dart';
import 'package:sun_strength_app/screens/location_selection_route.dart';

import 'screens/chart_route.dart';

import 'package:provider/provider.dart';
import 'package:sun_strength_app/models/main_notifiers.dart';

late final SavedAppSettingsNot savedSettings;

void main() {
  print('running main()');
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
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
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

            // If the saved settings were not loaded last time this was updated and now they are initialized and now it is not null, then make the current chart location & year match the defaults
            if (!previous.savedChartSettingsLoaded &&
                savedLocationNotifier.isInitialized &&
                savedLocationNotifier.value != null) {
              return previous..updateWithInitialSaved(
                newLocation: savedLocationNotifier.value?.defaultLocation,
                newYear: savedLocationNotifier.value?.defaultYear,
              );
            }
            // The only time these two could be different is if it was already loaded previously and matched and then the user changed the year.  The point to this is that the only time a user changes the default location other than the default's initial load should NOT result in a change to the current map location.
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
        shouldRebuild: (previousIsInitialized, nextIsInitialized) =>
            !previousIsInitialized && nextIsInitialized,
        builder: (context, isInitialized, child) {
          if (!isInitialized) {
            return MaterialApp(
              title: 'TrueUV',
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                colorScheme: .fromSeed(seedColor: Colors.deepPurple),
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.deepPurple,
                  brightness: Brightness.dark,
                ),
              ),
              themeMode: ThemeMode.dark,
              home: const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
            );
          } else {
            return MaterialApp(
              title: 'TrueUV',
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                colorScheme: .fromSeed(seedColor: Colors.deepPurple),
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.deepPurple,
                  brightness: Brightness.dark,
                ),
              ),
              themeMode: ThemeMode.dark,
              home: const InitScreen(),
            );
          }
        },
      ),
    );
  }
}

class InitScreen extends StatefulWidget {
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
