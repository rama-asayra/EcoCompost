import '../../domain/machine_models.dart';

/// The process view consumes the same device-scoped snapshot as the dashboard.
class ProcessOverview {
  const ProcessOverview(this.snapshot);

  final MachineSnapshot snapshot;

  ProcessStage stage(Subsystem subsystem) => ProcessStage(snapshot, subsystem);

  Iterable<MachineAlert> get machineAlerts => snapshot.alerts.reversed.where(
    (alert) => alert.subsystem == null && alert.resolvedAt == null,
  );

  List<ProcessEvent> get recentEvents => _latest(snapshot.events, 8);
}

class ProcessStage {
  const ProcessStage(this.snapshot, this.subsystem);

  final MachineSnapshot snapshot;
  final Subsystem subsystem;

  SubsystemState? get state => snapshot.subsystems[subsystem];
  String? get batchId => state?.batchId;
  BatchRecord? get batch =>
      snapshot.batches.where((record) => record.id == batchId).firstOrNull;

  SensorSample? sensor(String id) => snapshot.samples
      .where((sample) => sample.sensorId == id && sample.batchId == batchId)
      .firstOrNull;

  Iterable<SubsystemState> get intakeInterlocks sync* {
    if (subsystem != Subsystem.intake ||
        state?.state != OperatingState.blocked ||
        batchId == null) {
      return;
    }
    for (final related in [
      Subsystem.buffer,
      Subsystem.dosing,
      Subsystem.transfer,
    ]) {
      final report = snapshot.subsystems[related];
      if (report != null &&
          report.batchId == batchId &&
          report.state != OperatingState.idle) {
        yield report;
      }
    }
  }

  Set<ControlReason> get environmentalWarnings => {
    if (subsystem == Subsystem.reactor && batchId != null)
      for (final actuator in snapshot.actuators)
        for (final demand in actuator.demands)
          if (demand.reading?.batchId == batchId &&
              const {
                ControlReason.highTemperature,
                ControlReason.highAmmonia,
                ControlReason.lowMoisture,
                ControlReason.lowOxygen,
              }.contains(demand.reason))
            demand.reason,
  };

  Iterable<MachineAlert> get alerts => snapshot.alerts.reversed.where(
    (alert) =>
        alert.subsystem == subsystem &&
        alert.resolvedAt == null &&
        (alert.batchId == null || alert.batchId == batchId),
  );

  List<ProcessEvent> get events => _latest(
    snapshot.events.where(
      (event) => event.subsystem == subsystem && event.batchId == batchId,
    ),
    4,
  );

  ({double actual, double target})? get progress {
    final (actual, target) = switch (subsystem) {
      Subsystem.buffer => (
        sensor('buffer-weight')?.value,
        snapshot.preparationTargetGrams,
      ),
      Subsystem.dosing => (batch?.sawdustGrams, batch?.sawdustTargetGrams),
      _ => (null, null),
    };
    if (actual == null ||
        target == null ||
        !actual.isFinite ||
        !target.isFinite ||
        actual < 0 ||
        target <= 0) {
      return null;
    }
    return (actual: actual, target: target);
  }
}

List<ProcessEvent> _latest(Iterable<ProcessEvent> events, int limit) {
  final ordered = events.indexed.toList()
    ..sort((left, right) {
      final a = left.$2;
      final b = right.$2;
      final time = (b.endedAt ?? b.startedAt).compareTo(
        a.endedAt ?? a.startedAt,
      );
      return time == 0 ? right.$1.compareTo(left.$1) : time;
    });
  return ordered.take(limit).map((entry) => entry.$2).toList();
}
