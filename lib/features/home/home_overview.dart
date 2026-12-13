import '../../domain/machine_models.dart';

enum HomeTelemetry { live, recorded, stale, disconnected, unavailable }

/// A read-only projection of one reported snapshot and its delivery state.
class HomeOverview {
  const HomeOverview(this.snapshot, {required this.held});

  final MachineSnapshot snapshot;
  final bool held;

  HomeTelemetry get telemetry => switch (snapshot.telemetry) {
    TelemetryStatus.disconnected => HomeTelemetry.disconnected,
    TelemetryStatus.stale => HomeTelemetry.stale,
    TelemetryStatus.live when held => HomeTelemetry.recorded,
    TelemetryStatus.live
        when !snapshot.samples.any((sample) => sample.value != null) =>
      HomeTelemetry.unavailable,
    TelemetryStatus.live => HomeTelemetry.live,
  };

  SubsystemState? stage(Subsystem subsystem) => snapshot.subsystems[subsystem];
  SensorSample? sample(String id) =>
      snapshot.samples.where((sample) => sample.sensorId == id).firstOrNull;

  BatchRecord? _ownedBatch(Subsystem subsystem) {
    final id = stage(subsystem)?.batchId;
    return snapshot.batches.where((batch) => batch.id == id).firstOrNull;
  }

  BatchRecord? get buffer => _ownedBatch(Subsystem.buffer);
  BatchRecord? get reactor => _ownedBatch(Subsystem.reactor);

  bool get bufferEmpty =>
      buffer?.stage == BatchStage.collecting &&
      (sample('buffer-weight')?.value ?? buffer?.organicGrams) == 0;

  int get activeBatchCount {
    final bufferBatch = buffer;
    return {
      if (bufferBatch != null &&
          !bufferEmpty &&
          bufferBatch.stage != BatchStage.discharged)
        bufferBatch.id,
      if (reactor case final batch? when batch.stage != BatchStage.discharged)
        batch.id,
    }.length;
  }

  List<SubsystemState> get running => [
    for (final subsystem in Subsystem.values)
      if (stage(subsystem) case final state?
          when state.state == OperatingState.active)
        state,
  ];

  List<SubsystemState> get operations => [
    for (final subsystem in Subsystem.values)
      if (stage(subsystem) case final state?
          when state.state == OperatingState.active ||
              state.state == OperatingState.fault ||
              state.state == OperatingState.blocked ||
              state.state == OperatingState.waiting ||
              (state.state == OperatingState.completed &&
                  (subsystem == Subsystem.reactor ||
                      subsystem == Subsystem.output)))
        state,
  ];

  List<ActuatorState> get activeActuators => snapshot.actuators
      .where(
        (actuator) =>
            actuator.demands.isNotEmpty ||
            actuator.commanded == ActuatorPosition.on ||
            actuator.confirmed == ActuatorPosition.on ||
            pending(actuator),
      )
      .toList();

  bool pending(ActuatorState actuator) =>
      actuator.commanded != null && actuator.commanded != actuator.confirmed;

  OperatingState get machineStatus {
    if (operations.any((state) => state.state == OperatingState.fault)) {
      return OperatingState.fault;
    }
    if (running.isNotEmpty || activeActuators.isNotEmpty) {
      return OperatingState.active;
    }
    if (operations.any((state) => state.state == OperatingState.blocked)) {
      return OperatingState.blocked;
    }
    if (operations.any((state) => state.state == OperatingState.waiting)) {
      return OperatingState.waiting;
    }
    if (operations.any((state) => state.state == OperatingState.completed)) {
      return OperatingState.completed;
    }
    return telemetry == HomeTelemetry.unavailable
        ? OperatingState.unavailable
        : OperatingState.idle;
  }

  List<MachineAlert> get openAlerts => snapshot.alerts.reversed
      .where(
        (alert) =>
            alert.resolvedAt == null &&
            alert.severity != AlertSeverity.information,
      )
      .toList();

  Set<ControlReason> get environmentalWarnings => {
    for (final actuator in snapshot.actuators)
      for (final demand in actuator.demands)
        if (demand.reading != null && demand.threshold != null) demand.reason,
  };

  Iterable<ProcessEvent> get recentActions => snapshot.events.reversed
      .where((event) => event.kind == ProcessEventKind.automaticAction)
      .take(3);
}
