import 'package:flutter/foundation.dart';

import '../../domain/devices.dart';
import '../../domain/machine_models.dart';

class DeviceManagementController extends ChangeNotifier {
  DeviceManagementController(
    this._repository,
    this._ownerId, {
    this.mutate,
    this.onRemoved,
    this.snapshotFor,
  });

  final Future<T> Function<T>(T Function())? mutate;

  Future<T> _change<T>(T Function() action) async {
    final transaction = mutate;
    return transaction == null ? action() : await transaction(action);
  }

  final Future<void> Function(String)? onRemoved;
  final MachineSnapshot? Function(String)? snapshotFor;

  final DeviceRepository _repository;
  final String _ownerId;
  bool _disposed = false;

  List<ComposterDevice> get devices => _repository.list(_ownerId);
  ComposterDevice? find(String id) => _repository.find(_ownerId, id);

  Future<PairingCandidate> discover(String code) => _repository.discover(code);

  Future<ComposterDevice> addDemo(String name) async {
    final device = await _change(() => _repository.addDemo(_ownerId, name));
    if (!_disposed) notifyListeners();
    return device;
  }

  Future<bool> pair(PairingCandidate candidate, String name) async {
    if (_disposed) return false;
    final paired = await _change(() {
      if (_disposed) return false;
      _repository.pair(_ownerId, candidate, name);
      return true;
    });
    if (!_disposed) notifyListeners();
    return paired;
  }

  Future<void> rename(String id, String name) async {
    await _change(() => _repository.rename(_ownerId, id, name));
    if (!_disposed) notifyListeners();
  }

  Future<void> remove(String id) async {
    if (find(id) == null) return;
    await _change(() => _repository.remove(_ownerId, id));
    await onRemoved?.call(id);
    if (!_disposed) notifyListeners();
  }

  void recordTelemetry(
    String id,
    DeviceConnectionState connection,
    DateTime time,
  ) {
    _repository.recordTelemetry(_ownerId, id, connection, time);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
