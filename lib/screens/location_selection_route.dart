import 'dart:async';

import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../models/helpers.dart';
import '../models/main_notifiers.dart';
import 'chart_route.dart';

/// {@template LocationSelectionRoute}
///
/// Route that contains the full location selection route/page.
///
/// Because it has to pass [inInitialLoad] on to [LocationSelectionBody], in
/// order to do so using const as much as possible, the code makes it look like
/// this app is choosing between two different types of widget trees to return.
///
/// {@endtemplate}
class LocationSelectionRoute extends StatefulWidget {
  /// {@macro LocationSelectionRoute}
  const LocationSelectionRoute({super.key, this.isInitialLoad = false});

  /// {@template isInitialized}
  ///
  /// Encodes whether this route is being loaded as the user's first screen or
  /// not.  This will get used by [LocationSelectionBody] to determine whether
  /// to pop and replace or push [ChartPageRoute] when the user has selected a
  /// location.
  ///
  /// {@endtemplate}
  final bool isInitialLoad;

  @override
  State<LocationSelectionRoute> createState() => _LocationSelectionRouteState();
}

class _LocationSelectionRouteState extends State<LocationSelectionRoute> {
  /// {@macro placeTypeExpansibleCont}
  ///
  /// The controller is actually instantiated and maintained in this state
  /// object.
  final ExpansibleController placeTypeExpansibleCont = ExpansibleController();

  @override
  void dispose() {
    placeTypeExpansibleCont.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CNP<MapInteractivityNot>(
      create: (context) => MapInteractivityNot(true),
      builder: (context, child) => widget.isInitialLoad
          ? Scaffold(
              appBar: const LocationAppBar(),
              endDrawer: PointerInterceptor(
                child: MainScaffoldDrawer(
                  placeTypeExpansibleCont: placeTypeExpansibleCont,
                ),
              ),
              onEndDrawerChanged: (bool isOpened) {
                if (isOpened) {
                  context.read<MapInteractivityNot>().value = false;
                } else {
                  Timer.run(() {
                    if (context.mounted) {
                      context.read<MapInteractivityNot>().value = true;
                    }
                  });
                }
              },
              body: LocationSelectionBody(
                isInitialLoad: true,
                placeTypeExpansibleCont: placeTypeExpansibleCont,
              ),
            )
          : Scaffold(
              appBar: const LocationAppBar(),
              endDrawer: PointerInterceptor(
                child: MainScaffoldDrawer(
                  placeTypeExpansibleCont: placeTypeExpansibleCont,
                ),
              ),
              onEndDrawerChanged: (bool isOpened) {
                if (isOpened) {
                  context.read<MapInteractivityNot>().value = false;
                } else {
                  Timer.run(() {
                    if (context.mounted) {
                      context.read<MapInteractivityNot>().value = true;
                    }
                  });
                }
              },
              body: LocationSelectionBody(
                placeTypeExpansibleCont: placeTypeExpansibleCont,
              ),
            ),
    );
  }
}

/// {@template LocationSelectionBody}
///
/// aszdf
///
/// {@endtemplate}
class LocationSelectionBody extends StatefulWidget {
  /// {@macro LocationSelectionBody}
  const LocationSelectionBody({
    super.key,
    this.isInitialLoad = false,
    required this.placeTypeExpansibleCont,
  });

  /// {@macro isInitialized}
  final bool isInitialLoad;

  /// {@macro placeTypeExpansibleCont}
  final ExpansibleController placeTypeExpansibleCont;

  @override
  State<LocationSelectionBody> createState() => _LocationSelectionBodyState();
}

class _LocationSelectionBodyState extends State<LocationSelectionBody> {
  /// [Controller] tied to the search bar at the top
  final TextEditingController _searchController = TextEditingController();

  /// A custom helper class that contains the controller for the [GoogleMap] as
  /// well as the methods associated with it.  Using this helper class makes
  /// this state object's code more readable.
  final GoogleMapsPageHelpers _googleMapsPageHelpers = GoogleMapsPageHelpers();

  /// Map center, defined with user's default on first loading but then updated
  /// as the user uses the map
  late NamedLatLng _currentPosition;

  /// The [Marker] on the google map that displays the currently selected
  /// location.
  Marker? _selectedMarker;

  /// Monotonically increasing counter used to discard stale async geocoding
  /// or place-lookup responses if a newer location selection has started.
  int _selectionRequestToken = 0;

  /// Tracks whether an autocomplete suggestion selection is currently in flight
  bool _isSelectingSuggestion = false;

