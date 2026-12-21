import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'models/helpers.dart';
import 'models/main_notifiers.dart';
import 'screens/chart_route.dart';
import 'screens/location_selection_route.dart';

late final AppSettingsNot savedSettings;

void printIfkDebugModeSet() =>
    kDebugMode ? print('Just set kDebugMode to true') : null;

void main() {
  printIfkDebugModeSet();
  if (kDebugMode) {
    print('running main()');
  }

  // I don't remember the details, but this has to happen before initializing
  // SavedAppSettingsNot(), and this  is, however, the earliest possible time to
  // initialize SavedAppSettingsNot().
  WidgetsFlutterBinding.ensureInitialized();
  savedSettings = AppSettingsNot();
  LayoutFrameTracker.ensureInstalled();
  runApp(const MyApp());
}

/// {@template MyApp}
///
/// Foundational (and first) [Widget] of the entire app that instatiates and
/// exposes [AppSettingsNot] and [ChartSettingsNot] and creates the
/// [MaterialApp]
///
/// {@endtemplate}
class MyApp extends StatelessWidget {
  /// {@macro MyApp}
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    if (kDebugMode) {
      print('Started build method for MyApp');
    }
    return MultiProvider(
      providers: [
        CNP<AppSettingsNot>.value(value: savedSettings),
        CNPP<AppSettingsNot, ChartSettingsNot>(
          create: (_) => ChartSettingsNot(),
          update: (_, savedLocationNotifier, previous) {
            if (kDebugMode) {
              print('Starting CNPP ChartSettings update');
            }
            if (previous == null) {
              throw 'previous CurrentChartSettingsNotifier is null';
            }

            // If the saved settings were not loaded last time this was updated
            // AND now they have been, then update the chart settings' location
            // and year with the saved defaults and set savedChartSettingsLoaded
            // to true.
            if (!previous.savedChartSettingsLoaded &&
                savedLocationNotifier.isInitialized) {
              if (kDebugMode) {
                print(
                  'In CNPP ChartSettings update, previous '
                  'savedChartSettingsLoaded is false and newly updated '
                  'savedLocationNotifier.isInitialized is true.  This function '
                  'will now proceed to call updateWithInitialSaved',
                );
              }
              return previous..updateWithInitialSaved(
                newLocation: savedLocationNotifier.value?.defaultLocation,
                newYear: savedLocationNotifier.value?.defaultYear,
              );
            }
            // We are now handling updates from AppSettingsNot that are due to
            // the user making changes during this session.  We therefore pass
            // the entire AppSettings object to ChartSettingsNot and let it
            // handle what to update, if anything.
            else if (savedLocationNotifier.isInitialized) {
              if (kDebugMode) {
                print(
                  'In CNPP ChartSettings update, it is NOT updating for '
                  'initial load of saved settings.  Instead, since newly '
                  'updated savedLocationNotifier.isInitialized is true, '
                  'passing the entire AppSettings to '
                  'ChartSettings.updateFromAppSettings',
                );
              }
              return previous..updateFromAppSettings(
                appSettings: savedLocationNotifier.value!,
              );
            } else {
              if (kDebugMode) {
                print(
                  'Since newly updated savedLocationNotifier.isInitialized is '
                  'false, no update will occur from here',
                );
              }
              return previous;
            }
          },
        ),
      ],
      child: MaterialApp(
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
        home: const InitScreen(),
      ),
    );
  }
}

/// {@template InitScreen}
///
/// The app's [MaterialApp.body] app that chooses what to serve as the top-most
/// app according to the following:
/// * If either of the two settings notifiers has not yet finished loading the
///   user's saved settings, it returns a progress indicator.
/// * If the settings are loaded but no default location was saved, it returns
///   the [LocationSelectionRoute].
/// * If the settings are loaded and a default location was saved, it returns
///   the [ChartPageRoute].
///
/// Once the settings are loaded and a decision is made about whether there is a
/// saved location, that logic will never be checked again.  This is enforced
/// because the [Selector2]  shouldRebuild function will only evalute to true if
/// allSettingsAreReady was false last time (meaning the settings were not yet
/// loaded) and allSettingsAreReady is true this time.  That way, if this widget
/// is rebuilt some time later in the current app session, since the settings
/// were already ready the previous build, the shouldRebuild will evalute to
/// false no further action will be taken.
///
/// {@endtemplate}
class InitScreen extends StatelessWidget {
  /// {@macro InitScreen}
  const InitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector2<AppSettingsNot, ChartSettingsNot, SettingsStateRecord>(
      selector: (_, savedSettingsNotifier, chartSettingsNot) => (
        allSettingsAreReady:
            savedSettingsNotifier.isInitialized &&
            chartSettingsNot.savedChartSettingsLoaded,
        hasLocation: chartSettingsNot.value != null,
      ),
      shouldRebuild: (prevSettingsStateRecord, nextSettingsStateRecord) =>
          !prevSettingsStateRecord.allSettingsAreReady &&
          nextSettingsStateRecord.allSettingsAreReady,
      builder: (context, settingStateRecord, child) {
        if (!settingStateRecord.allSettingsAreReady) {
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        } else {
          if (settingStateRecord.hasLocation) {
            return const ChartPageRoute();
          } else {
            return const LocationSelectionRoute(isInitialLoad: true);
          }
        }
      },
    );
  }
}

/// Simple typedef to make the [Selector2] in [InitScreen] easier to read.
typedef SettingsStateRecord = ({bool allSettingsAreReady, bool hasLocation});
