import 'dart:convert';

import '../../domain/machine_models.dart';
import '../mock/demo_preferences.dart';
import 'simulation_engine.dart';

/// Independent, account- and device-scoped storage for recorded simulation data.
///
/// Callers supply a persistent run identifier so that simulator resets cannot
/// merge two batches which happen to have the same batch ID.
class BatchArchive {
  BatchArchive(
    this.preferences, {
    required this.ownerId,
    required this.deviceId,
  });
  final DemoPreferences preferences;
  final String ownerId;
  final String deviceId;
  String get _key =>
      'ecocompost.archive.${Uri.encodeComponent(ownerId)}.${Uri.encodeComponent(deviceId)}';
  final Map<String, Map<String, dynamic>> _entries = {};
  final Set<String> _deleted = {};
  bool isDeleted(String run, String batch) => _deleted.contains(
    '${Uri.encodeComponent(run)}:${Uri.encodeComponent(batch)}',
  );
  Future<void> _pending = Future.value();
  bool loaded = false;

  List<Map<String, dynamic>> get entries => List.unmodifiable(
    _entries.values.map(
      (e) => jsonDecode(jsonEncode(e)) as Map<String, dynamic>,
    ),
  );

  void _validate(Map<String, dynamic> entry) {
    final run = entry['run'] as String;
    final batch = SimulationArchiveCodec.readBatch(entry['batch']);
    if (entry['id'] !=
        '${Uri.encodeComponent(run)}:${Uri.encodeComponent(batch.id)}') {
      throw const FormatException('Archive batch identity mismatch');
    }
    for (final value in (entry['samples'] as Map).values) {
      if (SimulationArchiveCodec.readSample(value).batchId != batch.id) {
        throw const FormatException('Archive sample batch mismatch');
      }
    }
    for (final value in (entry['events'] as Map).values) {
      if (SimulationArchiveCodec.readEvent(value).batchId != batch.id) {
        throw const FormatException('Archive event batch mismatch');
      }
    }
    for (final value in (entry['alerts'] as Map).values) {
      if (SimulationArchiveCodec.readAlert(value).batchId != batch.id) {
        throw const FormatException('Archive alert batch mismatch');
      }
    }
    (entry['readiness'] as Map).forEach((key, value) {
      ReadinessCriterion.values.byName(key as String);
      CriterionStatus.values.byName(value as String);
    });
  }

  Future<void> load() async {
    final raw = await preferences.read(_key);
    if (raw != null) {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['version'] != 1 ||
          data['owner'] != ownerId ||
          data['device'] != deviceId) {
        throw const FormatException('Archive identity or version mismatch');
      }
      final rows = data['entries'] as List;
      final deleted = (data['deleted'] as List? ?? const [])
          .cast<String>()
          .toSet();
      final restored = <String, Map<String, dynamic>>{};
      for (final row in rows) {
        final entry = Map<String, dynamic>.from(row as Map);
        final id = entry['id'] as String;
        _validate(entry);
        if (restored.containsKey(id)) {
          throw const FormatException('Duplicate archive entry');
        }
        if (deleted.contains(id)) {
          throw const FormatException('Deleted archive entry present');
        }
        restored[id] = entry;
      }
      _entries
        ..clear()
        ..addAll(restored);
      _deleted
        ..clear()
        ..addAll(deleted);
    }
    loaded = true;
  }

  Future<void> record(String runId, MachineSnapshot snapshot) {
    if (!loaded) throw StateError('Archive must be loaded before recording');
    if (snapshot.deviceId != deviceId) throw ArgumentError('Device mismatch');
    if (snapshot.source != DataSource.simulated) {
      throw ArgumentError('Unsupported source');
    }
    for (final batch in snapshot.batches) {
      final id =
          '${Uri.encodeComponent(runId)}:${Uri.encodeComponent(batch.id)}';
      if (_deleted.contains(id)) continue;
      final entry = _entries.putIfAbsent(
        id,
        () => {
          'id': id,
          'run': runId,
          'batch': SimulationArchiveCodec.batch(batch),
          'samples': <String, dynamic>{},
          'events': <String, dynamic>{},
          'alerts': <String, dynamic>{},
          'readiness': <String, dynamic>{},
        },
      );
      entry['batch'] = SimulationArchiveCodec.batch(batch);
      final samples = entry['samples'] as Map<String, dynamic>;
      for (final s in [...snapshot.recentSamples, ...snapshot.samples]) {
        if (s.batchId == batch.id) {
          samples['${s.sensorId}:${s.observedAt.microsecondsSinceEpoch}'] =
              SimulationArchiveCodec.sample(s);
        }
      }
      final events = entry['events'] as Map<String, dynamic>;
      for (final e in snapshot.events.where((e) => e.batchId == batch.id)) {
        events[e.id] = SimulationArchiveCodec.event(e);
      }
      final alerts = entry['alerts'] as Map<String, dynamic>;
      for (final a in snapshot.alerts.where((a) => a.batchId == batch.id)) {
        alerts[a.id] = SimulationArchiveCodec.alert(a);
      }
      if (snapshot.subsystems[Subsystem.reactor]?.batchId == batch.id) {
        entry['readiness'] = snapshot.readiness.map(
          (k, v) => MapEntry(k.name, v.name),
        );
      }
    }
    return _save();
  }

  /// Explicit deletion. There is no automatic age or count based eviction.
  Future<void> delete(String id) {
    if (!loaded) throw StateError('Archive must be loaded before deletion');
    final next = _pending.catchError((Object _) {}).then((_) async {
      final retained = Map<String, Map<String, dynamic>>.of(_entries)
        ..remove(id);
      await preferences.write(_key, _encode(retained, {..._deleted, id}));
      _entries.remove(id);
      _deleted.add(id);
    });
    _pending = next;
    return next;
  }

  String _encode(
    Map<String, Map<String, dynamic>> entries, [
    Set<String>? deleted,
  ]) => jsonEncode({
    'version': 1,
    'owner': ownerId,
    'device': deviceId,
    'entries': entries.values.toList(),
    'deleted': (deleted ?? _deleted).toList(),
  });

  Future<void> retry() {
    if (!loaded) throw StateError('Archive must be loaded before retry');
    return _save();
  }

  Future<void> _save() {
    final next = _pending
        .catchError((Object _) {})
        .then((_) => preferences.write(_key, _encode(_entries)));
    _pending = next;
    return next;
  }
}
