import '../../domain/machine_models.dart';

enum TwinComponent {
  intake(Subsystem.intake),
  conveyor(Subsystem.intake),
  press(Subsystem.cuttingPress),
  buffer(Subsystem.buffer),
  dosing(Subsystem.dosing),
  transfer(Subsystem.transfer),
  reactor(Subsystem.reactor, ActuatorKind.mixer),
  heating(Subsystem.reactor, ActuatorKind.heater),
  sprayer(Subsystem.reactor, ActuatorKind.waterPump),
  fan(Subsystem.reactor, ActuatorKind.ventilationFan),
  output(Subsystem.output);

  const TwinComponent(this.subsystem, [this.actuator]);
  final Subsystem subsystem;
  final ActuatorKind? actuator;
}

/// Read-only view of the selected device's reported data.
class TwinState {
  const TwinState(this.snapshot, {required this.held});

  final MachineSnapshot snapshot;
  final bool held;

  bool get live =>
      !held &&
      snapshot.telemetry == TelemetryStatus.live &&
      snapshot.samples.any((sample) => sample.value != null);

  ConveyorDirection get conveyor =>
      live ? snapshot.conveyor : ConveyorDirection.stopped;

  SubsystemState? stage(TwinComponent part) =>
      snapshot.subsystems[part.subsystem];

  SensorSample? sensor(String id) =>
      snapshot.samples.where((sample) => sample.sensorId == id).firstOrNull;

  BatchRecord? batch(TwinComponent part) => snapshot.batches
      .where((batch) => batch.id == stage(part)?.batchId)
      .firstOrNull;

  ActuatorState? actuator(TwinComponent part) => part.actuator == null
      ? null
      : snapshot.actuators
            .where((actuator) => actuator.kind == part.actuator)
            .firstOrNull;

  bool pending(TwinComponent part) {
    final state = actuator(part);
    return state?.commanded != null && state!.commanded != state.confirmed;
  }

  bool confirmedOn(TwinComponent part) =>
      actuator(part)?.confirmed == ActuatorPosition.on;

  bool moving(TwinComponent part) {
    if (!live) return false;
    return switch (part) {
      TwinComponent.conveyor => conveyor != ConveyorDirection.stopped,
      TwinComponent.press =>
        _active(part, 'cutting') || _active(part, 'pressing'),
      TwinComponent.dosing => _active(part, 'dispensing'),
      TwinComponent.reactor ||
      TwinComponent.heating ||
      TwinComponent.sprayer ||
      TwinComponent.fan => confirmedOn(part),
      _ => false,
    };
  }

  bool _active(TwinComponent part, String reason) =>
      stage(part)?.state == OperatingState.active &&
      stage(part)?.reasonCode == reason;

  double? get bufferFill {
    final weight = sensor('buffer-weight')?.value;
    final capacity = snapshot.bufferCapacityGrams;
    if (weight == null || capacity == null || capacity <= 0) return null;
    return (weight / capacity).clamp(0.0, 1.0);
  }

  /// Material pulses require a matching completed stage and evidence from the
  /// current packet. A request or an old completed event cannot start motion.
  ProcessEvent? confirmation(TwinComponent part) {
    if (!live ||
        (part != TwinComponent.transfer && part != TwinComponent.output)) {
      return null;
    }
    final state = stage(part);
    final transfer = part == TwinComponent.transfer;
    final code = transfer ? 'transfer_confirmed' : 'discharged';
    if (state?.state != OperatingState.completed ||
        state?.reasonCode != code ||
        state?.batchId == null) {
      return null;
    }
    return snapshot.events.reversed
        .where(
          (event) =>
              event.subsystem == part.subsystem &&
              event.kind ==
                  (transfer
                      ? ProcessEventKind.transition
                      : ProcessEventKind.discharge) &&
              event.batchId == state!.batchId &&
              event.reasonCode == code &&
              (event.endedAt ?? event.startedAt) == snapshot.observedAt,
        )
        .firstOrNull;
  }
}
