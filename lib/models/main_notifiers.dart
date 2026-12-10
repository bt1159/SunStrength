import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart' as tzmap;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sun_strength_app/models/helpers.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'helpers.dart' as h show kDebugMode;

/// {@template ChartSettingsNot}
/// A [ValueNotifier] that holds the [ChartSettings] object, which contains the
/// the settings specific to the chart/visualization currently being displayed.
/// {@endtemplate}
///
/// Reference from [ChartSettings]:
/// {@macro ChartSettings}
class ChartSettingsNot extends ValueNotifier<ChartSettings?> {
  /// {@macro ChartSettingsNot}
  ///
  /// See also [ChartSettings].
  ///
  /// {@macro ChartSettings}
  ChartSettingsNot() : super(null) {
    print(
      'running CurrentChartSettingsNotifier constructor, with value?.location.name: ${value?.location.name}, value?.year: ${value?.year}, value?.timeZone.name: ${value?.timeZone.name}',
    );
  }

  /// [bool] that records whether the user's default settings have been loaded
  /// yet.  Once they are defaults are loaded the first time, this is set to
  /// true.  From that point on, any changes to the defaults that trigger
  /// [updateWithInitialSaved] are ignored.
  bool savedChartSettingsLoaded = false;

  /// Method that pulls the [tz.Location], which is essentially the encoded
  /// timezone, from any coordinates.  Note, since [NamedLatLng] implements
  /// [LatLng], an input of either type can be used here.
  static tz.Location getTZFromLatLng(LatLng latLng) {
    tz.initializeTimeZones();
    tz.Location output;

    final String timeZoneName = tzmap.latLngToTimezoneString(
      latLng.latitude,
      latLng.longitude,
    );
    try {
      output = tz.getLocation(timeZoneName);
      print(
        'inside CurrentChartSettingsNotifier.getTZFromLocation, lat and lon have yielded a valid tz, output.name: ${output.name}',
      );
    } catch (error) {
      if (h.kDebugMode) {
        print(error);
      }
      output = tz.getLocation("America/New_York");
    }
    return output;
  }

  /// Method that updates the current chart settings when the saved settings are
  /// first loaded.  Any time that the saved settings are updated after the
  /// initial load gets ignored by this method.
  /// 
  /// Since location is the most critical part of the chart settings,
  /// [ChartSettings] cannot be created with a null value, and unlike
  /// [ChartSettings.year], no default can be used if a user doesn't select one.
  /// That means that, if the saved settings are loaded and there is no
  /// location, no other logic is checked and [value] is set to null.
  ///
  /// Note: If the location or year from the initial saved defaults load are
  /// different from the values that have already been saved here (somehow very
  /// early in this app session), the current values here are overwritten.  To
  /// be clear, though, the app was designed such that the chart should not
  /// actually be displayed at all until these initial defaults have been
  /// loaded.
  ///
  /// WHAT DOES THIS MEAN?
  /// The chart route, however, will have the ability to quickly
  /// toggle these back.
  void updateWithInitialSaved({NamedLatLng? newLocation, int? newYear}) {
    if (savedChartSettingsLoaded) return;
    if (newLocation == null) {
      value = null;
    } else {
      final newTZ = getTZFromLatLng(newLocation);
      newYear ??= tz.TZDateTime.now(tz.UTC).year;
      final newValue = ChartSettings(
        location: newLocation,
        year: newYear,
        timeZone: newTZ,
      );
      value = newValue;
    }
    savedChartSettingsLoaded = true;
    if (h.kDebugMode) {
      print(
        'CurrentChartSettingsNotifier just updated from savedChartSettings',
      );
    }
  }

  /// Primary method used to update the chart's values through a single app
  /// session.  In general, the user does something to indicate that they want
  /// to change the display (e.g., click a button), that widget calls this
  /// function, this function updates [value] accordingly, which triggers
  /// [notifyListeners].  That, in turn, triggers the app elsewhere to re-run
  /// the calculations and update the chart/displays.
  void updateCurrentChartSettings({
    NamedLatLng? newLocation,
    int? newYear,
    tz.Location? newTimeZone,
  }) {
    if (newLocation == null && newYear == null && newTimeZone == null) {
      // If all inputs are null, do nothing.  This should not actually happen.
      return;
    } else if (newLocation == value?.location &&
        newYear == value?.year &&
        newTimeZone == value?.timeZone) {
      // This is the escape meaning that no change is actually needed
      return;
    } else {
      if (newLocation != null) {
        newTimeZone ??= getTZFromLatLng(newLocation);
      } else {
        newTimeZone ??= value?.timeZone;
      }

      newLocation ??= value?.location;
      newYear ??= value?.year ?? tz.TZDateTime.now(tz.UTC).year;

      final ChartSettings newSettings = ChartSettings(
        location: newLocation!,
        year: newYear,
        timeZone: newTimeZone!,
      );
      value = newSettings;

      print(
        'CurrentChartSettingsNotifier just updated via updateCurrentChartSettings',
      );
    }
  }
}

