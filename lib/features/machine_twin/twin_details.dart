import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/tokens.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import 'twin_state.dart';

enum TwinDestination { process, reactor }

String twinLabel(TwinComponent part, MachinePresentation labels) =>
    switch (part) {
      TwinComponent.intake => labels.strings.twinIntake,
      TwinComponent.conveyor => labels.strings.conveyor,
      TwinComponent.reactor => labels.strings.reactor,
      TwinComponent.heating ||
      TwinComponent.sprayer ||
      TwinComponent.fan => labels.actuator(part.actuator!),
      _ => labels.subsystem(part.subsystem),
    };

Future<TwinDestination?> showTwinDetails(
  BuildContext context,
  SimulationController controller,
  TwinComponent part,
) => EcoDetailSheet.show<TwinDestination>(
  context,
  (context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => TwinDetails(
      state: TwinState(controller.snapshot, held: controller.isHeld),
      part: part,
    ),
  ),
);

class TwinDetails extends StatelessWidget {
  const TwinDetails({super.key, required this.state, required this.part});
  final TwinState state;
  final TwinComponent part;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final stage = state.stage(part);
    final batch = state.batch(part);
    final actuator = state.actuator(part);
    final ancillary =
        part == TwinComponent.heating ||
        part == TwinComponent.sprayer ||
        part == TwinComponent.fan;
    final destination = part.subsystem == Subsystem.reactor
        ? TwinDestination.reactor
        : TwinDestination.process;
    final confirmed = actuator?.confirmed;
    final status = ancillary
        ? EcoStatusChip(
            status: confirmed == null
                ? EcoStatus.unavailable
                : confirmed == ActuatorPosition.on
                ? EcoStatus.on
                : EcoStatus.off,
            label: s.labelValue(s.confirmedState, labels.position(confirmed)),
          )
        : stage == null
        ? EcoStatusChip(status: EcoStatus.unavailable, label: s.unavailable)
        : EcoStatusChip(
            status: operatingStatus(stage.state),
            label: simulationLabel(stage.reasonCode ?? '', s),
          );
    final fields = <(String, String)>[
      if (stage?.batchId case final id?) (s.batch, labels.batchId(id)),
      if (state.snapshot.classification case final classification?
          when part == TwinComponent.intake)
        (
          s.latestClassification,
          classification == WasteClassification.organic
              ? s.organic
              : s.nonOrganic,
        ),
      if (part == TwinComponent.conveyor)
        (
          s.conveyor,
          switch (state.snapshot.conveyor) {
            ConveyorDirection.forward => s.forward,
            ConveyorDirection.reverse => s.reverse,
            ConveyorDirection.stopped => s.stopped,
          },
        ),
      if (part == TwinComponent.buffer) ...[
        (s.bufferWeight, _reading(state.sensor('buffer-weight'), labels)),
        if (state.snapshot.bufferCapacityGrams case final capacity?)
          (s.capacity, labels.grams(capacity)),
        if (state.bufferFill case final fill?)
          (s.twinFill, NumberFormat.percentPattern(s.localeName).format(fill)),
      ],
      if (part == TwinComponent.dosing) ...[
        if (batch?.sawdustTargetGrams case final target?)
          (s.targetSawdust, labels.grams(target)),
        if (batch?.sawdustGrams case final actual?)
          (s.actualSawdust, labels.grams(actual)),
      ],
      if (part == TwinComponent.reactor ||
          part == TwinComponent.fan ||
          part == TwinComponent.heating) ...[
        (s.temperatureProbe1, _reading(state.sensor('temperature-1'), labels)),
        (s.temperatureProbe2, _reading(state.sensor('temperature-2'), labels)),
      ],
      if (part == TwinComponent.reactor || part == TwinComponent.sprayer)
        (s.moisture, _reading(state.sensor('moisture'), labels)),
      if (part == TwinComponent.reactor || part == TwinComponent.fan)
        (s.ammoniaSymbol, _reading(state.sensor('ammonia'), labels)),
      if (part == TwinComponent.reactor) ...[
        (s.reactorWeight, _reading(state.sensor('reactor-weight'), labels)),
        if (!state.snapshot.capabilities.oxygenInstalled)
          (s.oxygenSymbol, s.notInstalled)
        else
          (
            s.oxygenSymbol,
            _reading(
              state.sensor('oxygen'),
              labels,
              missing: s.unavailableInstalled,
            ),
          ),
      ],
      if (batch != null &&
          (part == TwinComponent.reactor || part == TwinComponent.output))
        (s.maturity, labels.maturity(batch)),
      if (batch?.outputGrams case final weight?
          when part == TwinComponent.output)
        (s.outputWeight, labels.grams(weight)),
      if (ancillary &&
          (stage?.state == OperatingState.fault ||
              stage?.state == OperatingState.blocked))
        (s.homeMachineStatus, simulationLabel(stage?.reasonCode ?? '', s)),
      (
        s.twinDataSource,
        state.snapshot.source == DataSource.simulated
            ? s.simulationOnly
            : s.measuredReading,
      ),
      (s.lastReading, labels.clock(state.snapshot.observedAt)),
    ];

    return EcoDetailSheet(
      title: twinLabel(part, labels),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xs,
            children: [
              status,
              if (!state.live)
                EcoStatusChip(
                  status: EcoStatus.stale,
                  label: switch (state.snapshot.telemetry) {
                    TelemetryStatus.disconnected =>
                      state.snapshot.source == DataSource.simulated
                          ? s.simulatedOffline
                          : s.deviceDisconnected,
                    TelemetryStatus.stale => s.staleTelemetry,
                    TelemetryStatus.live =>
                      state.held ? s.twinRecorded : s.homeNoTelemetry,
                  },
                ),
            ],
          ),
          const SizedBox(height: EcoSpace.sm),
          if (actuator != null) ...[
            if (part == TwinComponent.reactor)
              Text(s.mixer, style: EcoType.section),
            _field(s.requestedState, labels.position(actuator.commanded)),
            if (!ancillary)
              _field(s.confirmedState, labels.position(actuator.confirmed)),
            if (state.pending(part))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: EcoStatusChip(
                  status: EcoStatus.waiting,
                  label: s.pendingConfirmation,
                ),
              ),
            for (final demand in actuator.demands)
              _field(
                labels.controlReason(demand.reason),
                demand.reading == null
                    ? null
                    : [
                        _reading(demand.reading, labels),
                        if (demand.threshold case final threshold?)
                          s.labelValue(s.limit, labels.number(threshold, 1)),
                      ].join(' · '),
              ),
            const Divider(),
          ],
          for (final (label, value) in fields) _field(label, value),
          const SizedBox(height: EcoSpace.md),
          EcoSecondaryButton(
            label: destination == TwinDestination.reactor
                ? s.twinOpenReactor
                : s.twinOpenProcess,
            onPressed: () => Navigator.pop(context, destination),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: EcoSpace.xxs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: EcoType.caption),
        if (value != null) Text(value, style: EcoType.body),
      ],
    ),
  );
}

String _reading(
  SensorSample? sample,
  MachinePresentation labels, {
  String? missing,
}) {
  final value = sample?.value;
  final s = labels.strings;
  if (value == null) return missing ?? s.unavailable;
  final unit = switch (sample!.unit) {
    SensorUnit.celsius => s.unitCelsius,
    SensorUnit.percent => s.unitPercent,
    SensorUnit.partsPerMillion => s.unitPpm,
    SensorUnit.grams => s.unitGrams,
    SensorUnit.ph => s.unitPh,
    SensorUnit.raw => s.reactorRawUnit,
  };
  return s.formattedReading(labels.number(value, 1), unit);
}
