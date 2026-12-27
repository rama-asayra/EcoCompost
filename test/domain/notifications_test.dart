import 'package:flutter_test/flutter_test.dart';
import 'package:ecocompost/data/simulation/notification_store.dart';
import 'package:ecocompost/domain/machine_models.dart';
import '../support/memory_demo_preferences.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';

class FlakyNotificationsPreferences extends MemoryDemoPreferences {
  bool fail = false;
  @override
  Future<void> write(String key, String? value) async {
    if (fail) throw StateError('Storage unavailable');
    await super.write(key, value);
  }
}

void main() {
  final time = DateTime.utc(2026);
  MachineSnapshot evidence({String device = 'd', bool resolved = false}) =>
      MachineSnapshot(
        deviceId: device,
        source: DataSource.simulated,
        observedAt: time,
        subsystems: const {},
        events: [
          ProcessEvent(
            id: 'e',
            kind: ProcessEventKind.transition,
            subsystem: Subsystem.reactor,
            startedAt: time,
            batchId: 'b',
            reasonCode: 'processing_complete',
          ),
        ],
        alerts: [
          MachineAlert(
            id: 'a',
            severity: AlertSeverity.warning,
            code: 'sensor_unavailable',
            raisedAt: time,
            batchId: 'b',
            subsystem: Subsystem.reactor,
            resolvedAt: resolved ? time.add(const Duration(seconds: 2)) : null,
          ),
        ],
      );
  test('routine transitions stay in history without inbox noise', () async {
    final engine = SimulationEngine();
    final store = NotificationStore(
      owner: 'u',
      device: engine.snapshot.deviceId,
    );
    await store.load();
    store.record('run', engine.snapshot);
    expect(engine.snapshot.events, isNotEmpty);
    expect(store.entries, isEmpty);
    for (var step = 0; step < 40; step++) {
      engine.advance();
      store.record('run', engine.snapshot);
    }
    expect(store.entries.any((n) => n.code == 'processing_complete'), isTrue);
    expect(
      store.entries.any(
        (n) =>
            n.code == 'processing' ||
            n.code == 'collecting' ||
            n.code == 'idle',
      ),
      isFalse,
    );
    store.dispose();
  });
  test(
    'recorded generation, lifecycle and replay preserve read and acknowledgement',
    () async {
      final store = NotificationStore(owner: 'u', device: 'd');
      store.record('run', evidence());
      await store.load();
      expect(store.entries.length, 2);
      expect(store.unread, 2);
      final alert = store.entries.firstWhere((n) => n.alert);
      await store.acknowledge(alert.id);
      store.record('run', evidence(resolved: true));
      await store.save();
      expect(store.entries.length, 2);
      expect(alert.acknowledged, true);
      expect(alert.resolvedAt, isNotNull);
      expect(store.unread, 1);
      await store.markRead(alert.id, false);
      expect(store.unread, 2);
      await store.readAll();
      expect(store.unread, 0);
      expect(alert.batch, 'b');
      expect(alert.stage, Subsystem.reactor);
    },
  );
  test(
    'persistence, restart deduplication, reset run identity and account/device isolation',
    () async {
      final prefs = MemoryDemoPreferences();
      final a = NotificationStore(owner: 'u', device: 'd', preferences: prefs);
      await a.load();
      a.record('one', evidence());
      await a.readAll();
      final b = NotificationStore(owner: 'u', device: 'd', preferences: prefs);
      b.record('one', evidence());
      await b.load();
      expect(b.entries.length, 2);
      expect(b.unread, 0);
      b.record('two', evidence());
      await b.save();
      expect(b.entries.length, 4);
      expect(b.unread, 2);
      for (final scope in [('other', 'd'), ('u', 'other')]) {
        final isolated = NotificationStore(
          owner: scope.$1,
          device: scope.$2,
          preferences: prefs,
        );
        await isolated.load();
        expect(isolated.entries, isEmpty);
      }
      expect(
        () => b.record('bad', evidence(device: 'other')),
        throwsArgumentError,
      );
    },
  );
  test('corrupt storage remains intact and reports failure', () async {
    final prefs = MemoryDemoPreferences();
    final store = NotificationStore(
      owner: 'u',
      device: 'd',
      preferences: prefs,
    );
    prefs.values[store.storageKey] = 'invalid';
    store.record('r', evidence());
    await store.load();
    expect(store.failed, true);
    expect(store.loaded, false);
    expect(prefs.values[store.storageKey], 'invalid');
  });
  test(
    'actual simulation completion, faults and sensor evidence generate once',
    () async {
      for (final scenario in [
        SimulationScenario.unverifiedMaturity,
        SimulationScenario.highTemperature,
        SimulationScenario.dosingFailure,
      ]) {
        final engine = SimulationEngine(scenario: scenario);
        final store = NotificationStore(
          owner: 'u',
          device: engine.snapshot.deviceId,
        );
        await store.load();
        for (var step = 0; step < 48; step++) {
          engine.advance();
          store.record('run', engine.snapshot);
        }
        await store.save();
        final count = store.entries.length;
        for (var replay = 0; replay < 5; replay++) {
          store.record('run', engine.snapshot);
        }
        await store.save();
        expect(store.entries.length, count);
        if (scenario == SimulationScenario.unverifiedMaturity) {
          expect(
            store.entries.any((n) => n.code == 'processing_complete'),
            true,
          );
        } else if (scenario == SimulationScenario.highTemperature) {
          expect(
            store.entries.any(
              (n) =>
                  n.code == 'highTemperature' &&
                  n.severity == AlertSeverity.warning,
            ),
            true,
          );
        } else {
          expect(
            store.entries.where((n) => n.code == 'dosing_timeout').length,
            1,
          );
        }
        store.dispose();
      }
    },
  );
  test('failed writes retain read state and evidence for retry', () async {
    final prefs = FlakyNotificationsPreferences();
    final store = NotificationStore(
      owner: 'u',
      device: 'd',
      preferences: prefs,
    );
    await store.load();
    prefs.fail = true;
    store.record('r', evidence());
    await store.readAll();
    expect(store.failed, true);
    expect(store.entries.length, 2);
    prefs.fail = false;
    await store.load();
    expect(store.failed, false);
    final restored = NotificationStore(
      owner: 'u',
      device: 'd',
      preferences: prefs,
    );
    await restored.load();
    expect(restored.entries.length, 2);
    expect(restored.unread, 0);
  });
  test(
    'mirrored fault events stay deduplicated after alert window expiry and restart',
    () async {
      final prefs = MemoryDemoPreferences();
      final store = NotificationStore(
        owner: 'u',
        device: 'd',
        preferences: prefs,
      );
      await store.load();
      final event = ProcessEvent(
        id: 'fault',
        kind: ProcessEventKind.fault,
        subsystem: Subsystem.dosing,
        startedAt: time,
        batchId: 'b',
        reasonCode: 'dosing_timeout',
      );
      final alert = MachineAlert(
        id: 'fault-alert',
        severity: AlertSeverity.warning,
        code: 'dosing_timeout',
        raisedAt: time,
        batchId: 'b',
        subsystem: Subsystem.dosing,
      );
      MachineSnapshot report(bool withAlert) => MachineSnapshot(
        deviceId: 'd',
        source: DataSource.simulated,
        observedAt: time,
        subsystems: const {},
        events: [event],
        alerts: withAlert ? [alert] : [],
      );
      store.record('r', report(true));
      await store.save();
      expect(store.entries.length, 1);
      final restored = NotificationStore(
        owner: 'u',
        device: 'd',
        preferences: prefs,
      );
      await restored.load();
      restored.record('r', report(false));
      await restored.save();
      expect(restored.entries.length, 1);
      expect(restored.entries.single.alert, true);
    },
  );
}