/// {@template SavedSettingsNot}
/// A [ValueNotifier] that holds the [AppSettings] object, which contains the
/// user's defaults for how the app should operate.
///
/// This object handles the reading and writing of these defaults to
/// wherever they are stored between app sessions.  That means that
/// [SavedAppSettingsNot] must be loaded as soon as the app is loaded, so that
/// it can tell the app what to use for the user's saved settings.  From that
/// point on, any change to the user's saved defaults are sent to this object,
/// which then updates the saved user settings for future sessions.
///
/// Note on [_isInitialized]:
/// Since the process of reading saved settings is asynchronous, this object is
/// initialized with [value] of null.  In its constructor code, it calls the
/// async function that loads those saved settings, overwrites [value] with
/// them, and then calls [notifyListeners].  Critically, when it has loaded the
/// saved settings and overwrites [value] the first time, it updates
/// [_isInitialized] to true (it had been set to false when this object was
/// first initialized).  [_isInitialized] can therefore be used as a tag to tell
/// whether this object has established contact with the saved settings yet.
/// From that point on, its [value] can be trusted.
///
/// Note on updates and [notifyListeners]:
/// [SavedAppSettingsNot] will call its [notifyListeners] any time the user's
/// default settings are changed as well as when they are loaded the first time.
/// Each widget consuming it must therefore decide when exactly this should
/// trigger a rebuild.
/// * Example 1: The user's [AppSettings.defaultLocation] is usually updated
/// after the user has already changed the current location.  That means that
/// updating the [AppSettings.defaultLocation] should NOT trigger the chart
/// widgets to rebuild.
/// * Example 2: When the user changes the toggle between displaying times in 24
/// hour vs. AM/PM format, it simultaneously changes [AppSettings.twelveHour]
/// here AND the current widget settings.  Depending on how the widget is setup,
/// this may be time when this update should trigger a rebuild.
/// {@endtemplate}
class SavedAppSettingsNot extends ValueNotifier<AppSettings?> {
  /// {@macro SavedSettingsNot}
  /// Initializes with null, meaning "we don't know the state yet", but then
  /// calls [_loadSettingsFromStorage], which will load the settings, overwrite
  /// [value] and then call [notifyListeners].
  SavedAppSettingsNot() : super(null) {
    if (h.kDebugMode) {
      print('Starting SavedSettingsNotifier constructor');
    }
    _loadSettingsFromStorage();
    if (h.kDebugMode) {
      print('finished SavedSettingsNotifier constructor');
    }
  }

  bool _isInitialized = false;

  /// Tracks whether [SharedPreferences] has finished loading and then been
  /// saved as [value].  When [isInitialized] is false, it means that this
  /// [SavedAppSettingsNot] has been fully instantiated as an object, and so
  /// therefore [value] can be referenced without throwing, but [value] does not
  /// yet actually reflect the user's saved settings since [SharedPreferences]
  /// has not yet finished loading.
  bool get isInitialized => _isInitialized;

  /// Load from localStorage on boot
  // CALLS NOTIFYLISTENERS
  Future<void> _loadSettingsFromStorage() async {
    if (h.kDebugMode) {
      print('Starting SavedSettingsNotifier._loadSettingsFromStorage');
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      value = AppSettings.fromSaved(prefs);
      _isInitialized = true;
      print(
        'In SavedSettingsNotifier._loadSettingsFromStorage, just set value to new value, value: $value',
      );
    } catch (e) {
      debugPrint("Error reading storage: $e");
      _isInitialized = true;
    }

    if (h.kDebugMode) {
      print('Finished SavedSettingsNotifier._loadSettingsFromStorage');
    }
  }

  /// Update location and/or timezone from the selection screen.
  /// NOTE: a null passed for either input will NOT set the setting to null.
  /// Instead, it will skip that setting.  In order to update one of the
  /// settings' values to null, use the appropriate clearXYZ() methods below.
  Future<void> updateSettings(
    NamedLatLng? newDefaultLocation,
    bool? newTwelveHour,
    int? newDefaultYear,
    NamedColorMap? newColorScheme,
  ) async {
    if (newDefaultLocation == null &&
        newTwelveHour == null &&
        newDefaultYear == null &&
        newColorScheme == null) {
      return;
    }
    final AppSettings settings = AppSettings(
      defaultLocation: newDefaultLocation ?? value?.defaultLocation,
      defaultYear: newDefaultYear ?? value?.defaultYear,
      twelveHour: newTwelveHour ?? value?.twelveHour,
      colorScheme: newColorScheme ?? value?.colorScheme,
    );
    if (value == settings) return;
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (newDefaultLocation != null) {
      await prefs.setString(
        'default_solar_location',
        newDefaultLocation.toJSONString,
      );
    }
    if (newDefaultYear != null) {
      await prefs.setString('default_solar_year', newDefaultYear.toString());
    }
    if (newTwelveHour != null) {
      await prefs.setString('twelveHour', newTwelveHour.toString());
    }
    if (newColorScheme != null) {
      await prefs.setString('colorScheme', newColorScheme.$1);
    }
    if (h.kDebugMode) {
      print('just finished saving new settings: value: $value');
    }
  }

