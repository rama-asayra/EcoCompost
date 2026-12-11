import 'package:ecocompost/data/mock/mock_auth_repository.dart';
import 'package:ecocompost/data/mock/mock_device_services.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/auth.dart';
import 'package:ecocompost/domain/devices.dart';
import 'package:ecocompost/features/auth/authentication_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_demo_preferences.dart';

void main() {
  test(
    'demo auth validates credentials and stores only opaque session metadata',
    () async {
      final preferences = MemoryDemoPreferences();
      final repository = MockAuthRepository(preferences);
      final session = await repository.register(
        'Local User',
        'Person@example.test',
        'test-password',
      );
      final metadata = preferences.values[MockAuthRepository.sessionKey]!;
      expect(metadata, contains(session.user.id));
      expect(metadata, isNot(contains('test-password')));
      expect(metadata, isNot(contains('example.test')));
      expect(metadata, isNot(contains('Local User')));
      await expectLater(
        repository.login('person@example.test', 'wrong'),
        throwsA(AuthFailure.invalidCredentials),
      );
      await expectLater(
        repository.register('Again', 'PERSON@example.test', 'another-password'),
        throwsA(AuthFailure.duplicateAccount),
      );
      expect(
        (await repository.login(
          'person@example.test',
          'test-password',
        )).user.id,
        session.user.id,
      );
      final restored = await MockAuthRepository(preferences).restore();
      expect(restored?.user.id, session.user.id);
      expect(restored?.user.name, 'Local User');
      expect(
        preferences.values.values.join(),
        isNot(contains('test-password')),
      );
      expect(
        preferences.values[MockAuthRepository.accountsKey],
        contains('verifier'),
      );
      await repository.logout();
      expect(await repository.restore(), isNull);
      final signedInAgain = await MockAuthRepository(
        preferences,
      ).login('person@example.test', 'test-password');
      expect(signedInAgain.user.id, session.user.id);
    },
  );

  test(
    'authentication controller expires a running session and rejects expired restoration',
    () async {
      var time = DateTime.utc(2026);
      final repository = MockAuthRepository(
        MemoryDemoPreferences(),
        now: () => time,
      );
      final controller = AuthenticationController(repository, now: () => time);
      addTearDown(controller.dispose);
      await controller.restore();
      expect(controller.state, isA<SignedOut>());
      await controller.login(
        MockAuthRepository.demoEmail,
        MockAuthRepository.demoPassword,
      );
      expect(controller.state, isA<SignedIn>());
      time = time.add(const Duration(hours: 8));
      controller.checkExpiration();
      expect((controller.state as SignedOut).expired, isTrue);
      expect(await repository.restore(), isNull);
    },
  );

  test(
    'pairing rejects invalid, timed-out and duplicate codes and scopes mutation to the owner',
    () async {
      final repository = MockDeviceRepository(latency: Duration.zero);
      expect(repository.list('a'), isEmpty);
      await expectLater(
        repository.discover('bad'),
        throwsA(PairingFailure.invalidCode),
      );
      await expectLater(
        repository.discover('ECO-TIMEOUT'),
        throwsA(PairingFailure.timeout),
      );
      final first = await repository.discover('eco-001');
      final second = await repository.discover('ECO-002');
      repository.pair('a', first, 'Garden');
      repository.pair('a', second, 'Kitchen');
      expect(repository.list('a').map((device) => device.id), [
        'ECO-001',
        'ECO-002',
      ]);
      expect(repository.list('b'), isEmpty);
      expect(repository.find('b', first.id), isNull);
      expect(
        () => repository.pair('b', first, 'Other'),
        throwsA(PairingFailure.alreadyPaired),
      );
      await expectLater(
        repository.discover(first.id),
        throwsA(PairingFailure.alreadyPaired),
      );
      repository.rename('b', first.id, 'Wrong owner');
      repository.remove('b', first.id);
      expect(repository.find('a', first.id)?.name, 'Garden');
      repository.rename('a', first.id, 'Greenhouse');
      expect(repository.find('a', first.id)?.name, 'Greenhouse');
      repository.remove('a', first.id);
      expect(repository.list('a').single.id, second.id);
      expect(
        repository.addDemo('a', 'Demo').id,
        isNot(repository.addDemo('b', 'Demo').id),
      );
    },
  );

  test(
    'mock provisioning covers success and each failure with no real networks',
    () async {
      const service = MockProvisioningService(latency: Duration.zero);
      await service.connect(
        MockProvisioningService.demoNetwork,
        MockProvisioningService.demoPassword,
      );
      await expectLater(
        service.connect(MockProvisioningService.demoNetwork, 'wrong'),
        throwsA(ProvisioningFailure.incorrectPassword),
      );
      await expectLater(
        service.connect(MockProvisioningService.unavailableNetwork, 'any'),
        throwsA(ProvisioningFailure.unavailable),
      );
      await expectLater(
        service.connect(MockProvisioningService.timeoutNetwork, 'any'),
        throwsA(ProvisioningFailure.timeout),
      );
    },
  );

  test(
    'simulation repository scopes snapshots, history and scenario to its device',
    () async {
      final first = SimulationRepository(deviceId: 'ECO-001');
      final second = SimulationRepository(deviceId: 'ECO-002');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final initial = second.snapshot;
      first.reset(SimulationScenario.transferFailure);
      first.advance();
      expect(first.snapshot.deviceId, 'ECO-001');
      expect(second.snapshot.deviceId, 'ECO-002');
      expect(second.snapshot, same(initial));
      expect(() => first.watchSnapshots('ECO-002'), throwsArgumentError);
      await expectLater(second.loadBatches('ECO-001'), throwsArgumentError);
    },
  );
}
