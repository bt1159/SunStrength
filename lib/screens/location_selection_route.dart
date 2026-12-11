import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps/google_maps_core.dart' as gmaps;
import 'package:google_maps/google_maps_geocoding.dart' as gmaps_geo;
import 'package:google_maps/google_maps_places.dart' as gmaps_places;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
class LocationSelectionRoute extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (isInitialLoad) {
      return const Scaffold(
        appBar: LocationAppBar(),
        drawer: MainScaffoldDrawer(),
        body: LocationSelectionBody(isInitialLoad: true),
      );
    } else {
      return const Scaffold(
        appBar: LocationAppBar(),
        drawer: MainScaffoldDrawer(),
        body: LocationSelectionBody(),
      );
    }
  }
}

/// {@template LocationSelectionBody}
///
/// aszdf
///
/// {@endtemplate}
class LocationSelectionBody extends StatefulWidget {
  /// {@macro LocationSelectionBody}
  const LocationSelectionBody({super.key, this.isInitialLoad = false});

  /// {@macro isInitialized}
  final bool isInitialLoad;

  @override
  State<LocationSelectionBody> createState() => _LocationSelectionBodyState();
}

class _LocationSelectionBodyState extends State<LocationSelectionBody> {
  /// [Controller] tied to the search bar at the top
  final TextEditingController _searchController = TextEditingController();

  /// A custom helper class that contains the controller for the [GoogleMap] as
  /// well as the methods associated with it.  Using this helper class makes
  /// this state object's code more readable.
  final _GoogleMapsPageHelpers _googleMapsPageHelpers =
      _GoogleMapsPageHelpers();

  /// Map center, defined with user's default on first loading but then updated
  /// as the user uses the map
  late NamedLatLng _currentPosition;

  /// The [Marker] on the google map that displays the currently selected
  /// location.
  Marker? _selectedMarker;

  /// Monotonically increasing counter used to discard stale async geocoding
  /// or place-lookup responses if a newer location selection has started.
  int _selectionRequestToken = 0;

  /// [bool] that records if this screen should listen to tap.  This is needed
  /// because sometimes the [IndexedStack] works poorly with the [GoogleMap]
  /// and results in spurious "ghost clicks" after the screen should be hidden.
  /// In that case, Flutter might think that the [GoogleMap] should still be
  /// considered clickable, but this field will be false.  In this widget, the
  /// only thing that will manually make the [GoogleMap] not clickable is this
  /// button that launches the chart route with the selected location.
  bool _isMapInteractive = true;

  /// Tracks whether an autocomplete suggestion selection is currently in flight
  bool _isSelectingSuggestion = false;

  /// Wraps [_updateMarker] in a [setState] call
  void _updateMarkerAndSetState(NamedLatLng location) {
    setState(() => _updateMarker(location));
  }