  /// Clear all settings from memory
  Future<void> clearSettings() async {
    final AppSettings settings = AppSettings(defaultLocation: null);
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('default_solar_location');
    await prefs.remove('default_solar_timezone');
    await prefs.remove('twelveHour');
    await prefs.remove('default_solar_year');
    await prefs.remove('colorScheme');
    if (h.kDebugMode) {
      print('just finished clearing saved settings, value: $value');
    }
  }

  /// Update location from the selection screen
  Future<void> updateLocation(NamedLatLng newLocation) async {
    print(
      'triggered updateLocation, newLocation: $newLocation, value?.defaultLocation: ${value?.defaultLocation}',
    );
    if (value?.defaultLocation == newLocation) {
      if (h.kDebugMode) {
        print('decided newLocation matches old location');
      }
      return;
    }
    if (h.kDebugMode) {
      print('decided newLocation does not match old location');
    }
    final AppSettings settings = AppSettings(
      defaultLocation: newLocation,
      defaultYear: value?.defaultYear,
      twelveHour: value?.twelveHour,
      colorScheme: value?.colorScheme,
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_solar_location', newLocation.toJSONString);
  }

  /// Clear location
  Future<void> clearLocation() async {
    final AppSettings settings = AppSettings(
      defaultLocation: null,
      defaultYear: value?.defaultYear,
      twelveHour: value?.twelveHour,
      colorScheme: value?.colorScheme,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('default_solar_location');
  }

  /// Update twelveHour from the selection screen
  Future<void> updateTwelveHour(bool twelveHour) async {
    if (h.kDebugMode) {
      print('running updateTwelveHour with twelveHour: $twelveHour');
    }
    if (value?.twelveHour == twelveHour) {
      print(
        'inside updateTwelveHour, about to return because new value matches previous value',
      );
      return;
    }
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: twelveHour,
      defaultYear: value?.defaultYear,
      colorScheme: value?.colorScheme,
    );
    print(
      'inside updateTwelveHour, previous value?.twelveHour: ${value?.twelveHour}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('twelveHour', twelveHour.toString());
  }

  /// Clear twelveHour
  Future<void> clearTwelveHour() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      defaultYear: value?.defaultYear,
      colorScheme: value?.colorScheme,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('twelveHour');
  }

  /// Update year from the selection screen
  Future<void> updateYear(int newYear) async {
    if (h.kDebugMode) {
      print('running updateYear with newYear: $newYear');
    }
    if (value?.defaultYear == newYear) {
      print(
        'inside updateYear, about to escape because new value matches previous value',
      );
      return;
    }
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      defaultYear: newYear,
      colorScheme: value?.colorScheme,
    );
    print(
      'inside updateTwelveHour, previous value?.twelveHour: ${value?.twelveHour}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_solar_year', newYear.toString());
  }

  /// Clear year
  Future<void> clearYear() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      colorScheme: value?.colorScheme,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('default_solar_year');
  }

  /// Update colorScheme
  Future<void> updateColorScheme(NamedColorMap newColorScheme) async {
    if (h.kDebugMode) {
      print('running updateColorScheme with newYear: $newColorScheme');
    }
    if (value?.colorScheme == newColorScheme) {
      print(
        'inside updateColorScheme, about to return because new value matches previous value',
      );
      return;
    }
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      defaultYear: value?.defaultYear,
      colorScheme: newColorScheme,
    );
    print(
      'inside updateColorScheme, previous value?.colorScheme.\$1: ${value?.colorScheme.$1}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('colorScheme', newColorScheme.$1);
  }

  /// Clear colorScheme
  Future<void> clearColorScheme() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      defaultYear: value?.defaultYear,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('colorScheme');
  }

  /// The only reason for this override is the print() tracking to know when
  /// [notifyListeners] has fired.  This is for debugging.  When there is no
  /// more need for this, remove this override.
  @override
  notifyListeners() {
    if (h.kDebugMode) {
      print('running SavedSettingsNotifier.notifyListeners()');
    }
    super.notifyListeners();
  }
}

class AzChartSizeNotifier extends ValueNotifier<AzChartSize> {
  AzChartSizeNotifier(super.value);
}

/// Simple enum that encodes the size of the azimuth chart.
enum AzChartSize { small, medium, large }
