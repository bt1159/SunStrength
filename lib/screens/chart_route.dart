import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sun_strength_app/models/helpers.dart';
import 'package:sun_strength_app/models/row_to_column.dart';

import '../models/chart_notifiers.dart';
import '../models/main_notifiers.dart';
import '../models/orbit_calcs.dart';
import '../widgets/azimuth_widget.dart';
import '../widgets/yearly_chart_window.dart';

/// {@template ChartHomePage}
///
/// Route that contains the full chart route/page.
///
/// Its only actual function is to set up the [Scaffold] and expose three change
/// notifiers: [KValueNot], [YearDataNot], and [DayDataNot].
///
/// All content on this page is shown in a [Column]. The top-most child is
/// intended to stay pinned to the top the whole time.  The lower child is a
/// vertically scrollable.
///
/// {@endtemplate}
class ChartPageRoute extends StatelessWidget {
  /// {@macro ChartHomePage}
  const ChartPageRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const ChartAppBar(),
      endDrawer: const MainScaffoldDrawer(),
      body: Builder(
        builder: (context) {
          if (context.read<ChartSettingsNot>().value == null) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: MultiProvider(
              providers: [
                CNP<KValueNot>(create: (_) => KValueNot(2.0)),
                CNPP2<KValueNot, ChartSettingsNot, YearDataNot>(
                  create: (_) {
                    return YearDataNot();
                  },
                  update: (context, kNot, chartSettingsNot, orbSolValuesListNot) {
                    // Because just changing k allows for a much simpler method, we distinguish between just k changing and any other situation
                    if (orbSolValuesListNot == null) {
                      throw 'null previous in ProxyProvider';
                    } else if (orbSolValuesListNot.value != null &&
                        orbSolValuesListNot.value!.outputs.isNotEmpty &&
                        !orbSolValuesListNot.value!.inputs.anyNonKDifference(
                          chartSettingsNot.value,
                        )) {
                      // Calculation already ran, k is the only thing that could be different
                      print(
                        'running update for orbitAndSolarValuesListNotifier.  orbSolValuesListNot.value?.inputs: ${orbSolValuesListNot.value?.inputs}',
                      );
                      if (!orbSolValuesListNot.value!.inputs.kDifferent(
                        kNot.value,
                      )) {
                        // k also is not different so there are no changes
                        return orbSolValuesListNot;
                      } else {
                        // k is different, but it is the only change, so re-run calcs with minimal steps
                        final List<OrbSolValues> newOutputs =
                            recalculateOrbSolValuesIterNewK(
                              h: 0,
                              k: kNot.value,
                              oldValues: orbSolValuesListNot.value!.outputs,
                            ).toList();
                        final OrbSolInputs newInputs = orbSolValuesListNot
                            .value!
                            .inputs
                            .newK(kNot.value);
                        return orbSolValuesListNot
                          ..value = OrbSolInputsAndOutputs(
                            outputs: newOutputs,
                            inputs: newInputs,
                          );
                      }
                    } else {
                      // either one of chart settings has changed, the calculations were never run before, or both.  k could also be different.
                      print(
                        'running update for orbitAndSolarValuesListNotifier.  orbSolValuesListNot.value?.inputs: ${orbSolValuesListNot.value?.inputs}',
                      );
                      final OrbSolInputs newInputs =
                          OrbSolInputs.fromChartSettings(
                            k: kNot.value,
                            chartSettings: chartSettingsNot.value!,
                          );
                      final List<OrbSolValues> newOutputs =
                          calculateOrbSolValuesIter(inputs: newInputs
                          ).toList();

                      return orbSolValuesListNot
                        ..value = OrbSolInputsAndOutputs(outputs: newOutputs, inputs: newInputs);
                    }
                  },
                ),
                CNPP<YearDataNot, DayDataNot>(
                  create: (_) => DayDataNot(<OrbSolValues>[]),
                  update: DayDataNot.cNPPUpdateFunction,
                ),
              ],
              builder: (context, child) => Column(
                children: [
                  const PinnedChartPageHeading(),
                  const ScrollableChartPageContent(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// {@template PinnedChartHeading}
///
/// Top-most widget inside the [Column] of [ChartPageRoute] that stays pinned at
/// the top and shows a few titles/information contextualizing the chart.
///
/// {@endtemplate}
class PinnedChartPageHeading extends StatelessWidget {
  /// {@macro PinnedChartHeading}
  const PinnedChartPageHeading({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ChartSettingsNot>(
      builder: (context, chartSettingsNot, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              chartSettingsNot.value!.location.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              chartSettingsNot.value!.year.toString(),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        );
      },
    );
  }
}

/// {@template ScrollableChartPageContent}
///
/// Verically scrolling widget that contains this routes main content in the
/// form of a [RowToColumnRenderWidget] with two children, [YearlyChartWindow]
/// and [AzimuthChartWindow], each wrapped in a [FlexibleSometimesWidget].
///
/// All of the inner workings of those two panes should be hanlded inside those
/// widgets, not here.  This widget just creates a vertically scrollable pane
/// that is split in two (as a Row if there is enough space otherwise a column).
///
/// {@endtemplate}
class ScrollableChartPageContent extends StatelessWidget {
  /// {@macro ScrollableChartPageContent}
  const ScrollableChartPageContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SingleChildScrollView(
        child: RowToColumnRenderWidget(
          key: ValueKey('Column of two widgets in chart'),
          rowSpacing: 100,
          rowMainAxisAlignment: MainAxisAlignment.center,
          columnCrossAxisAlignment: CrossAxisAlignment.stretch,
          columnSpacing: 10,
          children: [
            FlexibleSometimesWidget.minMax(
              key: ValueKey('YearlyChartWindow'),
              rowColumnCutoffWidth: 400,
              maxWidthRow: 600,
              child: const YearlyChartWindow(),
            ),
            FlexibleSometimesWidget.minMax(
              key: ValueKey('AzimuthChartWindow'),
              rowColumnCutoffWidth: 400,
              maxWidthRow: 600,
              child: const AzimuthChartWindow(),
            ),
          ],
        ),
      ),
    );
  }
}

/// {@template ChartAppBar}
///
/// [Scaffold.appBar] for this route extracted for code readability.
///
/// {@endtemplate}
class ChartAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// {@macro ChartAppBar}
  const ChartAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      title: const Text('Sun strength'),
      actions: [
        IconButton(
          onPressed: () => showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Information'),
              content: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 600),
                  child: const InformationPageTextChart(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Ok'),
                ),
              ],
            ),
          ),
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
  }

  /// Sets the perferred size of this widget according to a default set in the
  /// material_ui library
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

/// {@template InformationPageText}
///
/// A [Column] of just the text that will be served in the informational pop up.
///
/// {@endtemplate}
class InformationPageTextChart extends StatelessWidget {
  /// {@macro InformationPageText}
  const InformationPageTextChart({super.key});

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