  /// Updates location-tracking variable to new location and triggers an update
  /// of the map marker.  The new location will be sent to the chart settings
  /// notifier if the user clicks the button to generate solar chart.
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
      _updateMarker(currentAppLocation);
    } else {
      _currentPosition = NamedLatLng.fromLatLng(
        latLng: LatLng(39.8283, -98.5795),
        name: 'Temp',
      );
    }
    if (widget.isInitialLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        LocationAppBar.showLocationHelpDialog(context);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _googleMapsPageHelpers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    print('Is it the initial load? ${widget.isInitialLoad}');
    return Stack(
      children: [
        // THE MAP (Fills the background)
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _currentPosition.latLng,
            zoom: 4,
          ),
          onMapCreated: (controller) {
            // The GoogleMap widget creates the map controller internally and
            // then passes it to the widget tree here.
            _googleMapsPageHelpers.mapController = controller;
          },
          markers: _selectedMarker != null ? {_selectedMarker!} : {},

          // ACTION: User clicks a spot on the map
          onTap: (LatLng tappedPosition) async {
            if (!_isMapInteractive || _isSelectingSuggestion) {
              return;
            }
            FocusManager.instance.primaryFocus?.unfocus();
            final int thisRequestToken = ++_selectionRequestToken;
            print('Running GoogleMap.onTap(), tappedPosition: $tappedPosition');
            String? address = await _googleMapsPageHelpers.getAddressFromLatLng(
              tappedPosition,
            );
            final NamedLatLng newLocation = NamedLatLng.fromLatLng(
              latLng: tappedPosition,
              name: address ?? _searchController.text,
            );

            if (!mounted || _selectionRequestToken != thisRequestToken) {
              return;
            }
            if (address != null) {
              print('Got address after clicking the map, address: $address');
              _searchController.text = address;
            } else {
              print('Clicked map but address was null');
            }
            _updateMarkerAndSetState(newLocation);

            print('Finishing GoogleMap.onTap()');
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
              child: TypeAheadField<Map<String, dynamic>>(
                controller: _searchController,
                builder: (context, controller, focusNode) {
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration: const InputDecoration(
                      hintText: 'Search address or city...',
                      border: InputBorder.none,
                      icon: Icon(Icons.search),
                    ),
                  );
                },
                // Calls Google API as user types
                suggestionsCallback: (search) =>
                    _googleMapsPageHelpers.getAutocompleteSuggestions(
                      input: search,
                      currentPosition: _currentPosition,
                    ),
                // Renders the dropdown items
                itemBuilder: (context, suggestion) {
                  return ListTile(
                    leading: const Icon(Icons.location_on),
                    title: Text(suggestion['description']!),
                  );
                },
                // emptyBuilder: ,

                // ACTION: User selects an address suggestion
                onSelected: (suggestion) async {
                  try {
                    _isSelectingSuggestion = true;
                    final int thisRequestToken = ++_selectionRequestToken;
                    print('Running TypeAheadField.onSelected');
                    _searchController.text = suggestion['description']!;

                    print(
                      'In TypeAheadField.onSelected, about to call and await _getLatLngFromPlaceId()',
                    );
                    LatLng? targetCoordinates = await _googleMapsPageHelpers
                        .getLatLngFromPlaceId(suggestion['place_id']!);
                    print(
                      'In TypeAheadField.onSelected, just got back response from _getLatLngFromPlaceId(), targetCoordinates: $targetCoordinates',
                    );
                    if (targetCoordinates != null) {
                      final NamedLatLng newLocation = NamedLatLng.fromLatLng(
                        latLng: targetCoordinates,
                        name: _searchController.text,
                      );
                      print(
                        'In TypeAheadField.onSelected, targetCoordinates received were NOT null',
                      );
                      if (!mounted ||
                          _selectionRequestToken != thisRequestToken) {
                        return;
                      }
                      _updateMarkerAndSetState(newLocation);
                      await _googleMapsPageHelpers.moveMapTo(
                        targetCoordinates,
                      ); //This is actually async, does that matter?
                      print(
                        'In TypeAheadField.onSelected, just triggered _updateMarker and _moveMapTo',
                      );
                    } else {
                      print(
                        'In TypeAheadField.onSelected, targetCoordinates received were null',
                      );
                    }
                  } finally {
                    _isSelectingSuggestion = false;
                  }
                },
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
              child: SizedBox(
                width: double.infinity,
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
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      // High-contrast primary accent instead of dark-mode surface grey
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
                      _isMapInteractive = false;
                      print("Proceeding with coordinates: $_currentPosition");
                      context
                          .read<ChartSettingsNot>()
                          .updateCurrentChartSettings(
                            newLocation: _currentPosition,
                          );
                      print(
                        "Just finished updating current location CurrentChartSettingsNotifier.  About to pop or push",
                      );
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
                      print("Just triggerred an navigator route change");
                      if (context
                              .read<SavedAppSettingsNot>()
                              .value
                              ?.defaultLocation ==
                          null) {
                        context.read<SavedAppSettingsNot>().updateLocation(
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

  static Future<void> showLocationHelpDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Information'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 600),
            child: const InformationPageTextLocation(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Ok'),
          ),
        ],
      ),
    );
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
          ],
        );
      },
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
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
class _GoogleMapsPageHelpers {
  /// {@macro GoogleMapsPageHelpers}
  _GoogleMapsPageHelpers();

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

