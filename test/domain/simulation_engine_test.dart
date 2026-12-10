import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:flutter_test/flutter_test.dart';

void advance(SimulationEngine engine, int steps) {
  for (var i = 0; i < steps; i++) {
    engine.advance();
  }
}

String? reason(SimulationEngine engine, Subsystem subsystem) =>
    engine.snapshot.subsystems[subsystem]!.reasonCode;

BatchRecord batch(SimulationEngine engine, String id) =>
    engine.snapshot.batches.singleWhere((batch) => batch.id == id);

void main() {
  test(
    'intake and press transition independently of reactor and buffer batches',
    () {
      final engine = SimulationEngine();
      engine.advance();
      expect(reason(engine, Subsystem.intake), 'capturing');
      expect(engine.snapshot.conveyor, ConveyorDirection.stopped);
      expect(reason(engine, Subsystem.reactor), 'processing');
      engine.advance();
      expect(engine.snapshot.conveyor, ConveyorDirection.forward);
      advance(engine, 2);
      expect(reason(engine, Subsystem.cuttingPress), 'cutting');
      expect(batch(engine, '002').organicGrams, 0);
      advance(engine, 2);
      expect(batch(engine, '002').organicGrams, 200);
      expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, '001');
      expect(engine.snapshot.subsystems[Subsystem.buffer]!.batchId, '002');
    },
  );

  test('non-organic rejection never sends material to the press', () {
    final engine = SimulationEngine(scenario: SimulationScenario.rejection);
    advance(engine, 2);
    expect(engine.snapshot.conveyor, ConveyorDirection.reverse);
    engine.advance();
    expect(reason(engine, Subsystem.intake), 'rejected');
    expect(reason(engine, Subsystem.cuttingPress), 'idle');
    expect(batch(engine, '002').organicGrams, 0);
  });

  test(
    'capacity and stable-weight lock precede dosing; reactor blocks transfer',
    () {
      final engine = SimulationEngine(
        scenario: SimulationScenario.capacity,
        parameters: const SimulationParameters(sawdustRatio: .25),
      );
      while (reason(engine, Subsystem.buffer) != 'capacity_reached' &&
          engine.step < 40) {
        engine.advance();
      }
      expect(reason(engine, Subsystem.buffer), 'capacity_reached');
      expect(reason(engine, Subsystem.intake), 'intake_blocked');
      expect(batch(engine, '002').organicGrams, 800);
      expect(batch(engine, '002').sawdustTargetGrams, isNull);
      engine.advance();
      expect(batch(engine, '002').sawdustTargetGrams, isNull);
      engine.advance();
      expect(reason(engine, Subsystem.buffer), 'weight_frozen');
      expect(batch(engine, '002').sawdustTargetGrams, 200);
      expect(batch(engine, '002').sawdustGrams, 50);
      advance(engine, 6);
      expect(batch(engine, '002').sawdustGrams, 200);
      expect(batch(engine, '002').organicGrams, 800);
      expect(reason(engine, Subsystem.transfer), 'reactor_occupied');
      expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, '001');
    },
  );

  test(
    'dosing timeout preserves partial weight and blocks transfer until retry',
    () {
      final engine = SimulationEngine(
        scenario: SimulationScenario.dosingFailure,
      );
      advance(engine, 40);
      expect(reason(engine, Subsystem.dosing), 'dosing_timeout');
      expect(batch(engine, '002').sawdustGrams, 60);
      expect(reason(engine, Subsystem.transfer), 'idle');
      expect(engine.retryPreparation(), isTrue);
      advance(engine, 3);
      expect(batch(engine, '002').sawdustGrams, 120);
      expect(reason(engine, Subsystem.transfer), 'reactor_occupied');
    },
  );

  test('successful transfer assigns a batch only on confirmation', () {
    final engine = SimulationEngine(scenario: SimulationScenario.transfer);
    while (reason(engine, Subsystem.transfer) != 'transferring' &&
        engine.step < 40) {
      engine.advance();
    }
    expect(reason(engine, Subsystem.transfer), 'transferring');
    expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, isNull);
    expect(reason(engine, Subsystem.intake), 'intake_blocked');
    expect(batch(engine, '002').stage, BatchStage.transferring);
    advance(engine, 2);
    expect(reason(engine, Subsystem.transfer), 'transfer_confirmed');
    expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, '002');
    expect(engine.snapshot.subsystems[Subsystem.buffer]!.batchId, '003');
  });

  test(
    'unconfirmed transfer retains ownership and supports a safe simulated retry',
    () {
      final engine = SimulationEngine(
        scenario: SimulationScenario.transferFailure,
      );
      advance(engine, 38);
      expect(reason(engine, Subsystem.transfer), 'transfer_failed');
      expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, isNull);
      expect(engine.snapshot.subsystems[Subsystem.buffer]!.batchId, '002');
      expect(engine.retryPreparation(), isTrue);
      advance(engine, 3);
      expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, '002');
      expect(engine.snapshot.alerts.single.resolvedAt, isNotNull);
    },
  );

  test('faulted, stale and disconnected telemetry remain distinguishable', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.sensorUnavailable,
    );
    final moisture = engine.snapshot.samples.singleWhere(
      (s) => s.sensorId == 'moisture',
    );
    expect(moisture.quality, SampleQuality.unavailable);
    expect(moisture.value, isNull);
    expect(engine.snapshot.alerts.single.code, 'sensor_unavailable');

    final stale = SimulationEngine(scenario: SimulationScenario.staleTelemetry);
    advance(stale, 2);
    final last = stale.snapshot.observedAt;
    advance(stale, 2);
    expect(stale.snapshot.telemetry, TelemetryStatus.live);
    stale.advance();
    expect(stale.snapshot.observedAt, last);
    expect(stale.snapshot.telemetry, TelemetryStatus.stale);
    expect(stale.history.last.observedAt, last);

    final disconnected = SimulationEngine(
      scenario: SimulationScenario.disconnected,
    );
    advance(disconnected, 3);
    expect(disconnected.snapshot.telemetry, TelemetryStatus.disconnected);
  });

  for (final (scenario, actuator) in [
    (SimulationScenario.normal, ActuatorKind.heater),
    (SimulationScenario.normal, ActuatorKind.mixer),
    (SimulationScenario.highTemperature, ActuatorKind.ventilationFan),
    (SimulationScenario.lowMoisture, ActuatorKind.waterPump),
    (SimulationScenario.lowOxygen, ActuatorKind.ventilationFan),
    (SimulationScenario.highAmmonia, ActuatorKind.ventilationFan),
  ]) {
    test('${scenario.name} requests and confirms ${actuator.name}', () {
      final engine = SimulationEngine(
        scenario: scenario,
        capabilities: DeviceCapabilities(
          oxygenInstalled: scenario == SimulationScenario.lowOxygen,
        ),
      );
      final requested = engine.snapshot.actuators.singleWhere(
        (state) => state.kind == actuator,
      );
      expect(requested.commanded, ActuatorPosition.on);
      expect(requested.confirmed, isNull);
      engine.advance();
      final event = engine.snapshot.events.singleWhere(
        (event) => event.actuator?.kind == actuator,
      );
      expect(event.actuator!.confirmed, ActuatorPosition.on);
      if (actuator == ActuatorKind.mixer) {
        expect(event.trigger, isNull);
        expect(
          event.actuator!.demands.single.reason,
          ControlReason.periodicMixing,
        );
      } else {
        expect(event.trigger!.observedAt, requested.commandedAt);
        expect(event.threshold, isNotNull);
      }
      expect(event.result, CommandStatus.executed);
      expect(event.endedAt!.isAfter(event.startedAt), isTrue);
    });
  }

  test('processing completion never verifies maturity or opens the output', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.unverifiedMaturity,
    );
    advance(engine, 80);
    expect(batch(engine, '001').stage, BatchStage.processed);
    expect(batch(engine, '001').maturity, MaturityStatus.unverified);
    expect(reason(engine, Subsystem.output), 'maturity_unverified');
    expect(
      engine.events.any((event) => event.kind == ProcessEventKind.discharge),
      isFalse,
    );
  });

  test(
    'verified fixture discharges with evidence before freeing the reactor',
    () {
      final engine = SimulationEngine(
        scenario: SimulationScenario.verifiedDischarge,
      );
      advance(engine, 36);
      expect(batch(engine, '001').stage, BatchStage.processed);
      expect(batch(engine, '001').outputGrams, isNull);
      while (batch(engine, '001').stage != BatchStage.discharged &&
          engine.step < 48) {
        engine.advance();
      }
      final record = batch(engine, '001');
      expect(record.stage, BatchStage.discharged);
      expect(record.maturity, MaturityStatus.verified);
      expect(record.outputGrams, greaterThan(0));
      expect(engine.snapshot.subsystems[Subsystem.reactor]!.batchId, isNull);
      expect(
        engine.events
            .singleWhere((e) => e.kind == ProcessEventKind.discharge)
            .outputGrams,
        record.outputGrams,
      );
    },
  );

  test('verification evidence cannot bypass another output interlock', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.verifiedDischarge,
      parameters: const SimulationParameters(dischargeBelow: 30),
    );
    advance(engine, 60);
    expect(
      engine.snapshot.readiness[ReadinessCriterion.verificationEvidence],
      CriterionStatus.met,
    );
    expect(
      engine.snapshot.readiness[ReadinessCriterion.temperature],
      CriterionStatus.unmet,
    );
    expect(reason(engine, Subsystem.output), 'readiness_blocked');
    expect(batch(engine, '001').outputGrams, isNull);
  });

  test(
    'repository replays snapshots and implements command lifecycle',
    () async {
      final repository = SimulationRepository();
      addTearDown(repository.dispose);
      const device = SimulationEngine.deviceId;
      repository.reset(SimulationScenario.transferFailure);
      expect(
        await repository.watchSnapshots(device).first,
        same(repository.snapshot),
      );
      for (var i = 0; i < 38; i++) {
        repository.advance();
      }
      final observed = <CommandStatus>[];
      final subscription = repository
          .watchCommand(device, 'retry')
          .listen((result) => observed.add(result.status));
      addTearDown(subscription.cancel);
      final command = RetryPreparationCommand(
        'retry',
        repository.snapshot.observedAt,
      );
      expect(
        (await repository.submitCommand(device, command)).status,
        CommandStatus.requested,
      );
      repository.advance();
      repository.advance();
      expect(observed, [
        CommandStatus.requested,
        CommandStatus.acknowledged,
        CommandStatus.executed,
      ]);
      expect(
        (await repository.submitCommand(device, command)).status,
        CommandStatus.executed,
      );

      final from = repository.snapshot.observedAt.subtract(
        const Duration(seconds: 2),
      );
      final history = await repository.loadSensorHistory(
        deviceId: device,
        sensorId: 'buffer-weight',
        from: from,
        to: repository.snapshot.observedAt,
      );
      expect(history.map((sample) => sample.observedAt), [
        from,
        from.add(const Duration(seconds: 1)),
      ]);
    },
  );

  test(
    'repository rejects unsafe retries and times out while disconnected',
    () async {
      final repository = SimulationRepository();
      addTearDown(repository.dispose);
      const device = SimulationEngine.deviceId;
      await repository.submitCommand(
        device,
        RetryPreparationCommand('idle', repository.snapshot.observedAt),
      );
      repository.advance();
      repository.advance();
      expect(
        (await repository.watchCommand(device, 'idle').first).status,
        CommandStatus.rejected,
      );
      repository.reset(SimulationScenario.disconnected);
      for (var i = 0; i < 3; i++) {
        repository.advance();
      }
      await repository.submitCommand(
        device,
        RetryPreparationCommand('offline', repository.snapshot.observedAt),
      );
      repository.advance();
      expect(
        (await repository.watchCommand(device, 'offline').first).status,
        CommandStatus.timedOut,
      );
    },
  );
}
