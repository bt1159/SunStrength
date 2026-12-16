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
    if (h.kDebugMode) {
      print('In ChartSettingsNot, beginning updateWithInitialSaved');
    }
    if (savedChartSettingsLoaded) return;
    if (h.kDebugMode) {
      print(
        'In ChartSettingsNot.updateWithInitialSaved, savedChartSettingsLoaded '
        'is false, so proceeding with update',
      );
    }
    if (newLocation == null) {
      value = null;
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateWithInitialSaved, newLocation passed to '
          'this function is null.  Value for ChartSettingsNot has therefore '
          'been set to null.  This method will now update '
          'savedChartSettingsLoaded to true and return.  Note, newYear was '
          '$newYear.  If that was not null, it will be ignored since '
          'newLocation was null',
        );
      }
    } else {
      final newTZ = getTZFromLatLng(newLocation);
      newYear ??= tz.TZDateTime.now(tz.UTC).year;
      final newValue = ChartSettings(
        location: newLocation,
        year: newYear,
        timeZone: newTZ,
      );
      value = newValue;
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateWithInitialSaved, newLocation passed '
          'to this function is NOT null.  ChartSettingsNot.value has been '
          'updated to: $value and savedChartSettingsLoaded will be updated to '
          'true',
        );
      }
    }
    savedChartSettingsLoaded = true;
    if (h.kDebugMode) {
      print(
        'CurrentChartSettingsNotifier just updated from savedChartSettings',
      );
    }
  }

  /// Primary method used to update the chart's settings during a single app
  /// session.  In general, the user does something to indicate that they want
  /// to change the display (e.g., click a button), that widget calls this
  /// function, this function updates [value] accordingly, which triggers
  /// [notifyListeners].  That, in turn, triggers the app elsewhere to re-run
  /// the calculations and/or update the chart/displays.
  ///
  /// This notifier stores all settings that the charts and visuals need.  Some
  /// of these settings can have temporary, session-specific values that are
  /// different from the saved, default values.  defaultLocation, for instance,
  /// is saved in [AppSettingsNot] so that, when the user opens the app, it
  /// loads the data for that location.  The user can then change the location
  /// they are viewing at that moment without changing the saved default
  /// setting.  That means that the value in [ChartSettingsNot] for location can
  /// be different than the location in [AppSettingsNot], by design.  Other
  /// settings, however, are always be kept in-sync.
  ///
  /// This logic is handled inside the [CNPP] for [ChartSettingsNot].
  /// Speficially, it is handled in the [CNPP.update] function.
  /// Some settings have temporary values stored here that are session-specific
  /// and default values saved in [AppSettingsNot] by design.  For some of them,
  /// they can have different values, such as temporarily viewing the data for a
  /// location that is NOT your default location.  For others, they should never
  /// be different, such as your 12-hour/24-hour clock display preference.  That
  /// logic is maintained whenever that setting is changed. In other words, in
  /// the button that changes the 12-hour/24-hour preference, it updates that
  /// setting here as well as in SavedAppSettings.
  void updateCurrentChartSettings({
    NamedLatLng? newLocation,
    int? newYear,
    tz.Location? newTimeZone,
  }) {
    if (h.kDebugMode) {
      print('In ChartSettingsNot, beginning updateCurrentChartSettings()');
    }
    if (newLocation == null && newYear == null && newTimeZone == null) {
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateCurrentChartSettings, about to return '
          'without doing anything because all passes values are null.',
        );
      }
      // If all inputs are null, do nothing.  This should not actually happen
      // because this method should only get called where there is actually an
      // update to make.
      return;
    } else if (newLocation == value?.location &&
        newYear == value?.year &&
        newTimeZone == value?.timeZone) {
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateCurrentChartSettings, about to return '
          'without doing anything since the passed values all match the '
          'current values',
        );
      }
      // This is the escape meaning that no change is actually needed
      return;
    } else {
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateCurrentChartSettings, an update is needed '
          'since at least one of the passed values is NOT null and IS '
          'DIFFERENT from the previous values',
        );
      }

      newTimeZone ??= newLocation != null
          ? getTZFromLatLng(newLocation)
          : value?.timeZone;

      newLocation ??= value?.location;
      if (newLocation == null) {
        if (h.kDebugMode) {
          print(
            'In ChartSettingsNot.updateCurrentChartSettings, newLocation AND '
            'value are both null.  This function will now return becuase a '
            'ChartSettings object requires a non-null location.  If the user '
            'is only updating default year and/or timezone, this function can '
            'use the existing location, but since ChartSettingsNot.value is '
            'also null, that is not possible.',
          );
        }
        return;
      }
      if (h.kDebugMode) {
        print(
          'In ChartSettingsNot.updateCurrentChartSettings, can now confirm '
          'that either newLocation is not null or ChartSettingsNot.value is '
          'not null (the latter means that value.location is also not null).  '
          'This all means that this method will now proceed with actually '
          'updating value.',
        );
      }
      newYear ??= value?.year ?? tz.TZDateTime.now(tz.UTC).year;

      final ChartSettings newSettings = ChartSettings(
        location: newLocation,
        year: newYear,
        timeZone: newTimeZone!,
      );
      value = newSettings;

      if (h.kDebugMode) {
        print(
          'CurrentChartSettingsNotifier just updated via '
          'updateCurrentChartSettings, new value: $value',
        );
      }
    }
  }

  /// Update [value.timeZone]
  void updateCurrentTimeZome({required tz.Location newTimeZone}) {
    if (value == null || newTimeZone == value?.timeZone) return;
    final ChartSettings newSettings = ChartSettings(
      location: value!.location,
      year: value!.year,
      timeZone: newTimeZone,
    );
    value = newSettings;
  }

  /// Update [value.newYear]
  void updateCurrentYear({required int newYear}) {
    if (value == null || newYear == value?.year) return;
    final ChartSettings newSettings = ChartSettings(
      location: value!.location,
      year: newYear,
      timeZone: value!.timeZone,
    );
    value = newSettings;
  }

  /// Update from [SyncedSettings]
  void updateFromSyncedSettings({required SyncedSettings settingsToSync}) {
    if (value == null) return;
    if (!value!.syncRequired(settingsToSync: settingsToSync)) return;
    value = ChartSettings.updateWithSyncedSettings(
      original: value!,
      settingsToSync: settingsToSync,
    );
  }

  /// Update from [AppSettings]
  void updateFromAppSettings({required AppSettings appSettings}) {
    if (h.kDebugMode) {
      print('Starting ChartSettingsNot.updateFromAppSettings');
    }
    if (value == null) return;
    if (h.kDebugMode) {
      print(
        'In ChartSettingsNot.updateFromAppSettings, found that value is not '
        'null',
      );
    }
    final SyncedSettings? settingsToSync = appSettings.settingsToSync();
    if (settingsToSync == null) return;
    if (h.kDebugMode) {
      print(
        'In ChartSettingsNot.updateFromAppSettings, found that settingsToSync '
        'is not null.  About to overwrite value with new ChartSettings made '
        'from SyncedSettings',
      );
    }
    value = ChartSettings.updateWithSyncedSettings(
      original: value!,
      settingsToSync: settingsToSync,
    );
  }

  /// Consider new [PlaceType] filter and whether a new location is required
  Future<void> considerNewPlaceTypeFilter(PlaceType newPlaceType) async {
    if (value == null) return;
    if (value!.location.placeType.accepts(newPlaceType)) return;
    final NamedLatLng newLocation =
        await GoogleMapsPageHelpers.getNamedLatLngFromLatLng(
          value!.location.latLng,
          newPlaceType,
        );
    updateCurrentChartSettings(newLocation: newLocation);
  }
}

