import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import 'reactor_labels.dart';
import 'reactor_overview.dart';
import 'reactor_trend.dart';

class ReactorMonitoring extends StatelessWidget {
  const ReactorMonitoring({super.key, required this.overview});
  final ReactorOverview overview;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final stage = overview.stage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EcoSectionHeader(title: s.reactorMonitoring),
        EcoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                overview.batchId == null
                    ? s.reactorNoBatch
                    : s.labelValue(
                        s.reactorBatch2,
                        labels.batchId(overview.batchId),
                      ),
                style: EcoType.section,
              ),
              const SizedBox(height: EcoSpace.xs),
              EcoStatusChip(
                status: operatingStatus(
                  stage?.state ?? OperatingState.unavailable,
                ),
                label: switch (stage?.state) {
                  OperatingState.active => s.active,
                  OperatingState.completed => s.completedStatus,
                  OperatingState.waiting => s.waitingStatus,
                  OperatingState.blocked => s.processBlocked,
                  OperatingState.fault => s.faultStatus,
                  OperatingState.idle => s.idle,
                  _ => s.unavailable,
                },
              ),
              if (stage?.reasonCode case final code?)
                Text(simulationLabel(code, s)),
              if (overview.batchId != null)
                Text(s.reactorDeclaredPhase, style: EcoType.caption),
              if (overview.recorded) Text(s.homeMomentRecorded),
              if (stage != null)
                Text(
                  s.labelValue(s.updated, labels.clock(stage.updatedAt)),
                  style: EcoType.caption,
                ),
              if (overview.processingDuration case final duration?)
                Text(
                  s.labelValue(s.reactorElapsed, _duration(duration, labels)),
                ),
            ],
          ),
        ),
        for (final alert in overview.alerts)
          EcoAlertCard(
            title: simulationLabel(alert.code, s),
            timestamp: labels.clock(alert.raisedAt),
            status: EcoStatusChip(
              status: alert.severity == AlertSeverity.critical
                  ? EcoStatus.fault
                  : alert.severity == AlertSeverity.warning
                  ? EcoStatus.warning
                  : EcoStatus.idle,
              label: alert.severity == AlertSeverity.critical
                  ? s.faultStatus
                  : alert.severity == AlertSeverity.warning
                  ? s.warningStatus
                  : s.notifications,
            ),
          ),
        const SizedBox(height: EcoSpace.sm),
        EcoSectionHeader(
          title: s.reactorConditions,
          subtitle: s.reactorReferenceNote,
        ),
        EcoGrid(
          maxColumns: 2,
          children: [
            for (final channel in overview.channels) _sensor(channel, labels),
            _difference(labels),
            if (!overview.snapshot.capabilities.oxygenInstalled)
              EcoSensorCard(
                title: s.oxygenSymbol,
                icon: Icons.air,
                status: EcoStatusChip(
                  status: EcoStatus.notInstalled,
                  label: s.notInstalled,
                ),
              ),
          ],
        ),
        const SizedBox(height: EcoSpace.md),
        ReactorTrend(
          key: ValueKey(overview.snapshot.deviceId),
          overview: overview,
        ),
        const SizedBox(height: EcoSpace.md),
        EcoSectionHeader(title: s.compostingControls),
        EcoGrid(
          maxColumns: 2,
          children: [
            for (final kind in ActuatorKind.values) _actuator(kind, labels),
          ],
        ),
        if (overview.actions.isNotEmpty) ...[
          const SizedBox(height: EcoSpace.sm),
          EcoSectionHeader(title: s.reactorRecentActions),
          EcoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final event in overview.actions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: EcoSpace.xs),
                    child: _EvidenceText(
                      title: [
                        if (event.actuator case final report?)
                          labels.actuator(report.kind)
                        else
                          s.processAutomatic,
                        if (event.result case final result?)
                          commandLabel(result, s),
                      ].join(' · '),
                      details: [
                        labels.clock(event.endedAt ?? event.startedAt),
                        if (event.trigger case final trigger?
                            when trigger.batchId == overview.batchId &&
                                trigger.value != null &&
                                (overview.snapshot.source !=
                                        DataSource.hardware ||
                                    trigger.quality == SampleQuality.measured))
                          s.formattedReading(
                            labels.number(trigger.value!, 1),
                            reactorUnit(trigger.unit, s),
                          ),
                        if (event.reasonCode case final code?)
                          simulationLabel(code, s),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: EcoSpace.md),
        _Maturity(overview: overview, labels: labels),
      ],
    );
  }

  Widget _sensor(ReactorChannel channel, MachinePresentation labels) {
    final s = labels.strings;
    final sample = overview.current(channel);
    final candidate = sample?.value;
    final raw =
        sample?.unit == SensorUnit.raw &&
        candidate != null &&
        candidate.isFinite;
    final value = raw ? candidate : overview.engineeringValue(sample, channel);
    final condition = overview.condition(channel);
    final reference = overview.reference(channel);
    final (status, text) = value == null
        ? (
            sample?.quality == SampleQuality.unavailable
                ? EcoStatus.fault
                : EcoStatus.unavailable,
            channel == ReactorChannel.oxygen
                ? s.unavailableInstalled
                : s.unavailable,
          )
        : raw
        ? (EcoStatus.warning, s.reactorRawNote)
        : switch (condition) {
            ReactorCondition.below => (EcoStatus.warning, s.reactorBelow),
            ReactorCondition.above => (EcoStatus.warning, s.reactorAbove),
            ReactorCondition.within => (EcoStatus.live, s.reactorWithin),
            ReactorCondition.unconfigured => (
              EcoStatus.idle,
              s.reactorNoReference,
            ),
            ReactorCondition.unavailable => (
              EcoStatus.unavailable,
              s.unavailable,
            ),
          };
    return EcoSensorCard(
      title: reactorChannelLabel(channel, s),
      icon: switch (channel.kind) {
        SensorKind.temperature => Icons.device_thermostat,
        SensorKind.moisture => Icons.water_drop_outlined,
        SensorKind.weight => Icons.scale_outlined,
        SensorKind.oxygen => Icons.air,
        _ => Icons.science_outlined,
      },
      value: value == null ? null : labels.number(value, 1),
      unit: value == null ? null : reactorUnit(sample!.unit, s),
      status: EcoStatusChip(
        status: overview.recorded && status == EcoStatus.live
            ? EcoStatus.stale
            : status,
        label: text,
      ),
      detail: [
        if (sample != null)
          s.labelValue(
            labels.clock(sample.observedAt),
            switch (sample.quality) {
              SampleQuality.simulated => s.simulatedReading,
              SampleQuality.measured => s.measuredReading,
              SampleQuality.unavailable => s.unavailable,
            },
          ),
        if (reference != null && !raw)
          reactorReferenceLabel(
            reference,
            s,
            (value) => labels.number(value, 1),
          ),
      ].join('\n'),
    );
  }

  Widget _difference(MachinePresentation labels) {
    final s = labels.strings;
    final difference = overview.temperatureDifference;
    final limit = overview.differenceLimit;
    final excessive =
        difference != null && limit != null && difference.value > limit;
    return EcoSensorCard(
      title: s.reactorProbeDifference,
      icon: Icons.compare_arrows,
      value: difference == null ? null : labels.number(difference.value, 1),
      unit: difference == null ? null : s.unitCelsius,
      status: EcoStatusChip(
        status: difference == null
            ? EcoStatus.unavailable
            : excessive
            ? EcoStatus.warning
            : limit == null
            ? EcoStatus.idle
            : overview.recorded
            ? EcoStatus.stale
            : EcoStatus.live,
        label: difference == null
            ? s.unavailable
            : excessive
            ? s.reactorDifferenceHigh
            : limit == null
            ? s.reactorNoReference
            : s.reactorWithin,
      ),
      detail: [
        if (difference == null)
          s.reactorBothTimes
        else
          labels.clock(difference.at),
        if (limit != null)
          s.labelValue(
            s.reactorMax,
            s.formattedReading(labels.number(limit, 1), s.unitCelsius),
          ),
      ].join('\n'),
    );
  }

  Widget _actuator(ActuatorKind kind, MachinePresentation labels) {
    final s = labels.strings;
    final actuator = overview.actuator(kind);
    String state(ActuatorPosition? position, DateTime? time) {
      final value = position == null
          ? s.unavailable
          : labels.position(position);
      return time == null ? value : s.labelValue(value, labels.clock(time));
    }

    return EcoActuatorCard(
      title: labels.actuator(kind),
      icon: actuatorIcon(kind),
      requested: s.labelValue(
        s.requestedState,
        state(actuator?.commanded, actuator?.commandedAt),
      ),
      confirmed: s.labelValue(
        s.confirmedState,
        state(actuator?.confirmed, actuator?.confirmedAt),
      ),
      statuses: [
        if (actuator?.commanded != null &&
            actuator!.commanded != actuator.confirmed)
          EcoStatusChip(
            status: EcoStatus.waiting,
            label: s.pendingConfirmation,
          ),
      ],
      reasons: [
        for (final demand in actuator?.demands ?? const <ControlDemand>[])
          if (demand.threshold case final threshold?
              when demand.reading?.batchId == overview.batchId &&
                  overview.batchId != null &&
                  demand.reading?.unit != SensorUnit.raw &&
                  (overview.snapshot.source != DataSource.hardware ||
                      demand.reading?.quality != SampleQuality.simulated))
            s.labelValue(
              s.labelValue(
                labels.controlReason(demand.reason),
                s.reactorThreshold,
              ),
              s.formattedReading(
                labels.number(threshold, 1),
                reactorUnit(demand.reading!.unit, s),
              ),
            )
          else
            labels.controlReason(demand.reason),
      ],
    );
  }
}

