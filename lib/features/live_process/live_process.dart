import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import '../home/home_dashboard.dart';
import '../home/home_overview.dart';
import 'process_overview.dart';

class LiveProcess extends StatelessWidget {
  const LiveProcess({
    super.key,
    required this.overview,
    required this.onOpenStage,
  });

  final ProcessOverview overview;
  final ValueChanged<Subsystem> onOpenStage;

  @override
  Widget build(BuildContext context) {
    final labels = MachinePresentation(EcoLocalizations.of(context));
    final s = labels.strings;
    final recentEvents = overview.recentEvents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EcoSectionHeader(title: s.homeHomeShortcut),
        EcoGrid(
          maxColumns: 2,
          children: [
            for (final (subsystem, title) in [
              (Subsystem.buffer, s.bufferBatch),
              (Subsystem.reactor, s.reactorBatch2),
            ])
              EcoBatchCard(
                title: title,
                identifier: labels.batchId(overview.stage(subsystem).batchId),
                status: _stateChip(overview.stage(subsystem), s),
                detail: _reason(overview.stage(subsystem), s),
              ),
          ],
        ),
        for (final alert in overview.machineAlerts) _alert(alert, labels),
        const SizedBox(height: EcoSpace.sm),
        EcoSectionHeader(title: s.processStages),
        for (final subsystem in Subsystem.values)
          _StageCard(
            key: ValueKey(subsystem),
            stage: overview.stage(subsystem),
            labels: labels,
            onPressed: () => onOpenStage(subsystem),
          ),
        const SizedBox(height: EcoSpace.md),
        EcoSectionHeader(title: s.processRecentEvents),
        if (recentEvents.isEmpty)
          EcoEmptyState(title: s.processNoEvents)
        else
          EcoCard(
            child: _Events(
              events: recentEvents,
              labels: labels,
              source: overview.snapshot.source,
            ),
          ),
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    super.key,
    required this.stage,
    required this.labels,
    required this.onPressed,
  });
  final ProcessStage stage;
  final MachinePresentation labels;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final progress = stage.progress;
    return EcoCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onPressed,
        leading: Icon(subsystemIcon(stage.subsystem), color: EcoColors.forest),
        title: Text(labels.subsystem(stage.subsystem), style: EcoType.card),
        trailing: const Icon(Icons.expand_more),
        subtitle: Padding(
          padding: const EdgeInsets.only(
            top: EcoSpace.xxs,
            bottom: EcoSpace.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: EcoSpace.xs,
                runSpacing: EcoSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _stateChip(stage, s),
                  if (stage.batchId case final id?)
                    Text(labels.batchId(id), style: EcoType.caption),
                ],
              ),
              if (_reason(stage, s) case final reason?) Text(reason),
              if (progress != null)
                Text(
                  s.labelValue(
                    s.processReportedWeight,
                    _weights(progress, labels),
                  ),
                  style: EcoType.caption,
                ),
              if (stage.state case final state?)
                Text(
                  s.labelValue(s.updated, labels.clock(state.updatedAt)),
                  style: EcoType.caption,
                ),
              for (final alert in stage.alerts)
                if (alert.code != stage.state?.reasonCode)
                  Text(_reasonLabel(alert.code, stage.snapshot.source, s)),
              for (final reason in stage.environmentalWarnings)
                EcoStatusChip(
                  status: EcoStatus.warning,
                  label: labels.controlReason(reason),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProcessStageDetails extends StatelessWidget {
  const ProcessStageDetails({
    super.key,
    required this.stage,
    required this.held,
    this.onOpenReactor,
  });
  final ProcessStage stage;
  final bool held;
  final VoidCallback? onOpenReactor;

  @override
  Widget build(BuildContext context) {
    final labels = MachinePresentation(EcoLocalizations.of(context));
    final s = labels.strings;
    final snapshot = stage.snapshot;
    final progress = stage.progress;
    final record = stage.batch;
    final events = stage.events;
    final rows = switch (stage.subsystem) {
      Subsystem.intake => [
        (
          s.conveyor,
          stage.state == null
              ? s.unavailable
              : switch (snapshot.reportedConveyor) {
                  ConveyorDirection.forward => s.forward,
                  ConveyorDirection.reverse => s.reverse,
                  ConveyorDirection.stopped => s.stopped,
                  null => s.unavailable,
                },
        ),
        (
          s.latestClassification,
          stage.state == null
              ? s.unavailable
              : switch (snapshot.classification) {
                  WasteClassification.organic => s.organic,
                  WasteClassification.nonOrganic => s.nonOrganic,
                  null => s.unavailable,
                },
        ),
      ],
      Subsystem.cuttingPress => [(s.processPressEvidence, s.unavailable)],
      Subsystem.buffer => [
        (s.capacity, labels.grams(snapshot.bufferCapacityGrams)),
        (s.homeCollectionTarget, labels.grams(snapshot.preparationTargetGrams)),
      ],
      Subsystem.dosing => [
        (s.stableOrganicWeight, labels.grams(record?.organicGrams)),
        (s.targetSawdust, labels.grams(record?.sawdustTargetGrams)),
        (s.actualSawdust, labels.grams(record?.sawdustGrams)),
        (s.processFeederEvidence, s.unavailable),
      ],
      Subsystem.transfer => [(s.processGateEvidence, s.unavailable)],
      Subsystem.reactor || Subsystem.output => [
        (
          s.maturity,
          record == null
              ? s.unavailable
              : record.maturity == MaturityStatus.unverified
              ? s.unverified
              : snapshot.source == DataSource.simulated
              ? s.verifiedSimulated
              : s.processVerified,
        ),
        if (stage.subsystem == Subsystem.output)
          (s.outputWeight, labels.grams(record?.outputGrams)),
      ],
    };

    return EcoDetailSheet(
      title: labels.subsystem(stage.subsystem),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xs,
            children: [
              _stateChip(stage, s),
              telemetryChip(HomeOverview(snapshot, held: held), s),
            ],
          ),
          if (_reason(stage, s) case final reason?)
            _Field(s.homeMachineStatus, reason),
          for (final report in stage.intakeInterlocks)
            _Field(
              labels.subsystem(report.subsystem),
              report.reasonCode == null
                  ? _stateChip(
                      ProcessStage(snapshot, report.subsystem),
                      s,
                    ).label
                  : _reasonLabel(report.reasonCode!, snapshot.source, s),
            ),
          _Field(s.batch, labels.batchId(stage.batchId)),
          _Field(
            s.updated,
            stage.state == null
                ? s.unavailable
                : labels.clock(stage.state!.updatedAt),
          ),
          _Field(s.processTelemetry, labels.clock(snapshot.observedAt)),
          _Field(
            s.twinDataSource,
            snapshot.source == DataSource.simulated
                ? s.simulationOnly
                : s.measuredReading,
          ),
          for (final (label, value) in rows) _Field(label, value),
          if (progress != null)
            EcoProgressCard(
              title: stage.subsystem == Subsystem.buffer
                  ? s.homeCollectionTarget
                  : s.sawdustDosing,
              value: (progress.actual / progress.target).clamp(0.0, 1.0),
              valueLabel: NumberFormat.percentPattern(
                s.localeName,
              ).format(progress.actual / progress.target),
              detail: _weights(progress, labels),
            ),
          for (final (id, name) in _sensorLabels(stage.subsystem, s))
            if (id == 'oxygen' && !snapshot.capabilities.oxygenInstalled)
              _Field(name, s.notInstalled)
            else
              _SensorField(
                sample: stage.sensor(id),
                title: name,
                labels: labels,
              ),
          if (stage.subsystem == Subsystem.reactor) ...[
            const SizedBox(height: EcoSpace.sm),
            EcoSectionHeader(title: s.processEquipment),
            for (final kind in ActuatorKind.values)
              _ActuatorEvidence(
                kind: kind,
                actuator: snapshot.actuators
                    .where((state) => state.kind == kind)
                    .firstOrNull,
                labels: labels,
                stage: stage,
              ),
          ],
          for (final alert in stage.alerts) _alert(alert, labels),
          const SizedBox(height: EcoSpace.sm),
          EcoSectionHeader(title: s.processRecentEvents),
          if (onOpenReactor case final open?)
            EcoSecondaryButton(label: s.twinOpenReactor, onPressed: open),
          if (events.isEmpty)
            EcoEmptyState(title: s.processNoEvents)
          else
            _Events(events: events, labels: labels, source: snapshot.source),
        ],
      ),
    );
  }
}

