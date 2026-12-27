import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/notification_store.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/domain/machine_repository.dart';
import 'package:flutter_test/flutter_test.dart';

int sequence = 0;
ControlCommand mode(SimulationRepository r, OperatingMode value) =>
    ControlCommand.mode('test-${sequence++}', r.snapshot.observedAt, value);
ControlCommand actuator(
  SimulationRepository r,
  ActuatorKind kind,
  ActuatorPosition value,
) => ControlCommand.actuator(
  'test-${sequence++}',
  r.snapshot.observedAt,
  kind,
  value,
);
ActuatorState state(SimulationRepository r, ActuatorKind kind) =>
    r.snapshot.actuators.singleWhere((a) => a.kind == kind);
Future<CommandResult> complete(
  SimulationRepository r,
  ControlCommand command,
) async {
  await r.submitCommand(r.deviceId, command);
  for (var i = 0; i < 12; i++) {
    final result = await r.watchCommand(r.deviceId, command.id).first;
    if (![
      CommandStatus.requested,
      CommandStatus.acknowledged,
    ].contains(result.status)) {
      return result;
    }
    r.advance();
  }
  throw StateError('Command never completed');
}

void main() {
  test(
    'requested and acknowledged are not execution; confirmation uses reported evidence',
    () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      final manual = mode(r, OperatingMode.manual);
      expect(
        (await r.submitCommand(r.deviceId, manual)).status,
        CommandStatus.requested,
      );
      expect(r.snapshot.operatingMode, OperatingMode.automatic);
      r.advance();
      expect(
        (await r.watchCommand(r.deviceId, manual.id).first).status,
        CommandStatus.acknowledged,
      );
      expect((await complete(r, manual)).status, CommandStatus.executed);
      final on = actuator(r, ActuatorKind.mixer, ActuatorPosition.on);
      final old = state(r, ActuatorKind.mixer).confirmed;
      await r.submitCommand(r.deviceId, on);
      expect(state(r, ActuatorKind.mixer).confirmed, old);
      r.advance();
      r.advance();
      expect(
        (await r.watchCommand(r.deviceId, on.id).first).status,
        CommandStatus.acknowledged,
      );
      expect((await complete(r, on)).status, CommandStatus.executed);
      expect(state(r, ActuatorKind.mixer).confirmed, ActuatorPosition.on);
      expect(state(r, ActuatorKind.mixer).confirmedAt, isNotNull);
      expect(
        (await r.submitCommand(r.deviceId, on)).status,
        CommandStatus.executed,
      );
    },
  );

  for (final kind in ActuatorKind.values) {
    test('manual ${kind.name} can confirm on and off', () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      expect(
        (await complete(r, mode(r, OperatingMode.manual))).status,
        CommandStatus.executed,
      );
      expect(
        (await complete(r, actuator(r, kind, ActuatorPosition.on))).status,
        CommandStatus.executed,
      );
      expect(state(r, kind).confirmed, ActuatorPosition.on);
      expect(
        (await complete(r, actuator(r, kind, ActuatorPosition.off))).status,
        CommandStatus.executed,
      );
      expect(state(r, kind).confirmed, ActuatorPosition.off);
    });
  }

  test('manual mode required and concurrent requests rejected', () async {
    final r = SimulationRepository();
    addTearDown(r.dispose);
    expect(
      (await complete(
        r,
        actuator(r, ActuatorKind.mixer, ActuatorPosition.on),
      )).reasonCode,
      'manual_required',
    );
    await r.submitCommand(r.deviceId, mode(r, OperatingMode.manual));
    final second = actuator(r, ActuatorKind.mixer, ActuatorPosition.on);
    expect(
      (await r.submitCommand(r.deviceId, second)).reasonCode,
      'control_pending',
    );
  });

  test(
    'heat, ammonia and optional oxygen safety demands prevent fan stop and heating',
    () async {
      for (final scenario in [
        SimulationScenario.highTemperature,
        SimulationScenario.highAmmonia,
        SimulationScenario.lowOxygen,
      ]) {
        final r = SimulationRepository()..reset(scenario);
        addTearDown(r.dispose);
        await complete(r, mode(r, OperatingMode.manual));
        expect(
          (await complete(
            r,
            actuator(r, ActuatorKind.ventilationFan, ActuatorPosition.off),
          )).reasonCode,
          'control_fan_${switch (scenario) {
            SimulationScenario.highTemperature => 'highTemperature',
            SimulationScenario.highAmmonia => 'highAmmonia',
            _ => 'lowOxygen',
          }}',
        );
        expect(
          state(r, ActuatorKind.ventilationFan).confirmed,
          ActuatorPosition.on,
        );
        expect(
          (await complete(
            r,
            actuator(r, ActuatorKind.heater, ActuatorPosition.on),
          )).status,
          CommandStatus.rejected,
        );
      }
    },
  );

  test(
    'missing sensors, unavailable reactor and preparation faults interlock controls',
    () async {
      for (final scenario in [
        SimulationScenario.sensorUnavailable,
        SimulationScenario.oxygenUnavailable,
      ]) {
        final r = SimulationRepository()..reset(scenario);
        addTearDown(r.dispose);
        await complete(r, mode(r, OperatingMode.manual));
        expect(
          (await complete(
            r,
            actuator(r, ActuatorKind.waterPump, ActuatorPosition.on),
          )).reasonCode,
          scenario == SimulationScenario.sensorUnavailable
              ? 'control_sensor_moisture'
              : 'control_sensor_oxygen',
        );
      }
      final r = SimulationRepository()..reset(SimulationScenario.transfer);
      addTearDown(r.dispose);
      expect(
        (await complete(r, mode(r, OperatingMode.manual))).reasonCode,
        'control_no_reactor',
      );
    },
  );

  test(
    'heater and sprayer cannot run together; safe automatic return clears overrides',
    () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      await complete(r, actuator(r, ActuatorKind.heater, ActuatorPosition.on));
      expect(
        (await complete(
          r,
          actuator(r, ActuatorKind.waterPump, ActuatorPosition.on),
        )).reasonCode,
        'control_heater_running',
      );
      await complete(r, mode(r, OperatingMode.automatic));
      for (var i = 0; i < 4; i++) {
        r.advance();
      }
      expect(r.snapshot.operatingMode, OperatingMode.automatic);
      expect(state(r, ActuatorKind.heater).confirmed, ActuatorPosition.off);
    },
  );

  test('loss of confirmation fails without inventing an on state', () async {
    final r = SimulationRepository(failManualConfirmation: true);
    addTearDown(r.dispose);
    await complete(r, mode(r, OperatingMode.manual));
    final result = await complete(
      r,
      actuator(r, ActuatorKind.waterPump, ActuatorPosition.on),
    );
    expect(result.status, CommandStatus.failed);
    expect(result.reasonCode, 'control_unconfirmed');
    expect(
      state(r, ActuatorKind.waterPump).confirmed,
      isNot(ActuatorPosition.on),
    );
  });

  test('reset fails pending commands and telemetry loss times out', () async {
    final r = SimulationRepository();
    addTearDown(r.dispose);
    final pending = mode(r, OperatingMode.manual);
    await r.submitCommand(r.deviceId, pending);
    r.reset();
    expect(
      (await r.watchCommand(r.deviceId, pending.id).first).status,
      CommandStatus.failed,
    );
    r.reset(SimulationScenario.disconnected);
    expect(
      (await complete(r, mode(r, OperatingMode.manual))).status,
      CommandStatus.timedOut,
    );
    expect(
      (await complete(r, mode(r, OperatingMode.automatic))).status,
      CommandStatus.rejected,
    );
  });

  test(
    'device isolation, checkpoint mode and correlated history/notifications',
    () async {
      final a = SimulationRepository(deviceId: 'a');
      final b = SimulationRepository(deviceId: 'b');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final command = mode(a, OperatingMode.manual);
      await expectLater(a.submitCommand('b', command), throwsArgumentError);
      await complete(a, command);
      expect(b.snapshot.operatingMode, OperatingMode.automatic);
      final restored = SimulationRepository(
        deviceId: 'a',
        checkpoint: a.checkpoint(),
      );
      addTearDown(restored.dispose);
      expect(restored.snapshot.operatingMode, OperatingMode.manual);
      final events = await a.loadBatchEvents('a', '001');
      expect(
        events.where((e) => e.commandId == command.id).map((e) => e.result),
        containsAll([
          CommandStatus.requested,
          CommandStatus.acknowledged,
          CommandStatus.executed,
        ]),
      );
      final store = NotificationStore(owner: 'test', device: 'a');
      addTearDown(store.dispose);
      await store.load();
      store.record('run', a.snapshot);
      expect(store.entries.any((n) => n.code == 'control_manual'), isTrue);
      expect(
        SimulationArchiveCodec.readEvent(
          SimulationArchiveCodec.event(events.last),
        ).commandId,
        command.id,
      );
    },
  );

  test(
    'safety is rechecked when processing ends with a pending request',
    () async {
      final r = SimulationRepository(
        parameters: const SimulationParameters(processingSteps: 9),
      );
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      while (r.snapshot.observedAt.second < 8) {
        r.advance();
      }
      final command = actuator(r, ActuatorKind.mixer, ActuatorPosition.on);
      expect((await complete(r, command)).status, CommandStatus.rejected);
      for (var i = 0; i < 3; i++) {
        r.advance();
      }
      expect(state(r, ActuatorKind.mixer).confirmed, ActuatorPosition.off);
    },
  );

  test(
    'a rejected conflicting request cannot cancel an accepted intent',
    () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      final on = actuator(r, ActuatorKind.mixer, ActuatorPosition.on);
      await r.submitCommand(r.deviceId, on);
      r.advance();
      r.advance();
      final off = actuator(r, ActuatorKind.mixer, ActuatorPosition.off);
      expect(
        (await r.submitCommand(r.deviceId, off)).reasonCode,
        'control_pending',
      );
      expect((await complete(r, on)).status, CommandStatus.executed);
      expect(state(r, ActuatorKind.mixer).confirmed, ActuatorPosition.on);
    },
  );

  test(
    'terminal failures enter inbox once; intermediate evidence stays in history',
    () async {
      final r = SimulationRepository(failManualConfirmation: true);
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      final command = actuator(r, ActuatorKind.waterPump, ActuatorPosition.on);
      await complete(r, command);
      final store = NotificationStore(owner: 'test', device: r.deviceId);
      addTearDown(store.dispose);
      await store.load();
      store.record('run', r.snapshot);
      store.record('run', r.snapshot);
      expect(
        store.entries.where((n) => n.code == 'control_unconfirmed'),
        hasLength(1),
      );
      expect(
        store.entries.any(
          (n) =>
              n.code == 'manual_requested' || n.code == 'manual_acknowledged',
        ),
        isFalse,
      );
      expect(
        store.entries
            .singleWhere((n) => n.code == 'control_unconfirmed')
            .severity,
        AlertSeverity.warning,
      );
      for (var i = 0; i < 3; i++) {
        r.advance();
      }
      expect(state(r, ActuatorKind.waterPump).commanded, ActuatorPosition.off);
    },
  );

  test(
    'legacy checkpoints default to automatic without fabricating actuator confirmation',
    () {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      final checkpoint = r.checkpoint()
        ..remove('mode')
        ..remove('manual');
      final restored = SimulationRepository(checkpoint: checkpoint);
      addTearDown(restored.dispose);
      expect(restored.restored, isTrue);
      expect(restored.snapshot.operatingMode, OperatingMode.automatic);
      expect(state(restored, ActuatorKind.mixer).confirmed, isNull);
    },
  );

  test(
    'restart fails in-flight control and prevents latent energizing',
    () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      final command = actuator(r, ActuatorKind.mixer, ActuatorPosition.on);
      await r.submitCommand(r.deviceId, command);
      r.advance();
      r.advance(); // Intent accepted, no ON confirmation yet.
      final restored = SimulationRepository(checkpoint: r.checkpoint());
      addTearDown(restored.dispose);
      expect(restored.restored, isTrue);
      expect(
        (await restored.watchCommand(restored.deviceId, command.id).first)
            .status,
        CommandStatus.failed,
      );
      for (var i = 0; i < 3; i++) {
        restored.advance();
      }
      expect(
        state(restored, ActuatorKind.mixer).confirmed,
        ActuatorPosition.off,
      );
      expect(
        restored.snapshot.events.any(
          (e) => e.commandId == command.id && e.result == CommandStatus.failed,
        ),
        isTrue,
      );
    },
  );

  test(
    'reproduce manual selected after cycle completion: every actuator blocked',
    () async {
      final r = SimulationRepository();
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      for (var i = 0; i < 40; i++) {
        r.advance();
      }
      expect(r.snapshot.operatingMode, OperatingMode.manual);
      expect(
        r.snapshot.batches.singleWhere((b) => b.id == '001').stage,
        BatchStage.processed,
      );
      for (final kind in ActuatorKind.values) {
        final result = await complete(
          r,
          actuator(r, kind, ActuatorPosition.on),
        );
        expect(result.status, CommandStatus.rejected);
        expect(result.reasonCode, 'control_processing_complete');
        expect(state(r, kind).confirmed, ActuatorPosition.off);
      }
      expect(
        (await complete(r, mode(r, OperatingMode.automatic))).status,
        CommandStatus.executed,
      );
    },
  );

  test(
    'temperature, moisture and competing sprayer report distinct interlocks',
    () async {
      final hot = SimulationRepository()
        ..reset(SimulationScenario.highTemperature);
      addTearDown(hot.dispose);
      await complete(hot, mode(hot, OperatingMode.manual));
      expect(
        (await complete(
          hot,
          actuator(hot, ActuatorKind.heater, ActuatorPosition.on),
        )).reasonCode,
        'control_temperature_limit',
      );
      final wet = SimulationRepository(
        parameters: const SimulationParameters(monitoringMoistureMaximum: 50),
      );
      addTearDown(wet.dispose);
      await complete(wet, mode(wet, OperatingMode.manual));
      expect(
        (await complete(
          wet,
          actuator(wet, ActuatorKind.waterPump, ActuatorPosition.on),
        )).reasonCode,
        'control_moisture_limit',
      );
      final r = SimulationRepository();
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      await complete(
        r,
        actuator(r, ActuatorKind.waterPump, ActuatorPosition.on),
      );
      expect(
        (await complete(
          r,
          actuator(r, ActuatorKind.heater, ActuatorPosition.on),
        )).reasonCode,
        'control_sprayer_running',
      );
      expect(state(r, ActuatorKind.heater).confirmed, ActuatorPosition.off);
    },
  );

  test(
    'preparation faults identify the blocking subsystem for every actuator',
    () async {
      final r = SimulationRepository()..reset(SimulationScenario.dosingFailure);
      addTearDown(r.dispose);
      await complete(r, mode(r, OperatingMode.manual));
      for (
        var i = 0;
        i < 20 &&
            !r.snapshot.subsystems.values.any(
              (s) => s.state == OperatingState.fault,
            );
        i++
      ) {
        r.advance();
      }
      expect(
        r.snapshot.subsystems[Subsystem.dosing]?.state,
        OperatingState.fault,
      );
      for (final kind in ActuatorKind.values) {
        expect(
          (await complete(
            r,
            actuator(r, kind, ActuatorPosition.on),
          )).reasonCode,
          'control_fault_dosing',
        );
      }
    },
  );
}
