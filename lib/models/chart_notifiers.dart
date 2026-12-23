import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import 'helpers.dart';

/// {@template SolarDataYNot}
///
/// [ValueNotifier] that holds the [OrbSolValues] objects for an entire year.
/// This is the source all orbital and solar data currently being used
/// throughout the app.  Some charts use the full year's worth of data.  Other
/// charts that only show a single day get their data directly from
/// [DayDataNot], which gets its data in turn from this object.
///
/// In addition to the orbital and solar data for a year, stored as [value],
/// this object also stores two other parameters, [lastK] and
/// [lastcurrentChartSettings], in order to track the input parameters used in
/// the orbital and solar calculations.  That way, the app can institute logic
/// so that, when certain settings are updated, the app can check if the
/// (possibly changed) current settings are different from those used in the
/// latest round of calculations and therefore trigger recalculations.
/// Calculation input tracking parameters:
/// * [lastK] k value used in last solar calculations to target UV band
/// * [lastcurrentChartSettings] location, year, and timezone used in last solar
///   calculations
///
/// Mechanics of updating: When the app determines that the solar calculations
/// need to be redone, it overwrites the data by using the simple
/// [ValueNotifier] setter for [value] and then overwriting the data for [lastK]
/// and/or [lastcurrentChartSettings].
///
/// {@endtemplate}
class YearDataNot extends ValueNotifier<OrbSolInputsAndOutputs?> {
  /// {@macro SolarDataYNot}
  YearDataNot([OrbSolInputsAndOutputs? value]) : super(value = value);

  List<OrbSolValues> get outputsOrEmptyList =>
      value?.outputs ?? <OrbSolValues>[];
}

/// {@template DayDataNot}
///
/// [ValueNotifier] that holds the [OrbSolValues] objects for a single day.
///
/// [YearDataNot] is the single source of truth for the data for the entire
/// year.  When a specific day is selected, this object copies and exposes that
/// day's data from [yearDataNot].  This done as a convenience rather than just
/// exposing the selected date and letting single-day charts select that day's
/// data.
///
/// {@endtemplate}
class DayDataNot extends ValueNotifier<List<OrbSolValues>> {
  /// {@macro DayDataNot}
  DayDataNot(super.value);

  /// This is intended as the update function when [DayDataNot] is exposed via a
  /// [ChangeNotifierProxyProvider] with [YearDataNot] as its dependent input.
  ///
  /// The purpose of this function is, therefore, to respond to a change in
  /// [YearDataNot.value] by updating this object's [value].
  ///
  /// Note: this object's [value] can also be directly changed using its setter,
  /// which is the intended process when only the selected date has changed
  static DayDataNot cNPPUpdateFunction(
    BuildContext context,
    YearDataNot orbitAndSolarValuesListNotifier,
    DayDataNot? oldDayDataNotifier,
  ) {
    if (oldDayDataNotifier == null) {
      // Throw error if previous the previous notifier itself is null (i.e, not
      // the value but the notifier itself)
      throw 'null previous in ProxyProvider';
    } else if (orbitAndSolarValuesListNotifier.value == null) {
      return oldDayDataNotifier..value = <OrbSolValues>[];
    } else {
      final tz.TZDateTime newDataTZDateTime = tz.TZDateTime(
        orbitAndSolarValuesListNotifier.value!.inputs.timeZone,
        orbitAndSolarValuesListNotifier.value!.inputs.year,
      );
      int oldMonth;
      int oldDay;
      if (oldDayDataNotifier.value.isEmpty) {
        // if updating for the first time, value is an empty list
        oldMonth = DateTime.now().month;
        oldDay = DateTime.now().day;
      } else {
        // Replace the old day's data with the new data from the same month &
        // day of the new data's year
        final tz.TZDateTime oldTZDT = oldDayDataNotifier.value.first.tzDateTime;
        oldMonth = oldTZDT.month;
        oldDay = oldTZDT.day;
      }
      // Correct day if currently on Feb 29 in a leap year and moving to a
      // non-leap year.
      if (!isLeapYear(newDataTZDateTime.year) &&
          oldMonth == 2 &&
          oldDay == 29) {
        oldDay = 28;
      }
      final DateTime oldUTCDTInNewYear = DateTime.utc(
        newDataTZDateTime.year,
        oldMonth,
        oldDay,
      );
      final DateTime newDataJanFirstUTCDT = DateTime.utc(
        newDataTZDateTime.year,
        newDataTZDateTime.month,
        newDataTZDateTime.day,
      );
      final int dayIndex = oldUTCDTInNewYear
          .difference(newDataJanFirstUTCDT)
          .inDays;
      return oldDayDataNotifier
        ..value = orbitAndSolarValuesListNotifier.value!.outputs.sublist(
          dataPointsPerDay * dayIndex,
          dataPointsPerDay * (dayIndex + 1) + 1, //I am adding one here so that a day's data contains the data from today at midnight until (and including) tomorrow at midnight.
        );
    }
  }
}

/// {@template KValueNot}
/// [ValueNotifier] that holds the k value currently selected by the user.  k
/// value is used in solar strength calculations to target particular UV
/// frequency bands.
///
/// When the app updates this object's [value], it MUST trigger the update
/// logic, including the pre-check, for [YearDataNot].  This downstream
/// triggering does not happen automatically.
/// {@endtemplate}
class KValueNot extends ValueNotifier<double> {
  /// {@macro KValueNot}
  KValueNot([super.value = 2]);
}

class ChartLayoutMetrics {
  const ChartLayoutMetrics({
    required this.chartLeft,
    required this.chartTop,
    required this.chartWidth,
    required this.chartHeight,
    required this.typicalYAxisLabelHeight,
    required this.maxXAxisLabelHeight,
  });
  final double chartLeft;
  final double chartTop;
  final double chartWidth;
  final double chartHeight;
  final double typicalYAxisLabelHeight;
  final double maxXAxisLabelHeight;

  ChartLayoutMetrics copyWith({
    double? chartLeft,
    double? chartTop,
    double? chartWidth,
    double? chartHeight,
    double? typicalYAxisLabelHeight,
    double? maxXAxisLabelHeight,
  }) {
    return ChartLayoutMetrics(
      chartLeft: chartLeft ?? this.chartLeft,
      chartTop: chartTop ?? this.chartTop,
      chartWidth: chartWidth ?? this.chartWidth,
      chartHeight: chartHeight ?? this.chartHeight,
      typicalYAxisLabelHeight:
          typicalYAxisLabelHeight ?? this.typicalYAxisLabelHeight,
      maxXAxisLabelHeight: maxXAxisLabelHeight ?? this.maxXAxisLabelHeight,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ChartLayoutMetrics &&
            other.chartLeft == chartLeft &&
            other.chartTop == chartTop &&
            other.chartWidth == chartWidth &&
            other.chartHeight == chartHeight &&
            other.typicalYAxisLabelHeight == typicalYAxisLabelHeight &&
            other.maxXAxisLabelHeight == maxXAxisLabelHeight;
  }

  @override
  int get hashCode => Object.hash(
    chartLeft,
    chartTop,
    chartWidth,
    chartHeight,
    typicalYAxisLabelHeight,
    maxXAxisLabelHeight,
  );
}

class ChartLayoutMetricsNot extends ValueNotifier<ChartLayoutMetrics?> {
  ChartLayoutMetricsNot(super.value);
}
