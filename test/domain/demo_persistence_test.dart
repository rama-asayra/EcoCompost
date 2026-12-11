import 'package:ecocompost/data/mock/demo_store.dart';
import 'package:ecocompost/data/mock/mock_auth_repository.dart';
import 'package:ecocompost/data/mock/mock_device_services.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_demo_preferences.dart';

void main() {
  test(
    'unknown versions and corrupt or orphaned sessions are rejected',
    () async {
      final preferences = MemoryDemoPreferences();
      final store = DemoStore(preferences);
      final now = DateTime.utc(2026, 12, 11);
      final repository = MockAuthRepository(preferences, now: () => now);
      final key = MockAuthRepository.sessionKey;
      for (final value in ['{', '{"version":2,"data":{}}', '{"id":"demo"}']) {
        await preferences.write(key, value);
        expect(await repository.restore(), isNull);
        expect(await preferences.read(key), isNull);
      }
      await store.write(key, {
        'id': 'missing',
        'expiresAt': now.add(const Duration(hours: 2)).toIso8601String(),
      });
      expect(
        await MockAuthRepository(preferences, now: () => now).restore(),
        isNull,
      );
      expect(await preferences.read(key), isNull);
    },
  );

  test(
    'owned devices persist independently of login and removed devices stay removed',
    () async {
      final preferences = MemoryDemoPreferences();
      final store = DemoStore(preferences);
      const alice = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const bob = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      final first = MockDeviceRepository(store: store, latency: Duration.zero);
      final candidate = await first.discover('ECO-001');
      await first.mutate(() => first.pair(alice, candidate, 'Farm'));
      await first.mutate(() => first.addDemo(bob, 'Other'));
      final second = MockDeviceRepository(store: DemoStore(preferences));
      await second.restore();
      expect(second.list(alice).single.name, 'Farm');
      expect(second.find(bob, candidate.id), isNull);
      expect(second.list(bob).single.isDemo, isTrue);
      await second.mutate(() => second.remove(alice, candidate.id));
      final third = MockDeviceRepository(store: DemoStore(preferences));
      await third.restore();
      expect(third.list(alice), isEmpty);
      expect(third.list(bob).single.name, 'Other');
    },
  );

  test(
    'checkpoint round trips exact simulation state with bounded recent history',
    () async {
      final store = DemoStore(MemoryDemoPreferences());
      final first = SimulationRepository(deviceId: 'ECO-001');
      addTearDown(first.dispose);
      first.reset(SimulationScenario.highTemperature);
      for (var i = 0; i < 950; i++) {
        first.advance();
      }
      expect(
        first.snapshot.recentSamples,
        hasLength(SimulationEngine.sampleLimit),
      );
      expect(
        first.snapshot.events.length,
        lessThanOrEqualTo(SimulationEngine.eventLimit),
      );
      expect(
        first.snapshot.batches.length,
        lessThanOrEqualTo(SimulationEngine.batchLimit),
      );
      await store.write('checkpoint', first.checkpoint());
      final restored = SimulationRepository(
        deviceId: 'ECO-001',
        checkpoint: await store.read('checkpoint'),
      );
      final other = SimulationRepository(deviceId: 'ECO-002');
      addTearDown(restored.dispose);
      addTearDown(other.dispose);
      expect(restored.restored, isTrue);
      expect(restored.checkpoint(), first.checkpoint());
      expect(other.scenario, SimulationScenario.normal);
      for (var i = 0; i < 30; i++) {
        restored.advance();
        first.advance();
      }
      expect(restored.checkpoint(), first.checkpoint());
      final broken = SimulationRepository(
        checkpoint: {'scenario': 'normal', 'step': 'corrupt'},
      );
      addTearDown(broken.dispose);
      expect(broken.restored, isFalse);
    },
  );

  test(
    'stale checkpoint restores the last observed snapshot without relabeling it',
    () {
      final first = SimulationRepository();
      addTearDown(first.dispose);
      first.reset(SimulationScenario.staleTelemetry);
      for (var i = 0; i < 12; i++) {
        first.advance();
      }
      final restored = SimulationRepository(checkpoint: first.checkpoint());
      addTearDown(restored.dispose);
      expect(restored.restored, isTrue);
      expect(restored.snapshot.observedAt, first.snapshot.observedAt);
      expect(restored.snapshot.telemetry, first.snapshot.telemetry);
      first.advance();
      restored.advance();
      expect(restored.checkpoint(), first.checkpoint());
    },
  );
}
