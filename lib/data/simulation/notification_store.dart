import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../domain/machine_models.dart';
import '../mock/demo_preferences.dart';

class RecordedNotification {
  RecordedNotification({
    required this.id,
    required this.run,
    required this.code,
    required this.time,
    required this.severity,
    this.batch,
    this.stage,
    this.alert = false,
    this.resolvedAt,
    this.read = false,
    this.acknowledged = false,
  });
  final String id, run, code;
  final DateTime time;
  final AlertSeverity severity;
  final String? batch;
  final Subsystem? stage;
  final bool alert;
  DateTime? resolvedAt;
  bool read, acknowledged;
  Map<String, dynamic> toJson() => {
    'id': id,
    'run': run,
    'code': code,
    'time': time.toIso8601String(),
    'severity': severity.name,
    'batch': batch,
    'stage': stage?.name,
    'alert': alert,
    'resolved': resolvedAt?.toIso8601String(),
    'read': read,
    'ack': acknowledged,
  };
  factory RecordedNotification.fromJson(Map<String, dynamic> v) =>
      RecordedNotification(
        id: v['id'] as String,
        run: v['run'] as String,
        code: v['code'] as String,
        time: DateTime.parse(v['time'] as String),
        severity: AlertSeverity.values.byName(v['severity'] as String),
        batch: v['batch'] as String?,
        stage: v['stage'] == null
            ? null
            : Subsystem.values.byName(v['stage'] as String),
        alert: v['alert'] as bool,
        resolvedAt: v['resolved'] == null
            ? null
            : DateTime.parse(v['resolved'] as String),
        read: v['read'] as bool,
        acknowledged: v['ack'] as bool,
      );
}

/// Local inbox built exclusively from recorded evidence. A reset starts a new
/// run; replaying evidence in an existing run preserves read and acknowledgement.
class NotificationStore extends ChangeNotifier {
  NotificationStore({
    required this.owner,
    required this.device,
    this.preferences,
  });
  final String owner, device;
  final DemoPreferences? preferences;
  String get storageKey =>
      'ecocompost.notifications.${Uri.encodeComponent(owner)}.${Uri.encodeComponent(device)}';
  final _rows = <String, RecordedNotification>{};
  final _buffer = <(String, MachineSnapshot)>[];
  final _suppressed = <String>{};
  Future<void> _pending = Future.value();
  bool loaded = false, failed = false, _disposed = false;
  List<RecordedNotification> get entries => List.unmodifiable(
    _rows.values.toList()..sort((a, b) => b.time.compareTo(a.time)),
  );
  int get unread => _rows.values.where((n) => !n.read).length;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    try {
      if (!loaded) {
        final raw = await preferences?.read(storageKey);
        if (raw != null) {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          if (data['version'] != 1 ||
              data['owner'] != owner ||
              data['device'] != device) {
            throw const FormatException('Notification identity mismatch');
          }
          final restored = <String, RecordedNotification>{};
          for (final v in data['entries'] as List) {
            final n = RecordedNotification.fromJson(
              Map<String, dynamic>.from(v as Map),
            );
            if (restored.containsKey(n.id)) {
              throw const FormatException('Duplicate notification');
            }
            restored[n.id] = n;
          }
          final suppressed = (data['suppressed'] as List? ?? const [])
              .cast<String>()
              .toSet();
          _rows.addAll(restored);
          _suppressed.addAll(suppressed);
        }
        loaded = true;
      }
      for (final item in _buffer) {
        _ingest(item.$1, item.$2);
      }
      _buffer.clear();
      await save();
    } catch (_) {
      failed = true;
      _changed();
    }
  }

  void record(String run, MachineSnapshot snapshot) {
    if (snapshot.deviceId != device) throw ArgumentError('Device mismatch');
    if (!loaded) {
      _buffer.add((run, snapshot));
      return;
    }
    if (_ingest(run, snapshot) || failed) save();
  }

  bool _ingest(String run, MachineSnapshot snapshot) {
    final count = _rows.length;
    bool changed = false;
    String id(String type, String source) => jsonEncode([run, type, source]);
    for (final a in snapshot.alerts) {
      final key = id('alert', a.id);
      final n = _rows.putIfAbsent(
        key,
        () => RecordedNotification(
          id: key,
          run: run,
          code: a.code,
          time: a.raisedAt,
          severity: a.severity,
          batch: a.batchId,
          stage: a.subsystem,
          alert: true,
        ),
      );
      if (a.resolvedAt != null && n.resolvedAt != a.resolvedAt) {
        n.resolvedAt = a.resolvedAt;
        changed = true;
      }
    }
    for (final e in snapshot.events) {
      if (e.kind == ProcessEventKind.transition &&
          !const {
            'processing_complete',
            'readiness_verified',
          }.contains(e.reasonCode)) {
        continue;
      }
      final key = id('event', e.id);
      if (_suppressed.contains(key)) continue;
      // Remember mirrored fault events even after the rolling alert window expires.
      if (snapshot.alerts.any(
        (a) =>
            a.code == e.reasonCode &&
            a.batchId == e.batchId &&
            a.raisedAt == e.startedAt,
      )) {
        _suppressed.add(key);
        _rows.remove(key);
        changed = true;
        continue;
      }
      // Keep intermediate command evidence in history, with one terminal inbox notice.
      if (e.kind == ProcessEventKind.command &&
          (e.commandId == null ||
              e.result == CommandStatus.requested ||
              e.result == CommandStatus.acknowledged ||
              e.result == null)) {
        continue;
      }
      // Only recorded, confirmed sensor-driven actions add sensor notices.
      if (e.kind == ProcessEventKind.automaticAction &&
          (e.trigger == null ||
              e.result != CommandStatus.executed ||
              e.actuator?.confirmed != ActuatorPosition.on)) {
        continue;
      }
      _rows.putIfAbsent(
        key,
        () => RecordedNotification(
          id: key,
          run: run,
          code: e.kind == ProcessEventKind.automaticAction
              ? e.actuator?.demands
                        .where((d) => d.reading != null)
                        .firstOrNull
                        ?.reason
                        .name ??
                    e.reasonCode ??
                    e.kind.name
              : e.reasonCode ?? e.kind.name,
          time: e.startedAt,
          severity:
              (e.kind == ProcessEventKind.fault ||
                  e.kind == ProcessEventKind.automaticAction ||
                  (e.kind == ProcessEventKind.command &&
                      e.result != CommandStatus.executed))
              ? AlertSeverity.warning
              : AlertSeverity.information,
          batch: e.batchId,
          stage: e.subsystem,
        ),
      );
    }
    return changed || count != _rows.length;
  }

  Future<void> markRead(String id, [bool value = true]) async {
    _rows[id]?.read = value;
    await save();
  }

  Future<void> acknowledge(String id) async {
    final n = _rows[id];
    if (n?.alert == true) {
      n!.acknowledged = true;
      n.read = true;
    }
    await save();
  }

  Future<void> readAll() async {
    for (final n in _rows.values) {
      n.read = true;
    }
    await save();
  }

  Future<void> save() {
    if (!loaded) return Future.value();
    final next = _pending.then((_) async {
      try {
        await preferences?.write(
          storageKey,
          jsonEncode({
            'version': 1,
            'owner': owner,
            'device': device,
            'entries': _rows.values.map((n) => n.toJson()).toList(),
            'suppressed': _suppressed.toList(),
          }),
        );
        failed = false;
      } catch (_) {
        failed = true;
      }
      _changed();
    });
    _pending = next;
    _changed();
    return next;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
