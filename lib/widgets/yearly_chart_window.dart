import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sun_strength_app/models/row_to_column.dart';

import '../models/chart_notifiers.dart';
import '../models/helpers.dart';
import '../models/main_notifiers.dart';
import '../screens/location_selection_route.dart';
import 'color_scale_widget.dart';
import 'yearly_chart_widget.dart';

class YearlyChartWindow extends StatelessWidget {
  const YearlyChartWindow({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 10,
      children: [
        Center(child: const YearlyChart(nXAxisBuckets: 12, nYAxisBuckets: 6)),
        const ColorScaleWidget(),
        const KButtonRow(),
        const LocationButtonRow(),
        const DropdownColorschemeButton(),
      ],
    );
  }
}

class DropdownColorschemeButton extends StatelessWidget {
  const DropdownColorschemeButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(kButtonTapTargetPadding),
      child: Selector<AppSettingsNot, NamedColorMap?>(
        selector: (_, savedSettingsNotifier) =>
            savedSettingsNotifier.value?.colorScheme,
        builder: (context, colorScheme, child) => DropdownMenu<NamedColorMap>(
          initialSelection: colorScheme,
          label: const Text('Select Color Scheme'),
          onSelected: (NamedColorMap? value) {
            if (value == null) {
              context.read<AppSettingsNot>().clearColorScheme();
            } else {
              context.read<AppSettingsNot>().updateColorScheme(value);
            }
          },
          dropdownMenuEntries: List<DropdownMenuEntry<NamedColorMap>>.generate(
            namedColorMaps.length,
            (index) => DropdownMenuEntry<NamedColorMap>(
              value: namedColorMaps[index],
              label: namedColorMaps[index].$1,
            ),
          ),
        ),
      ),
    );
  }
}

class KButtonRow extends StatelessWidget {
  const KButtonRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<KValueNot>(
      builder: (context, kNotifer, child) {
        print('Building k button row, k: ${kNotifer.value}');
        return Row(
          spacing: 20,
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: kNotifer.value == 0.3
                  ? null
                  : () {
                      print(
                        'current k: ${kNotifer.value}, about to change it to 0.3',
                      );
                      kNotifer.value = 0.3;
                    },
              child: Text('Visible light'),
            ),
            ElevatedButton(
              onPressed: kNotifer.value == 0.64
                  ? null
                  : () {
                      print(
                        'current k: ${kNotifer.value}, about to change it to 0.64',
                      );
                      kNotifer.value = 0.64;
                    },
              child: Text('UV-A'),
            ),
            ElevatedButton(
              onPressed: kNotifer.value == 2
                  ? null
                  : () {
                      print(
                        'current k: ${kNotifer.value}, about to change it to 2',
                      );
                      kNotifer.value = 2;
                    },
              child: Text('UV-B'),
            ),
          ],
        );
      },
    );
  }
}

class LocationButtonRow extends StatelessWidget {
  const LocationButtonRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ChartSettingsNot>(
      builder: (context, currentChartSettingsNotifier, child) {
        return RowToColumnRenderWidget(
          key: ValueKey('LocationButtonRow'),
          rowMainAxisSize: MainAxisSize.min,
          rowSpacing: 20,
          rowCrossAxisAlignment: CrossAxisAlignment.center,
          columnMainAxisSize: MainAxisSize.min,
          columnCrossAxisAlignment: CrossAxisAlignment.center,
          columnSpacing: 5,
          children: [
            RowToColumnDebugLabelWrapper(
              debugLabel: 'Save as default location button',
              child: ElevatedButton(
                onPressed:
                    (context.read<AppSettingsNot>().value?.defaultLocation ==
                            currentChartSettingsNotifier.value?.location ||
                        currentChartSettingsNotifier.value?.location == null)
                    ? null
                    : () async {
                        await context.read<AppSettingsNot>().updateLocation(
                          currentChartSettingsNotifier.value!.location,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Location saved as default'),
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                              width:
                                  200, // Narrows the width to look like a toast
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          );
                        }
                      },
                child: const Text('Save as default location'),
              ),
            ),
            RowToColumnDebugLabelWrapper(
              debugLabel: 'Change location button',
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LocationSelectionRoute(),
                  ),
                ),
                child: Text('Change location'),
              ),
            ),
            RowToColumnDebugLabelWrapper(
              debugLabel: 'Reset to default location button, wrapped',
              child: Selector<AppSettingsNot, NamedLatLng?>(
                selector: (_, savedSettingsNotifier) =>
                    savedSettingsNotifier.value?.defaultLocation,
                builder: (context, defaultLocation, child) => ElevatedButton(
                  onPressed:
                      (defaultLocation == null ||
                          currentChartSettingsNotifier.value?.location ==
                              defaultLocation)
                      ? null
                      : () => currentChartSettingsNotifier
                            .updateCurrentChartSettings(
                              newLocation: context
                                  .read<AppSettingsNot>()
                                  .value!
                                  .defaultLocation,
                            ),
                  child: Text('Reset to default location'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