/// {@template SavedSettingsNot}
/// A [ValueNotifier] that holds the [AppSettings] object, which contains the
/// user's defaults for how the app should operate.
///
/// This object handles the reading and writing of these defaults to
/// wherever they are stored between app sessions.  That means that
/// [AppSettingsNot] must be loaded as soon as the app is loaded, so that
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
/// [AppSettingsNot] will call its [notifyListeners] any time the user's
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
class AppSettingsNot extends ValueNotifier<AppSettings?> {
  /// {@macro SavedSettingsNot}
  /// Initializes with null, meaning "we don't know the state yet", but then
  /// calls [_loadSettingsFromStorage], which will load the settings, overwrite
  /// [value] and then call [notifyListeners].
  AppSettingsNot() : super(null) {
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
  /// [AppSettingsNot] has been fully instantiated as an object, and so
  /// therefore [value] can be referenced without throwing, but [value] does not
  /// yet actually reflect the user's saved settings since [SharedPreferences]
  /// has not yet finished loading.
  bool get isInitialized => _isInitialized;

  /// Load from localStorage on boot.
  ///
  /// This will always result is making [value] not null even if there are no
  /// settings actually saved or an error while loading them.  To see which
  /// fields within [value] can be null vs. having a default value, see
  /// [AppSettings]
  Future<void> _loadSettingsFromStorage() async {
    if (h.kDebugMode) {
      print('Starting SavedSettingsNotifier._loadSettingsFromStorage');
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      value = AppSettings.fromSaved(prefs);
      _isInitialized = true;
      if (h.kDebugMode) {
        print(
          'In SavedSettingsNotifier._loadSettingsFromStorage, just set value to new value, value: $value',
        );
      }
    } catch (e) {
      if (h.kDebugMode) {
        print("Error reading storage: $e");
      }
      value = AppSettings();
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
    PlaceType? newPlaceType,
  ) async {
    print('starting AppSettingsNot.updateSettings');
    if (newDefaultLocation == null &&
        newTwelveHour == null &&
        newDefaultYear == null &&
        newColorScheme == null &&
        newPlaceType == null) {
      return;
    }
    final AppSettings settings = AppSettings(
      defaultLocation: newDefaultLocation ?? value?.defaultLocation,
      defaultYear: newDefaultYear ?? value?.defaultYear,
      twelveHour: newTwelveHour ?? value?.twelveHour,
      colorScheme: newColorScheme ?? value?.colorScheme,
      placeType: newPlaceType ?? value?.placeType,
    );
    if (value == settings) return;
    if (h.kDebugMode) {
      print(
        'In AppSettingsNot.updateSettings, new value is not equal to previous value, so proceeding with value change.',
      );
    }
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
    if (newPlaceType != null) {
      await prefs.setString('placeType', newPlaceType.name);
    }
    if (newTwelveHour != null) {
      await prefs.setString('twelveHour', newTwelveHour.toString());
    }
    if (newColorScheme != null) {
      await prefs.setString('colorScheme', newColorScheme.$1);
    }
    if (h.kDebugMode) {
      print(
        'In AppSettings.updateSettings, just finished saving new settings: value: $value',
      );
    }
  }

  /// Clear all settings from memory
  Future<void> clearSettings() async {
    final AppSettings settings = AppSettings(defaultLocation: null);
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (h.kDebugMode) {
      print('just finished clearing saved settings, value: $value');
    }
  }

  /// Update [location] from the selection screen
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
      placeType: value?.placeType,
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_solar_location', newLocation.toJSONString);
  }

  /// Clear [location]
  Future<void> clearLocation() async {
    final AppSettings settings = AppSettings(
      defaultLocation: null,
      defaultYear: value?.defaultYear,
      twelveHour: value?.twelveHour,
      colorScheme: value?.colorScheme,
      placeType: value?.placeType,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('default_solar_location');
  }

  /// Update [twelveHour] from the selection screen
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
      placeType: value?.placeType,
    );
    print(
      'inside updateTwelveHour, previous value?.twelveHour: ${value?.twelveHour}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('twelveHour', twelveHour.toString());
  }

  /// Clear [twelveHour]
  Future<void> clearTwelveHour() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      defaultYear: value?.defaultYear,
      colorScheme: value?.colorScheme,
      placeType: value?.placeType,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('twelveHour');
  }