Iterable<(String, String)> _sensorLabels(
  Subsystem subsystem,
  EcoLocalizations s,
) => switch (subsystem) {
  Subsystem.buffer => [('buffer-weight', s.bufferWeight)],
  Subsystem.reactor => [
    ('temperature-1', s.temperatureProbe1),
    ('temperature-2', s.temperatureProbe2),
    ('moisture', s.moisture),
    ('ammonia', s.ammoniaSymbol),
    ('oxygen', s.oxygenSymbol),
    ('reactor-weight', s.reactorWeight),
  ],
  _ => const [],
};

String _weights(
  ({double actual, double target}) progress,
  MachinePresentation labels,
) => '${labels.grams(progress.actual)} / ${labels.grams(progress.target)}';

EcoStatusChip _stateChip(ProcessStage stage, EcoLocalizations s) {
  final state = stage.state?.state ?? OperatingState.unavailable;
  return EcoStatusChip(
    status: operatingStatus(state),
    label: switch (state) {
      OperatingState.active => s.active,
      OperatingState.completed => s.completedStatus,
      OperatingState.waiting => s.waitingStatus,
      OperatingState.blocked => s.processBlocked,
      OperatingState.fault => s.faultStatus,
      OperatingState.unavailable => s.unavailable,
      OperatingState.idle => s.idle,
    },
  );
}

