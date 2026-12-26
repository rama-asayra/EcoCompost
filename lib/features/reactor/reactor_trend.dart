import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import 'reactor_labels.dart';
import 'reactor_overview.dart';
import 'trend_painter.dart';

class ReactorTrend extends StatefulWidget {
  const ReactorTrend({super.key, required this.overview});

  final ReactorOverview overview;

  @override
  State<ReactorTrend> createState() => _ReactorTrendState();
}

class _ReactorTrendState extends State<ReactorTrend> {
  static const both = 'temperatures';
  String _selected = both;
  int _seconds = 0;

  @override
  Widget build(BuildContext context) {
    final overview = widget.overview;
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final options = {
      both: s.reactorBothProbes,
      for (final channel in overview.channels)
        channel.id: reactorChannelLabel(channel, s),
    };
    final selected = options.containsKey(_selected) ? _selected : both;
    final channels = selected == both
        ? [ReactorChannel.firstTemperature, ReactorChannel.secondTemperature]
        : [overview.channels.firstWhere((channel) => channel.id == selected)];
    final histories = [
      for (final channel in channels) overview.history(channel),
    ];
    final dates =
        histories
            .expand((series) => series.map((sample) => sample.observedAt))
            .toList()
          ..sort();
    final span = dates.isEmpty
        ? 0
        : dates.last.difference(dates.first).inSeconds;
    final ranges = {
      0: s.reactorAllHistory,
      if (span > 30) 30: s.reactorThirtySeconds,
      if (span > 120) 120: s.reactorTwoMinutes,
    };
    final seconds = ranges.containsKey(_seconds) ? _seconds : 0;
    final cutoff = seconds == 0 || dates.isEmpty
        ? null
        : dates.last.subtract(Duration(seconds: seconds));
    final data = [
      for (final (index, channel) in channels.indexed)
        [
          for (final sample in histories[index])
            if (cutoff == null || !sample.observedAt.isBefore(cutoff))
              (
                at: sample.observedAt,
                value: overview.engineeringValue(sample, channel),
              ),
        ],
    ];
    final all = data.expand((line) => line).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    final values = all.map((point) => point.value).nonNulls.toList()..sort();
    final reference = overview.reference(channels.first);
    final limits = [
      if (reference?.minimum case final min?) min,
      if (reference?.maximum case final max?) max,
    ];
    final unit = reactorUnit(channels.first.unit, s);
    final low = values.isEmpty ? 0.0 : [...values, ...limits].reduce(math.min);
    final high = values.isEmpty ? 1.0 : [...values, ...limits].reduce(math.max);
    final padding = (high - low) * .08;
    final minimum = low - (padding == 0 ? 1 : padding);
    final maximum = high + (padding == 0 ? 1 : padding);
    const colors = [EcoColors.forest, Color(0xff986035)];

    return EcoChartContainer(
      title: s.reactorTrends,
      controls: DropdownButton<String>(
        isExpanded: true,
        value: selected,
        items: [
          for (final entry in options.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => setState(() {
          _selected = value ?? both;
          _seconds = 0;
        }),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ranges.length > 1)
            Wrap(
              spacing: EcoSpace.xs,
              children: [
                for (final entry in ranges.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: seconds == entry.key,
                    onSelected: (_) => setState(() => _seconds = entry.key),
                  ),
              ],
            ),
          if (values.isEmpty)
            Text(s.noReadingsAvailable)
          else ...[
            Wrap(
              spacing: EcoSpace.sm,
              runSpacing: EcoSpace.xxs,
              children: [
                for (final (i, channel) in channels.indexed)
                  Text(
                    '● ${s.labelValue(reactorChannelLabel(channel, s), unit)}',
                    style: EcoType.caption.copyWith(color: colors[i]),
                  ),
              ],
            ),
            const SizedBox(height: EcoSpace.xs),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  SizedBox(
                    height: 148,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final value in [
                          maximum,
                          (minimum + maximum) / 2,
                          minimum,
                        ])
                          Text(labels.number(value, 1), style: EcoType.caption),
                      ],
                    ),
                  ),
                  const SizedBox(width: EcoSpace.xs),
                  Expanded(
                    child: Semantics(
                      label: [
                        s.chartAccessibility,
                        for (final (i, line) in data.indexed)
                          [
                            reactorChannelLabel(channels[i], s),
                            for (final point in [
                              line.firstOrNull,
                              line.lastOrNull,
                            ].nonNulls)
                              s.labelValue(
                                labels.clock(point.at),
                                point.value != null
                                    ? s.formattedReading(
                                        labels.number(point.value!, 1),
                                        unit,
                                      )
                                    : s.unavailable,
                              ),
                          ].join(' '),
                      ].join(', '),
                      child: SizedBox(
                        height: 136,
                        child: CustomPaint(
                          painter: TrendPainter(
                            series: [
                              for (final (i, points) in data.indexed)
                                (points: points, color: colors[i]),
                            ],
                            start: all.first.at,
                            end: all.last.at,
                            minimum: minimum,
                            maximum: maximum,
                            references: limits,
                            interval: overview
                                .snapshot
                                .reactorReferences
                                ?.sampleInterval,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              textDirection: TextDirection.ltr,
              alignment: WrapAlignment.spaceBetween,
              spacing: EcoSpace.sm,
              children: [
                Text(labels.clock(all.first.at), style: EcoType.caption),
                if (all.last.at != all.first.at)
                  Text(labels.clock(all.last.at), style: EcoType.caption),
              ],
            ),
            if (reference != null && limits.isNotEmpty)
              Text(
                reactorReferenceLabel(
                  reference,
                  s,
                  (value) => labels.number(value, 1),
                ),
                style: EcoType.caption,
              ),
            if (all.any((point) => point.value == null))
              Text(s.reactorTrendGaps, style: EcoType.caption),
          ],
        ],
      ),
    );
  }
}