  /// Trackes whether the search bar is currently in focus.
  bool _isSearchFocused = false;

  /// Local storage reference for [AppSettingsNot].  This local variable is set
  /// in [didChangeDependencies].  In that method, there is a check to make sure
  /// it is only set again after that if the instance of [AppSettingsNot]
  /// changes. This would only happen if it was first exposed with
  /// ChangeNotifierProvider.value or if this state object is moved during an
  /// app session to be below a different ChangeNotifierProvider.  At current
  /// app design, neither of those should ever happen.
  AppSettingsNot? _appSettingsNot;

  /// Record of the [PlaceType] settings in [AppSettingsNot.value] as of the
  /// most recent settings change.  When that setting changes and
  /// [_onAppSettingsChanged] is called, this field is used to compare to the
  /// new setting as one determinant for whether the current location needs to
  /// be updated.
  PlaceType? _lastPlaceType;

  /// Record of the actual coordinates last selected by the user while on this
  /// screen.  While [_currentPosition] encodes the coordinates of that actual
  /// location, for instance if the location is a city the coordinates will be
  /// the center of that city, [_lastTappedPosition] encodes that actual
  /// coordinates tapped by the user.  That way, if the user changes the
  /// [PlaceType] filter setting while on this screen, and [_currentPosition]
  /// needs to change, the code can use [_lastTappedPosition] again to find a
  /// new location that is as close as possible while also matching the new
  /// filter setting.
  LatLng? _lastTappedPosition;

  /// Wraps [_updateMarker] in a [setState] call
  void _updateMarkerAndSetState(NamedLatLng location) {
    setState(() => _updateMarker(location));
  }

  /// Updates location-tracking variable to new location and triggers an update
  /// of the map marker.  The new location will be sent to the chart settings
  /// notifier if the user clicks the button to generate solar chart.  This
  /// method does NOT, however, cause the map to pan.  That is done seperately.
  ///
  /// Note: this method does NOT call setState.  That way, it can be called from
  /// within initState when the user's default location is applied, if one
  /// exists.  When the user clicks a location on this map, this method is
  /// called from within [_updateMarkerAndSetState].
  void _updateMarker(NamedLatLng location) {
    _currentPosition = location;
    _selectedMarker = Marker(
      markerId: const MarkerId('selected_location'),
      position: location.latLng,
    );
  }

  /// Method that takes a set of coordinates and the filter setting for
  /// [PlaceType] and does two things: resolves those to the most appropriate
  /// actual location and then sets the necessary settings to reflect that
  /// location.
  ///
  /// This method is called when a user actually taps a new location on the map
  /// and when the user updates the [PlaceType] filter.  In the latter case, if
  /// the current location was set by the user tapping the map, this method is
  /// given the actual coordinates from that map tap.
  Future<void> _resolveAndSelectLocation(
    LatLng tappedPosition, [
    PlaceType placeTypeFilter = PlaceType.address,
  ]) async {
    if (_isSelectingSuggestion) {
      return;
    }
    if (kDebugMode) {
      print('Running _respondToMapTap, tappedPosition: $tappedPosition');
    }
    final int thisRequestToken = ++_selectionRequestToken;
    final NamedLatLng? namedLatLng;
    if (placeTypeFilter == PlaceType.coordinates) {
      namedLatLng = NamedLatLng.fromUnnamedLatLng(latLng: tappedPosition);
    } else {
      namedLatLng = await GoogleMapsPageHelpers.getNamedLatLngFromLatLng(
        tappedPosition,
        placeTypeFilter,
      );
    }
    if (!mounted || _selectionRequestToken != thisRequestToken) {
      return;
    }
    if (kDebugMode) {
      print('Got address after clicking the map, name: ${namedLatLng.name}');
    }

    _searchController.text = namedLatLng.name;
    _updateMarkerAndSetState(namedLatLng);

    if (kDebugMode) {
      print('Finishing GoogleMap.onTap()');
    }
  }

  /// Method called when [AppSettingsNot] notifies this state object of a change.
  /// In practice, the only change we care about is the [PlaceType] filter.  If
  /// that has changed, this method uses internal logic to decide if a new
  /// location needs to be set
  void _onAppSettingsChanged() {
    final PlaceType newPlaceType =
        _appSettingsNot?.value?.placeType ?? PlaceType.address;

    // On initial load, _lastPlaceType is null: record the baseline and exit
    // without re-resolving the initial location.
    if (_lastPlaceType == null) {
      _lastPlaceType = newPlaceType;
      return;
    }

    if (newPlaceType == _lastPlaceType) return;
    _lastPlaceType = newPlaceType;
    if (_selectedMarker == null) return;

    final bool hasDistinctRawTap =
        _lastTappedPosition != null &&
        _lastTappedPosition != _currentPosition.latLng;

    if (hasDistinctRawTap ||
        !_currentPosition.placeType.accepts(newPlaceType)) {
      _resolveAndSelectLocation(
        _lastTappedPosition ?? _currentPosition.latLng,
        newPlaceType,
      );
    }
  }