  /// Update [placeType] from the selection screen
  Future<void> updatePlaceType(PlaceType newPlaceType) async {
    if (h.kDebugMode) {
      print(
        'starting AppSettings.updatePlaceType with newPlaceType: '
        '$newPlaceType and value?.placeType: ${value?.placeType}',
      );
    }
    if (value?.placeType == newPlaceType) {
      return;
    }
    if (h.kDebugMode) {
      print(
        'Inside AppSettings.updatePlaceType, newPlaceType is different from '
        'previous, so proceeding with value update',
      );
    }
    final AppSettings settings;
    final NamedLatLng? defaultLoc = value?.defaultLocation;
    if (defaultLoc == null || defaultLoc.placeType.accepts(newPlaceType)) {
      settings = AppSettings(
        defaultLocation: value?.defaultLocation,
        twelveHour: value?.twelveHour,
        defaultYear: value?.defaultYear,
        colorScheme: value?.colorScheme,
        placeType: newPlaceType,
      );
      if (h.kDebugMode) {
        print(
          'In AppSettings.updatePlaceType, previous devault location is still '
          'acceptable, so only going to update placeType.  new settings that '
          'will be used for update: $settings',
        );
      }
    } else {
      final NamedLatLng newLocation =
          await GoogleMapsPageHelpers.getNamedLatLngFromLatLng(
            value!.defaultLocation!.latLng,
            newPlaceType,
          );
      settings = AppSettings(
        defaultLocation: newLocation,
        twelveHour: value?.twelveHour,
        defaultYear: value?.defaultYear,
        colorScheme: value?.colorScheme,
        placeType: newPlaceType,
      );
      if (h.kDebugMode) {
        print(
          'In AppSettings.updatePlaceType, previous devault location is no '
          'longer acceptable, so both placeType and defaultLocation will be '
          'updated.  new settings that will be used for update: $settings',
        );
      }
    }
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('placeType', newPlaceType.name);

    if (h.kDebugMode) {
      print(
        'In AppSettings.updatePlaceType, value has been updated and method is '
        'about to finish',
      );
    }
  }

  /// Clear [placeType]
  Future<void> clearPlaceType() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      defaultYear: value?.defaultYear,
      colorScheme: value?.colorScheme,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('placeType');
  }

  /// Update [year] from the selection screen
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
      placeType: value?.placeType,
    );
    print(
      'inside updateYear, previous value?.defaultYear: ${value?.defaultYear}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_solar_year', newYear.toString());
  }

  /// Clear [year]
  Future<void> clearYear() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      colorScheme: value?.colorScheme,
      placeType: value?.placeType,
    );
    value = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('default_solar_year');
  }

  /// Update [colorScheme]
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
      placeType: value?.placeType,
    );
    print(
      'inside updateColorScheme, previous value?.colorScheme.\$1: ${value?.colorScheme.$1}, new settings: $settings',
    );
    value = settings;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('colorScheme', newColorScheme.$1);
  }

  /// Clear [colorScheme]
  Future<void> clearColorScheme() async {
    final AppSettings settings = AppSettings(
      defaultLocation: value?.defaultLocation,
      twelveHour: value?.twelveHour,
      defaultYear: value?.defaultYear,
      placeType: value?.placeType,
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
