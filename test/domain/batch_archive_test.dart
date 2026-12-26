import 'dart:convert';
import 'package:ecocompost/data/simulation/batch_archive.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/memory_demo_preferences.dart';

class FailingPreferences extends MemoryDemoPreferences {
  bool failRead = false;
  bool failWrite = false;
  @override
  Future<String?> read(String key) async {
    if (failRead) throw StateError('read failed');
    return super.read(key);
  }

  @override
  Future<void> write(String key, String? value) async {
    if (failWrite) throw StateError('write failed');
    await super.write(key, value);
  }
}

void main() {
  test(
    'controller replays failed startup writes across resets without losing runs',
    () async {
      final preferences = FailingPreferences()..failWrite = true;
      final controller = SimulationController(
        deviceId: 'one',
        active: false,
        archivePreferences: preferences,
        archiveOwnerId: 'owner',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(controller.archiveFailed, isTrue);
      final first = controller.archiveRunId;
      controller.reset();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      preferences.failWrite = false;
      await controller.retryArchive();
      expect(controller.archiveFailed, isFalse);
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await restored.load();
      expect(
        restored.entries.map((e) => e['run']).toSet(),
        containsAll([first, controller.archiveRunId]),
      );
      controller.dispose();
    },
  );

  test(
    'archive rejects mismatched nested batch identity without changing storage',
    () async {
      final preferences = MemoryDemoPreferences();
      final archive = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await archive.load();
      await archive.record(
        'run',
        SimulationEngine(simulatedDeviceId: 'one').snapshot,
      );
      final key = preferences.values.keys.single;
      final data = jsonDecode(preferences.values[key]!) as Map<String, dynamic>;
      (data['entries'] as List).first['run'] = 'wrong-run';
      final corrupt = jsonEncode(data);
      preferences.values[key] = corrupt;
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await expectLater(restored.load(), throwsFormatException);
      expect(restored.loaded, isFalse);
      expect(preferences.values[key], corrupt);
    },
  );
  test(
    'failed writes retain evidence, retry persists, deletion is transactional',
    () async {
      final preferences = FailingPreferences();
      final archive = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await archive.load();
      final engine = SimulationEngine(simulatedDeviceId: 'one');
      preferences.failWrite = true;
      await expectLater(
        archive.record('run', engine.snapshot),
        throwsStateError,
      );
      expect(archive.entries, isNotEmpty);
      preferences.failWrite = false;
      await archive.retry();
      final id = archive.entries.first['id'] as String;
      preferences.failWrite = true;
      await expectLater(archive.delete(id), throwsStateError);
      expect(archive.entries.any((e) => e['id'] == id), isTrue);
      preferences.failWrite = false;
      await archive.delete(id);
      await archive.record('run', engine.snapshot);
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await restored.load();
      expect(restored.entries.any((e) => e['id'] == id), isFalse);
      final copy = restored.entries;
      copy.first['run'] = 'tampered';
      expect(restored.entries.first['run'], 'run');
    },
  );

  test(
    'read failures recover and corrupt archives are never overwritten',
    () async {
      final preferences = FailingPreferences()..failRead = true;
      final archive = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await expectLater(archive.load(), throwsStateError);
      expect(archive.loaded, isFalse);
      preferences.failRead = false;
      await archive.load();
      await archive.record(
        'run',
        SimulationEngine(simulatedDeviceId: 'one').snapshot,
      );
      final key = preferences.values.keys.single;
      preferences.values[key] = '{broken';
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await expectLater(restored.load(), throwsFormatException);
      expect(
        () => restored.record(
          'run',
          SimulationEngine(simulatedDeviceId: 'one').snapshot,
        ),
        throwsStateError,
      );
      expect(preferences.values[key], '{broken');
    },
  );

  test('controller retries initial read failure while paused', () async {
    final preferences = FailingPreferences()..failRead = true;
    final controller = SimulationController(
      deviceId: 'one',
      active: false,
      archivePreferences: preferences,
      archiveOwnerId: 'owner',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.archiveFailed, isTrue);
    preferences.failRead = false;
    await controller.retryArchive();
    expect(controller.archiveFailed, isFalse);
    expect(controller.archive!.entries, isNotEmpty);
    controller.dispose();
  });
  test('simulation reset starts a distinct persisted run', () async {
    final preferences = MemoryDemoPreferences();
    final controller = SimulationController(
      deviceId: 'one',
      active: false,
      archivePreferences: preferences,
      archiveOwnerId: 'owner',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final first = controller.archiveRunId;
    controller.reset();
    expect(controller.archiveRunId, isNot(first));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final restored = BatchArchive(
      preferences,
      ownerId: 'owner',
      deviceId: 'one',
    );
    await restored.load();
    expect(
      restored.entries.map((e) => e['run']).toSet(),
      containsAll([first, controller.archiveRunId]),
    );
    controller.dispose();
  });
  test('archive separates runs and devices and restores records', () async {
    final preferences = MemoryDemoPreferences();
    final archive = BatchArchive(
      preferences,
      ownerId: 'owner',
      deviceId: 'one',
    );
    await archive.load();
    final engine = SimulationEngine(simulatedDeviceId: 'one');
    await archive.record('run-1', engine.snapshot);
    engine.advance();
    await archive.record('run-1', engine.snapshot);
    await archive.record('run-2', engine.snapshot);
    expect(archive.entries.length, 4);
    final restored = BatchArchive(
      preferences,
      ownerId: 'owner',
      deviceId: 'one',
    );
    await restored.load();
    expect(restored.entries.length, 4);
    final another = BatchArchive(
      preferences,
      ownerId: 'owner',
      deviceId: 'two',
    );
    await another.load();
    expect(another.entries, isEmpty);
    expect(() => another.record('run', engine.snapshot), throwsArgumentError);
    await restored.delete(restored.entries.first['id'] as String);
    final reread = BatchArchive(preferences, ownerId: 'owner', deviceId: 'one');
    await reread.load();
    expect(reread.entries.length, 3);
  });
}