  /// Overriden for two reasons: set initial map location according to user's
  /// default location settings and, widget.isInitialLoad, show the help dialog
  /// box
  @override
  void initState() {
    super.initState();
    // Note: one-time calls to context are fine inside initState.  So,
    // context.read is ok here.  You are not supposed to subscribe from within
    // initState, so context.watch for instnace is a problem.
    final NamedLatLng? currentAppLocation = context
        .read<ChartSettingsNot>()
        .value
        ?.location;
    if (currentAppLocation != null) {
      // Does this update the search bar?  It should!
      _updateMarker(currentAppLocation);
      _lastTappedPosition = currentAppLocation.latLng;
    } else {
      _currentPosition = NamedLatLng.fromLatLng(
        latLng: LatLng(39.8283, -98.5795),
        name: 'Temp',
      );
      _lastTappedPosition = _currentPosition.latLng;
    }
    if (widget.isInitialLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        LocationAppBar.showLocationHelpDialog(context);
      });
    }
  }

  /// Overriden to store new value of [AppSettingsNot] and then subscribe to
  /// changes
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppSettingsNot settingsNot = context.read<AppSettingsNot>();
    if (_appSettingsNot != settingsNot) {
      _appSettingsNot?.removeListener(_onAppSettingsChanged);
      _appSettingsNot = settingsNot;
      _appSettingsNot!.addListener(_onAppSettingsChanged);
      _onAppSettingsChanged();
    }
  }

  /// Override to dispose of [_searchController], trigger dispose method of
  /// [_googleMapsPageHelpers], and remove the listener from
  /// [_appSettingsNot]
  ///
  /// See also:
  /// * [GoogleMapsPageHelpers.dispose]
  @override
  void dispose() {
    _searchController.dispose();
    _googleMapsPageHelpers.dispose();
    _appSettingsNot?.removeListener(_onAppSettingsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kDebugMode) {
      print('Is it the initial load? ${widget.isInitialLoad}');
    }
    return Stack(
      children: [
        // THE MAP (Fills the background)
        C<MapInteractivityNot>(
          builder: (context, mapInteractivityNot, child) {
            return AbsorbPointer(
              absorbing: !mapInteractivityNot.value,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _currentPosition.latLng,
                  zoom: 4,
                ),
                scrollGesturesEnabled: mapInteractivityNot.value,
                zoomGesturesEnabled: mapInteractivityNot.value,
                tiltGesturesEnabled: mapInteractivityNot.value,
                rotateGesturesEnabled: mapInteractivityNot.value,
                zoomControlsEnabled: mapInteractivityNot.value,
                onMapCreated: (controller) {
                  // The GoogleMap widget creates the map controller internally and
                  // then passes it to the widget tree here.
                  _googleMapsPageHelpers.mapController = controller;
                },
                markers: _selectedMarker != null ? {_selectedMarker!} : {},

                // ACTION: User clicks a spot on the map
                onTap: (LatLng tappedPosition) async {
                  if (!mapInteractivityNot.value || _isSelectingSuggestion) {
                    return;
                  }
                  FocusManager.instance.primaryFocus?.unfocus();
                  _lastTappedPosition = tappedPosition;
                  if (kDebugMode) {
                    print(
                      'Running GoogleMap.onTap(), tappedPosition: $tappedPosition',
                    );
                  }
                  final PlaceType placeTypeFilter =
                      _appSettingsNot?.value?.placeType ?? PlaceType.address;
                  _resolveAndSelectLocation(tappedPosition, placeTypeFilter);
                },
              ),
            );
          },
        ),
        // THE FLOATING SEARCH BAR
        Positioned(
          top: 20,
          left: 20,
          right: 20,
          child: Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: PointerInterceptor(
                child: TypeAheadField<Map<String, dynamic>>(
                  controller: _searchController,
                  builder: (context, controller, focusNode) => StatefulBuilder(
                    builder: (context, setTextFieldState) {
                      return Focus(
                        onFocusChange: (hasFocus) => setTextFieldState(
                          () => _isSearchFocused = hasFocus,
                        ),
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Search address or city...',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                            border: InputBorder.none,
                            prefixIcon: Icon(Icons.search),
                            suffixIcon: _isSearchFocused
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        alignment: Alignment.center,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: ElevatedButton(
                                          onPressed: () {
                                            Scaffold.of(context)
                                                .openEndDrawer();
                                            widget.placeTypeExpansibleCont
                                                .expand();
                                          },
                                          child: Text(
                                            'Search: '
                                            '${_appSettingsNot?.value?.placeType.levelDescription}',
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                  suggestionsCallback: (search) {
                    final PlaceType placeTypeFilter =
                        _appSettingsNot?.value?.placeType ?? PlaceType.address;
                    return _googleMapsPageHelpers.getAutocompleteSuggestions(
                      input: search,
                      currentPosition: _currentPosition,
                      placeTypeFilter: placeTypeFilter,
                    );
                  },
                  decorationBuilder: (context, child) => PointerInterceptor(
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(8),
                      child: child,
                    ),
                  ),
                  itemBuilder: (context, suggestion) {
                    return ListTile(
                      leading: const Icon(Icons.location_on),
                      title: Text(suggestion['description']!),
                    );
                  },
                  onSelected: (suggestion) async {
                    try {
                      _isSelectingSuggestion = true;
                      final int thisRequestToken = ++_selectionRequestToken;
                      if (kDebugMode) {
                        print('Running TypeAheadField.onSelected');
                      }
                      _searchController.text = suggestion['description']!;

                      if (kDebugMode) {
                        print(
                          'In TypeAheadField.onSelected, about to call and await _getLatLngFromPlaceId()',
                        );
                      }
                      LatLng? targetCoordinates =
                          await GoogleMapsPageHelpers.getLatLngFromPlaceId(
                            suggestion['place_id']!,
                          );
                      if (kDebugMode) {
                        print(
                          'In TypeAheadField.onSelected, just got back response from _getLatLngFromPlaceId(), targetCoordinates: $targetCoordinates',
                        );
                      }
                      if (targetCoordinates != null) {
                        final NamedLatLng newLocation = NamedLatLng.fromLatLng(
                          latLng: targetCoordinates,
                          name: _searchController.text,
                        );
                        if (kDebugMode) {
                          print(
                            'In TypeAheadField.onSelected, targetCoordinates received were NOT null',
                          );
                        }
                        if (!mounted ||
                            _selectionRequestToken != thisRequestToken) {
                          return;
                        }
                        _updateMarkerAndSetState(newLocation);
                        _lastTappedPosition = targetCoordinates;
                        await _googleMapsPageHelpers.moveMapTo(
                          targetCoordinates,
                        );
                        if (kDebugMode) {
                          print(
                            'In TypeAheadField.onSelected, just triggered _updateMarker and _moveMapTo',
                          );
                        }
                      } else {
                        if (kDebugMode) {
                          print(
                            'In TypeAheadField.onSelected, targetCoordinates received were null',
                          );
                        }
                      }
                    } finally {
                      _isSelectingSuggestion = false;
                    }
                  },
                ),
              ),
            ),
          ),
        ),
        // "GO" BUTTON TO NAVIGATE TO HEATMAP
        Positioned(
          bottom: 30,
          left: 20,
          right: 20,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 400),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 1.0),
                      blurRadius: 12,
                      spreadRadius: 1,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: PointerInterceptor(
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.primary,
                        foregroundColor:
                            Theme.of(context).brightness == Brightness.dark
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 24,
                        ),
                      ),
                      onPressed: () {
                        context.read<MapInteractivityNot>().value = false;
                        if (kDebugMode) {
                          print(
                            "Proceeding with coordinates: $_currentPosition",
                          );
                        }
                        context
                            .read<ChartSettingsNot>()
                            .updateCurrentChartSettings(
                              newLocation: _currentPosition,
                            );
                        if (kDebugMode) {
                          print(
                            "Just finished updating current location CurrentChartSettingsNotifier.  About to pop or push",
                          );
                        }
                        // If user came from heat map to change location, pop.  If user came here because no saved location, push (or replace?)
                        if (widget.isInitialLoad) {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const ChartPageRoute(),
                            ),
                          );
                        } else {
                          Navigator.of(context).pop();
                        }
                        if (kDebugMode) {
                          print("Just triggerred an navigator route change");
                        }
                        if (context
                                .read<AppSettingsNot>()
                                .value
                                ?.defaultLocation ==
                            null) {
                          context.read<AppSettingsNot>().updateLocation(
                            _currentPosition,
                          );
                        }
                      },
                      child: const Text(
                        "Get Sun Strength",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// {@template LocationAppBar}
///
/// [Scaffold.appBar] for this route extracted for code readability.
///
/// {@endtemplate}
class LocationAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// {@macro LocationAppBar}
  const LocationAppBar({super.key});

  /// Method that dispalys help dialog box in this route.  Defined here as a
  /// static function so that it can be called by
  /// [_LocationSelectionBodyState.initState] if
  /// [LocationSelectionBody.isInitialLoad] is true.
  static Future<void> showLocationHelpDialog(BuildContext context) async {
    if (kDebugMode) {
      print('about to set MatInteractivityNot.value to false');
    }
    context.read<MapInteractivityNot>().value = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(dialogContext).pop(),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: PointerInterceptor(
              child: AlertDialog(
                title: const Text('Welcome to TrueUV!'),
                content: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 600),
                    child: const InformationPageTextLocation(),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Ok'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (kDebugMode) {
      print(
        'Just returned out of showDialog and about to set MatInteractivityNot.value to true',
      );
    }
    if (!context.mounted) return;
    Timer.run(() {
      if (context.mounted) {
        context.read<MapInteractivityNot>().value = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChartSettingsNot>(
      builder: (context, currentChartSettingsNotifier, child) {
        return AppBar(
          title: const Text("Select Your Location"),
          leading: currentChartSettingsNotifier.value == null
              ? null
              : IconButton(
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => const ChartPageRoute(),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.arrow_back),
                ),

          actions: [
            IconButton(
              onPressed: () => showLocationHelpDialog(context),
              icon: Icon(Icons.info),
            ),
            Builder(
              builder: (scaffoldContext) => IconButton(
                onPressed: () => Scaffold.of(scaffoldContext).openEndDrawer(),
                icon: const Icon(Icons.menu),
                tooltip: MaterialLocalizations.of(scaffoldContext)
                    .openAppDrawerTooltip,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

/// {@template InformationPageTextLocation}
///
/// A [Column] of just the text that will be served in the informational pop up.
///
/// {@endtemplate}
class InformationPageTextLocation extends StatelessWidget {
  /// {@macro InformationPageTextLocation}
  const InformationPageTextLocation({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading('With this tool, you can:', spaceBefore: false),
        BulletedList(
          items: [
            'Look up the UV risk for any day in any location',
            'Find the actual path of the sun in the sky on any day for any '
                'location on Earth',
            'See how the sun\'s strength varies throughout the year and even '
                'compare how that looks at different places on Earth',
          ],
        ),
        SectionHeading('How to use this tool'),
        BodyParagraph(
          'The first thing you have to do is pick a location.  If you '
          'eventually look up different locations, you\'ll see what a huge '
          'difference this makes!\n\n'
          'After you click a location on the map, click the button at the '
          'bottom to acutally see sun\'s strength, its path in the sky, and '
          'so on.\n\n'
          'You can always look up a different location or even a different '
          'year.  Next time you use this tool, it will automatically take you '
          'back to your default location, which you can change whenever you '
          'want.',
        ),
        SectionHeading('How to use the map screen'),
        BodyParagraph(
          'You can use the search bar to look up specific places, cities, or '
          'even coordinates.  Just click the one you\'re looking for, and the '
          'map will take you there.\n\n'
          'If you\'d rather, you could also just click any point on the '
          'map.\n\n'
          'However you find your desired location, once you click it and a '
          'marker is displayed, just click the button at the bottom to move '
          'on to the rest of the app.',
        ),
        SectionHeading('Click the "i" icon for more information'),
        BodyParagraph(
          'All screens on this app have that icon.  Click it to either '
          're-read this page or get other information relevant to whatever '
          'you\'re currently viewing.\n\n',
        ),
      ],
    );
  }
}

/// {@template MapInteractivityNot}
///
/// [bool] that records if this screen should listen to tap.  This is needed
/// because sometimes the [IndexedStack] works poorly with the [GoogleMap]
/// and results in spurious "ghost clicks" after the screen should be hidden.
/// In that case, Flutter might think that the [GoogleMap] should still be
/// considered clickable, but this field will be false.  In this widget, the
/// only thing that will manually make the [GoogleMap] not clickable is this
/// button that launches the chart route with the selected location.
///
/// {@endtemplate}
class MapInteractivityNot extends ValueNotifier<bool> {
  /// {@macro MapInteractivityNot}
  MapInteractivityNot(super.value);
}
