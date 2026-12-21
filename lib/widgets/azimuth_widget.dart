import 'dart:core';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sun_strength_app/models/main_notifiers.dart';
import 'package:sun_strength_app/models/row_to_column.dart';

import '../models/chart_notifiers.dart';
import '../models/helpers.dart';
import 'globe_widget.dart';

/// {@template AzimuthChartWindow}
///
/// This widget is the entire right side of the chart screen and defined in
/// [ScrollableChartPageContent]
///
/// It contains the entire window that contains the azimuth chart.  It
/// also therefore constains the title, the buttons, etc.
///
/// {@endtemplate}
class AzimuthChartWindow extends StatelessWidget {
  /// {@macro AzimuthChartWindow}
  const AzimuthChartWindow({super.key});

  @override
  Widget build(BuildContext context) {
    return CNP<AzChartSizeNotifier>(
      create: (context) => AzChartSizeNotifier(AzChartSize.large),
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RowToColumnRenderWidget(
              key: ValueKey('Azimuth chart header'),
              rowMainAxisAlignment: MainAxisAlignment.spaceBetween,
              rowCrossAxisAlignment: CrossAxisAlignment.center,
              columnCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RowToColumnDebugLabelWrapper(
                  debugLabel: 'Azimuth chart title and subtitle',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sun strength and location on a single day',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      C<DayDataNot>(
                        builder: (context, dayDataNot, _) {
                          return Text(
                            DateFormat('d MMM yyyy')
                                .format(dayDataNot.value.first.tzDateTime),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontStyle: FontStyle.italic),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                RowToColumnDebugLabelWrapper(
                  debugLabel: 'Azimuth chart size button row',
                  child: C<AzChartSizeNotifier>(
                    builder: (context, azChartSizeNotifier, _) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 4,
                        children: [
                          ElevatedButton(
                            onPressed:
                                azChartSizeNotifier.value == AzChartSize.small
                                ? null
                                : () {
                                    azChartSizeNotifier.value =
                                        AzChartSize.small;

                                    if (kDebugMode) {
                                      print(
                                        'changing C<AzChartSizeNotifier>, value: ${azChartSizeNotifier.value.name}',
                                      );
                                    }
                                  },
                            child: Text('S'),
                          ),
                          ElevatedButton(
                            onPressed:
                                azChartSizeNotifier.value == AzChartSize.medium
                                ? null
                                : () {
                                    azChartSizeNotifier.value =
                                        AzChartSize.medium;
                                    if (kDebugMode) {
                                      print(
                                        'changing C<AzChartSizeNotifier>, value: ${azChartSizeNotifier.value.name}',
                                      );
                                    }
                                  },
                            child: Text('M'),
                          ),
                          ElevatedButton(
                            onPressed:
                                azChartSizeNotifier.value == AzChartSize.large
                                ? null
                                : () {
                                    azChartSizeNotifier.value =
                                        AzChartSize.large;
                                    if (kDebugMode) {
                                      print(
                                        'changing C<AzChartSizeNotifier>, value: ${azChartSizeNotifier.value.name}',
                                      );
                                    }
                                  },
                            child: Text('L'),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
            Container(
              alignment: Alignment.center,
              child: const GlobeVizHolder(),
              // const BirdsEyeWidget(),
            ),
          ],
        );
      },
    );
  }
}
