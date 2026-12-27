import '../../domain/machine_models.dart';
import '../../data/simulation/simulation_engine.dart';

MachineSnapshot archivedSnapshot(Map<String, dynamic> entry, String deviceId) {
  final batch = SimulationArchiveCodec.readBatch(entry['batch']);
  final samples = (entry['samples'] as Map).values
      .map(SimulationArchiveCodec.readSample)
      .toList();
  final events = (entry['events'] as Map).values
      .map(SimulationArchiveCodec.readEvent)
      .toList();
  final alerts = (entry['alerts'] as Map).values
      .map(SimulationArchiveCodec.readAlert)
      .toList();
  final readiness = (entry['readiness'] as Map).map(
    (k, v) => MapEntry(
      ReadinessCriterion.values.byName(k as String),
      CriterionStatus.values.byName(v as String),
    ),
  );
  return MachineSnapshot(
    deviceId: deviceId,
    source: DataSource.simulated,
    observedAt: samples.fold<DateTime>(
      batch.updatedAt,
      (a, b) => b.observedAt.isAfter(a) ? b.observedAt : a,
    ),
    subsystems: {
      Subsystem.reactor: SubsystemState(
        subsystem: Subsystem.reactor,
        state: OperatingState.unavailable,
        updatedAt: batch.updatedAt,
        batchId: batch.id,
      ),
    },
    batches: [batch],
    recentSamples: samples,
    events: events,
    alerts: alerts,
    readiness: readiness,
    capabilities: DeviceCapabilities(
      oxygenInstalled: samples.any((s) => s.kind == SensorKind.oxygen),
    ),
  );
}

class HistoryProjection {
  const HistoryProjection(this.snapshot);
  final MachineSnapshot snapshot;

  List<BatchRecord> search(String query, BatchStage? stage) {
    final needle = query.trim().toLowerCase();
    return snapshot.batches
        .where(
          (b) =>
              (stage == null || b.stage == stage) &&
              b.id.toLowerCase().contains(needle),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<ProcessEvent> events(BatchRecord batch) =>
      snapshot.events.where((e) => e.batchId == batch.id).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  Duration? duration(BatchRecord batch) {
    final list = events(batch)
        .where(
          (e) =>
              e.subsystem == Subsystem.reactor &&
              e.kind == ProcessEventKind.transition,
        )
        .toList();
    final start = list.where((e) => e.reasonCode == 'processing').firstOrNull;
    final end = list
        .where(
          (e) =>
              e.reasonCode == 'processing_complete' &&
              start != null &&
              !e.startedAt.isBefore(start.startedAt),
        )
        .firstOrNull;
    return start == null || end == null
        ? null
        : end.startedAt.difference(start.startedAt);
  }

  double? initialWeight(BatchRecord batch) {
    final samples =
        snapshot.recentSamples
            .where(
              (s) =>
                  s.batchId == batch.id &&
                  s.sensorId == 'reactor-weight' &&
                  s.unit == SensorUnit.grams &&
                  s.value != null &&
                  (snapshot.source != DataSource.hardware ||
                      s.quality == SampleQuality.measured),
            )
            .toList()
          ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
    final start = events(batch)
        .where(
          (e) =>
              e.subsystem == Subsystem.reactor && e.reasonCode == 'processing',
        )
        .firstOrNull;
    if (start == null ||
        samples.isEmpty ||
        samples.first.observedAt != start.startedAt) {
      return null;
    }
    return samples.first.value;
  }

  double? reduction(BatchRecord batch) {
    final initial = initialWeight(batch);
    final output = batch.outputGrams;
    return initial == null || output == null ? null : initial - output;
  }

  MachineSnapshot batchSnapshot(BatchRecord b) => MachineSnapshot(
    deviceId: snapshot.deviceId,
    source: snapshot.source,
    observedAt: snapshot.observedAt,
    subsystems: {
      Subsystem.reactor: SubsystemState(
        subsystem: Subsystem.reactor,
        state: OperatingState.completed,
        updatedAt: b.updatedAt,
        batchId: b.id,
      ),
    },
    batches: [b],
    events: snapshot.events.where((e) => e.batchId == b.id),
    alerts: snapshot.alerts.where((a) => a.batchId == b.id),
    readiness: snapshot.subsystems[Subsystem.reactor]?.batchId == b.id
        ? snapshot.readiness
        : const {},
    recentSamples: snapshot.recentSamples.where(
      (sample) => sample.batchId == b.id,
    ),
    samples: snapshot.samples.where((sample) => sample.batchId == b.id),
    capabilities: snapshot.capabilities,
    reactorReferences: snapshot.reactorReferences,
  );
}