  /// Pans the map visual inside [GoogleMap] to a given latitude and longitude
  Future<void> moveMapTo(LatLng position) async {
    double currentZoomeLevel = await mapController?.getZoomLevel() ?? 0;
    mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: position, zoom: currentZoomeLevel),
      ),
    );
  }

  /// Given the string in the search bar, fetches a list of autocomplete
  /// suggestions from the Google service.
  Future<List<Map<String, String>>?> getAutocompleteSuggestions({
    required String input,
    required NamedLatLng currentPosition,
  }) async {
    if (input.trim().isEmpty) {
      return null;
    }

    try {
      // 2. Set up the request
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
          radius: distanceInMeters, // 50,000 meters = 50 km (approx. the size of Atlantic County and surroundings)
        );
      }

      // 3. THE MAGIC FIX: If the input is a 5-digit number, force it to search cities/regions.
      if (RegExp(r'^\d{5}$').hasMatch(input.trim())) {
        request.types = ['(regions)'];
      }

      // 4. Await the modern Promise!
      // getPlacePredictions now returns a JSPromise that resolves to an AutocompleteResponse
      final gmaps_places.AutocompleteResponse response =
          // await (service.getPlacePredictions(request) as JSPromise).toDart;
          await _service.getPlacePredictions(request);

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
      // Catch network errors or API quota limits silently so the UI doesn't crash
      print('Error fetching autocomplete suggestions: $e');
      return [];
    }
  }

  /// Utility class to convert [placeId] from google autocomplete service to
  /// latitude and longitude
  Future<LatLng?> getLatLngFromPlaceId(String placeId) async {
    print(
      'starting _getLatLngFromPlaceId.  placeId: $placeId.  This is only ever called from TypeAheadField.onSelected',
    );

    try {
      // Set up the API call.  You first instantiate the [gmaps_places.Place] using
      // [gmaps_places.PlaceOptions] to define the placeID.  Then, execute the API call to
      // actually fetch the information we want using [gmaps_places.FetchFieldsRequest] and then
      // [gmaps_places.Place.fetchFields].  In this case, we want the location field.
      final gmaps_places.PlaceOptions placeOptions = gmaps_places.PlaceOptions()
        ..id = placeId;
      final gmaps_places.Place place = gmaps_places.Place(placeOptions);
      final gmaps_places.FetchFieldsRequest fieldsRequest =
          gmaps_places.FetchFieldsRequest()..fields = ['location'];
      final JSAny? jsPromise = place.fetchFields(fieldsRequest);

      // Now that we have the promise of a response, we await it to get the actual response.
      // Then, since we know the response will be the equivalent of a Dart Map, we use dartify()
      // to convert the response to a Dart [Map].  Keep in mind, we are manipulating the direct
      // API response.  That response has one field that we care about, 'place'.  That holds the
      // actual Place object that was returned by the API.  Keep in mind, though, that this Place
      // object ONLY has the location property since that was the only property we asked for.
      // Instead of dartify(), we could instead use the .hasProperty method for the JS Interop,
      // but that does not actually seem better.
      if (jsPromise != null) {
        // 4. Await the JS Promise conversion into a usable Dart response
        final JSAny? jsResponseAny = await (jsPromise as JSPromise).toDart;
        if (jsResponseAny == null) {
          print('inside _getLatLngFromPlaceId, jsResponseAny == null');
          return null;
        } else {
          final dynamic dartResponse = jsResponseAny.dartify();
          if (dartResponse is Map && dartResponse.containsKey('place')) {
            final JSAny? dartPlaceAny = dartResponse['place'];
            if (dartPlaceAny == null) {
              print('dartPlaceAny is null');
              return null;
              // I should actually do something here.  Why would it return null?  If there is a legitimate reason, I need to accomodate that in the app.
            } else {
              final JSObject placeJSObject = dartPlaceAny as JSObject;
              final gmaps_places.Place placeGoogleObject =
                  placeJSObject as gmaps_places.Place;

              // Now that the response is a [gmaps_places.Place] object, we can simply refer to its location property with a strongly typed getter.  The only type safety issue is to handle nulls.
              if (placeGoogleObject.location != null) {
                // Because resolvedPlace.location is a LegacyJavaScriptObject, we treat it as a JSObject, although we know that it is a LatLng.(_JSObject_)
                final JSObject locationObj =
                    placeGoogleObject.location! as JSObject;

                // Since we know that locationObj is actually a LatLng.(_JSObject_), we know we can use these getter methods to get the coordinates.
                final JSNumber jsLat = locationObj.callMethod('lat'.toJS);
                final JSNumber jsLng = locationObj.callMethod('lng'.toJS);

                print(
                  'inside _getLatLngFromPlaceId, placeGoogleObject.location worked...about to return LatLng',
                );
                return LatLng(jsLat.toDartDouble, jsLng.toDartDouble);
              } else {
                print('placeGoogleObject did not work');
              }
            }
          } else {
            if (dartResponse is Map) {
              print('dartPlace is Map: true');
              print(
                'dartPlace.containsKey('
                'place'
                '): ${dartResponse.containsKey('place')}',
              );
              print('dartPlace.keys.toList(): ${dartResponse.keys.toList()}');
            } else {
              print('dartPlace is Map: false');
            }
          }
        }
      } else {
        print('inside _getLatLngFromPlaceId, jsPromise == null');
      }
    } catch (e) {
      print("Error fetching modern place coordinates: $e");
    }
    print('about to leave _getLatLngFromPlaceId');
    return null;
  }

  /// Utility class to convert a set of latitude and longitude to an actual
  /// address
  Future<String?> getAddressFromLatLng(LatLng position) async {
    print(
      'starting _getAddressFromLatLng.  position.latitude: ${position.latitude},   position.longitude: ${position.longitude}.  This is only ever called from GoogleMaps.onTap',
    );
    try {
      // 1. Initialize the native JS Geocoder engine
      final gmaps_geo.Geocoder geocoder = gmaps_geo.Geocoder();

      // 2. Wrap your Flutter coordinate parameters into a native JS LatLng literal
      final gmaps.LatLng jsLatLng = gmaps.LatLng(
        position.latitude,
        position.longitude,
      );

      // 3. Configure the Geocoder request payload
      final gmaps_geo.GeocoderRequest request = gmaps_geo.GeocoderRequest()
        ..location = jsLatLng;

      // 4. Fire the geocode call across the interop bridge
      final Future<gmaps_geo.GeocoderResponse> jsPromise = geocoder.geocode(
        request,
      );

      // 5. Await the response array
      final gmaps_geo.GeocoderResponse jsResponseAny = await jsPromise;

      // 6. Flatten the raw JS response map down to a native Dart structure
      final dynamic dartResponse = jsResponseAny.dartify();

      if (dartResponse is Map && dartResponse.containsKey('results')) {
        final dynamic resultsList = dartResponse['results'];

        // 7. Check that results were found, then pick the top/closest matches
        if (resultsList is List && resultsList.isNotEmpty) {
          final dynamic topResult = resultsList.first;

          if (topResult is Map && topResult.containsKey('formatted_address')) {
            // Return the complete physical human-readable address text
            return topResult['formatted_address']?.toString();
          }
        }
      }
    } catch (e) {
      // Catch networking anomalies or billing limit flags silently
      return null;
    }
    return null;
  }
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
        SectionHeading('Heatmap chart', spaceBefore: false),
        BodyParagraph(
          'This chart shows the strength of the sun at every moment throughout '
          'an entire year.  As you look across the chart from left to right, you '
          'go from one day to the next, so the far left is January 1st.  As you go '
          'up in the chart, from the bottom to the top, you go from the beginning '
          'to the end of a single day.  You can hover your cursor over the chart '
          'to see the time and date of any specific point and the strength of the '
          'sun at that point.\n\n'
          'The "strength" of the sun is always shown as a percentage of the '
          'strongest sun strength the Earth ever gets, in other words when the sun '
          'is straight up in the sky at the equator.\n\n'
          'You may be suprised by how many places on Earth routinely get over 90% '
          'of that max strength, but it\'s true!',
        ),
        SectionHeading('Visible light vs. UV bands'),
        BodyParagraph(
          'There are three buttons that let you select why kind of sunlight the chart '
          'is considering.  If you click "Visible light", you are essentially looking '
          'at how much visible light your location is reciving. This is pretty much like '
          'the calculators only that calculate your solar energy savings.\n\n'
          'When you click UV-A or UV-B, you are only considering the sun\'s ultraviolet '
          'light.  This is what really matters if you are focusing on skin health and '
          'avoiding sunburn.\n\n'
          'Within ultraviolet light, UV-B is the portion that is, by far, the most dangerous. '
          'You should absolutely avoid a lot of UV-B exposure.  Luckily, most UV-B light gets '
          'blocked whever the sun is a decent amount away from straight overhead.\n\n'
          'Even though UV-A is not as harmful as UV-B, it is better at getting through the '
          'atmosphere.  That means it is still dangerous even when the sun is much lower in '
          'the sky.\n\n'
          'So, what should you click?  Usually, looking at UV-A is the best bet if you are '
          'trying to protect your skin.  That said, it is sometimes helpful to check out '
          'UV-B to see the times you should definitely be the most careful.',
        ),
        SectionHeading('Visible light vs. UV bands'),
        BodyParagraph(
          'The bottom chart primarily shows where the sun will be at any point '
          'during one specific day.  The circular chart works like a compass, so if '
          'it shows the sun at the far left edge at a certain time, that means the '
          'sun will be due East in the sky when it rises.  As the sun gets higher in '
          'the sky, it moves toward the center.  Basically, it\'s a bit like looking '
          'down from a bird\'s eye view.',
        ),
      ],
    );
  }
}