String? _reason(ProcessStage stage, EcoLocalizations s) {
  final code = stage.state?.reasonCode;
  return code == null || code == 'idle'
      ? null
      : _reasonLabel(code, stage.snapshot.source, s);
}

String _reasonLabel(String code, DataSource source, EcoLocalizations s) =>
    switch (code) {
      'conveying' when source == DataSource.hardware => s.processConveying,
      'readiness_verified' when source == DataSource.hardware =>
        s.processVerified,
      _ => simulationLabel(code, s),
    };

Widget _alert(MachineAlert alert, MachinePresentation labels) => EcoAlertCard(
  title: simulationLabel(alert.code, labels.strings),
  message: alert.batchId == null ? null : labels.batchId(alert.batchId),
  timestamp: labels.clock(alert.raisedAt),
  status: EcoStatusChip(
    status: switch (alert.severity) {
      AlertSeverity.critical => EcoStatus.fault,
      AlertSeverity.warning => EcoStatus.warning,
      AlertSeverity.information => EcoStatus.idle,
    },
    label: switch (alert.severity) {
      AlertSeverity.critical => labels.strings.faultStatus,
      AlertSeverity.warning => labels.strings.warningStatus,
      AlertSeverity.information => labels.strings.notifications,
    },
  ),
);

class _SensorField extends StatelessWidget {
  const _SensorField({
    required this.sample,
    required this.title,
    required this.labels,
  });
  final SensorSample? sample;
  final String title;
  final MachinePresentation labels;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final reading = sample;
    if (reading == null) return _Field(title, s.unavailable);
    final source = switch (reading.quality) {
      SampleQuality.simulated => s.simulatedReading,
      SampleQuality.measured => s.measuredReading,
      SampleQuality.unavailable => s.unavailable,
    };
    return _Field(
      title,
      reading.value == null
          ? source
          : s.labelValue(_reading(reading, labels), source),
      caption: labels.clock(reading.observedAt),
    );
  }
}

String _reading(SensorSample sample, MachinePresentation labels) {
  final value = sample.value;
  final s = labels.strings;
  if (value == null) return s.unavailable;
  return s.formattedReading(labels.number(value, 1), switch (sample.unit) {
    SensorUnit.celsius => s.unitCelsius,
    SensorUnit.percent => s.unitPercent,
    SensorUnit.partsPerMillion => s.unitPpm,
    SensorUnit.grams => s.unitGrams,
    SensorUnit.ph => s.unitPh,
    SensorUnit.raw => s.reactorRawUnit,
  });
}

class _ActuatorEvidence extends StatelessWidget {
  const _ActuatorEvidence({
    required this.kind,
    required this.actuator,
    required this.labels,
    required this.stage,
  });
  final ActuatorKind kind;
  final ActuatorState? actuator;
  final MachinePresentation labels;
  final ProcessStage stage;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final report = actuator;
    String evidence(ActuatorPosition? position, DateTime? time) {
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
        evidence(report?.commanded, report?.commandedAt),
      ),
      confirmed: s.labelValue(
        s.confirmedState,
        evidence(report?.confirmed, report?.confirmedAt),
      ),
      statuses: [
        if (report?.commanded != null && report!.commanded != report.confirmed)
          EcoStatusChip(
            status: EcoStatus.waiting,
            label: s.pendingConfirmation,
          ),
      ],
      reasons: [
        for (final demand in report?.demands ?? const <ControlDemand>[])
          if (demand.reading case final trigger?
              when trigger.batchId == stage.batchId)
            s.labelValue(
              labels.controlReason(demand.reason),
              _reading(trigger, labels),
            )
          else
            labels.controlReason(demand.reason),
      ],
    );
  }
}

class _Events extends StatelessWidget {
  const _Events({
    required this.events,
    required this.labels,
    required this.source,
  });
  final List<ProcessEvent> events;
  final DataSource source;
  final MachinePresentation labels;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, event) in events.indexed) ...[
          if (index > 0) const Divider(),
          _Field(
            s.labelValue(
              labels.subsystem(event.subsystem),
              switch (event.kind) {
                ProcessEventKind.transition => s.processTransition,
                ProcessEventKind.automaticAction => s.processAutomatic,
                ProcessEventKind.discharge => s.discharged,
                ProcessEventKind.fault => s.faultStatus,
                ProcessEventKind.command => s.controlMaintenance,
              },
            ),
            [
              if (event.batchId case final id?) labels.batchId(id),
              if (event.reasonCode case final code?)
                _reasonLabel(code, source, s),
              if (event.actuator case final actuator?)
                labels.actuator(actuator.kind),
              if (event.result case final result?) commandLabel(result, s),
              if (event.outputGrams case final weight?) labels.grams(weight),
            ].join(' · '),
            caption: labels.clock(event.endedAt ?? event.startedAt),
          ),
        ],
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.title, this.value, {this.caption});
  final String title, value;
  final String? caption;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: EcoSpace.xxs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: EcoType.caption),
        Text(value),
        if (caption case final text?) Text(text, style: EcoType.caption),
      ],
    ),
  );
}