String _duration(Duration duration, MachinePresentation labels) {
  final s = labels.strings;
  String part(int value, String unit) =>
      s.formattedReading(labels.number(value.toDouble(), 0), unit);
  return [
    if (duration.inHours > 0) part(duration.inHours, s.reactorHours),
    if (duration.inMinutes > 0)
      part(duration.inMinutes.remainder(60), s.reactorMinutes),
    part(duration.inSeconds.remainder(60), s.reactorSeconds),
  ].join(' ');
}

class _Maturity extends StatelessWidget {
  const _Maturity({required this.overview, required this.labels});

  final ReactorOverview overview;
  final MachinePresentation labels;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final simulated = overview.snapshot.source == DataSource.simulated;
    final evidenceLabels = {
      ReadinessCriterion.processingComplete: s.processingComplete,
      ReadinessCriterion.sensorsAvailable: s.sensorsAvailable,
      ReadinessCriterion.temperature: s.temperature,
      ReadinessCriterion.moisture: s.moisture,
      ReadinessCriterion.ammonia: s.ammonia,
      ReadinessCriterion.oxygen: s.oxygen,
      ReadinessCriterion.actuatorsStopped: s.actuatorsStopped,
      ReadinessCriterion.verificationEvidence: s.reactorExternalEvidence,
    };
    return EcoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EcoSectionHeader(title: s.reactorMaturity),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EcoStatusChip(
              status: overview.verified
                  ? EcoStatus.completed
                  : EcoStatus.waiting,
              label: overview.verified
                  ? (simulated ? s.verifiedSimulated : s.processVerified)
                  : s.reactorUnverified,
            ),
          ),
          if (simulated) Text(s.reactorSimEvidence, style: EcoType.caption),
          if (overview.output?.state == OperatingState.blocked)
            Text(s.readinessInterlockActive),
          if (overview.output?.reasonCode case final reason?)
            _EvidenceText(
              title: s.output,
              details: [
                reason == 'readiness_verified' && !overview.verified
                    ? s.reactorUnverified
                    : reason == 'readiness_verified' && !simulated
                    ? s.processVerified
                    : simulationLabel(reason, s),
              ],
            ),
          const Divider(),
          for (final entry in evidenceLabels.entries)
            _criterion(entry.value, overview.evidence(entry.key), s),
          for (final channel in [
            ReactorChannel.firstTemperature,
            ReactorChannel.secondTemperature,
          ])
            _criterion(
              s.labelValue(s.reactorStable, reactorChannelLabel(channel, s)),
              overview.stability(channel),
              s,
            ),
          _criterion(s.reactorAmbient, ReactorEvidence.insufficient, s),
          _criterion(
            s.reactorWeightStability,
            overview.stability(ReactorChannel.weight),
            s,
          ),
          _criterion(
            s.reactorAmmoniaStability,
            overview.stability(ReactorChannel.ammonia),
            s,
          ),
          _criterion(
            overview.snapshot.reactorReferences?.stabilityWindow == null
                ? s.reactorStabilityDuration
                : s.labelValue(
                    s.reactorStabilityDuration,
                    _duration(
                      overview.snapshot.reactorReferences!.stabilityWindow!,
                      labels,
                    ),
                  ),
            overview.durationEvidence,
            s,
          ),
        ],
      ),
    );
  }

  Widget _criterion(
    String title,
    ReactorEvidence evidence,
    EcoLocalizations s,
  ) {
    final (status, text) = switch (evidence) {
      ReactorEvidence.satisfied => (EcoStatus.completed, s.reactorSatisfied),
      ReactorEvidence.unsatisfied => (EcoStatus.warning, s.reactorUnsatisfied),
      ReactorEvidence.insufficient => (
        EcoStatus.unavailable,
        s.reactorInsufficient,
      ),
      ReactorEvidence.notApplicable => (EcoStatus.idle, s.reactorNotApplicable),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: EcoSpace.xxs),
      child: Wrap(
        spacing: EcoSpace.xs,
        runSpacing: EcoSpace.xxs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title),
          EcoStatusChip(status: status, label: text),
        ],
      ),
    );
  }
}

class _EvidenceText extends StatelessWidget {
  const _EvidenceText({required this.title, required this.details});
  final String title;
  final List<String> details;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: EcoType.card),
      for (final line in details) Text(line),
    ],
  );
}
