import 'package:ecocompost/domain/machine_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final time = DateTime.utc(2026, 12, 10);

  test('snapshot retains distinct concurrent batch identities', () {
    final states = {
      Subsystem.buffer: SubsystemState(
        subsystem: Subsystem.buffer,
        state: OperatingState.active,
        updatedAt: time,
        batchId: '002',
      ),
      Subsystem.reactor: SubsystemState(
        subsystem: Subsystem.reactor,
        state: OperatingState.active,
        updatedAt: time,
        batchId: '001',
      ),
    };
    final batches = [
      BatchRecord(
        id: '001',
        stage: BatchStage.processing,
        createdAt: time,
        updatedAt: time,
      ),
      BatchRecord(
        id: '002',
        stage: BatchStage.collecting,
        createdAt: time,
        updatedAt: time,
      ),
    ];
    final snapshot = MachineSnapshot(
      deviceId: 'demo',
      source: DataSource.simulated,
      observedAt: time,
      subsystems: states,
      batches: batches,
    );
    states.clear();
    batches.clear();

    expect(snapshot.subsystems[Subsystem.reactor]?.batchId, '001');
    expect(snapshot.subsystems[Subsystem.buffer]?.batchId, '002');
    expect(snapshot.batches.map((batch) => batch.id), ['001', '002']);
    expect(snapshot.batches.clear, throwsUnsupportedError);
  });

  test('processing completion and actuator commands preserve uncertainty', () {
    final batch = BatchRecord(
      id: '001',
      stage: BatchStage.processed,
      createdAt: time,
      updatedAt: time,
    );
    final actuator = ActuatorState(
      kind: ActuatorKind.mixer,
      commanded: ActuatorPosition.on,
      commandedAt: time,
    );
    final sample = SensorSample(
      sensorId: 'reactor-temperature-1',
      kind: SensorKind.temperature,
      unit: SensorUnit.celsius,
      observedAt: time,
      quality: SampleQuality.unavailable,
    );

    expect(batch.maturity, MaturityStatus.unverified);
    expect(actuator.confirmed, isNull);
    expect(sample.value, isNull);
  });
}
