import '../../domain/devices.dart';
import '../../domain/machine_models.dart';
import 'demo_store.dart';

class MockDeviceRepository implements DeviceRepository {
  MockDeviceRepository({
    this.latency = const Duration(milliseconds: 450),
    this.store,
  });

  final DemoStore? store;
  static const storageKey = 'ecocompost.demo.devices';
  Future<void> _pending = Future.value();
  Future<void> _mutations = Future.value();

  Future<void> restore() async {
    final data = await store?.read(storageKey, limit: 16000);
    if (data == null) return;
    for (final entry in data.entries.take(12)) {
      final row = entry.value;
      if (row is! Map<String, dynamic>) continue;
      final owner = row['owner'];
      final name = row['name'];
      if (owner is! String ||
          !(owner == 'demo' || RegExp(r'^[a-f0-9]{32}$').hasMatch(owner)) ||
          name is! String ||
          name.trim().isEmpty ||
          name.length > 60) {
        continue;
      }
      final demo = entry.key == 'demo-$owner';
      if (!demo && !pairingCodes.contains(entry.key)) continue;
      _devices[entry.key] = ComposterDevice(
        id: entry.key,
        name: name,
        ownership: DeviceOwnership(owner),
        connection: DeviceConnectionState.stale,
        capabilities: DeviceCapabilities(
          oxygenInstalled: row['oxygen'] == true,
        ),
        isDemo: demo,
      );
    }
  }

  Future<T> mutate<T>(T Function() change) {
    final mutation = _mutations.then((_) async {
      final previous = Map<String, ComposterDevice>.of(_devices);
      try {
        final result = change();
        await persist();
        return result;
      } catch (_) {
        _devices
          ..clear()
          ..addAll(previous);
        rethrow;
      }
    });
    _mutations = mutation.then<void>((_) {}, onError: (Object _) {});
    return mutation;
  }

  Future<void> persist() {
    final storage = store;
    if (storage == null) return Future.value();
    final data = {
      for (final device in _devices.values)
        device.id: {
          'owner': device.ownership.ownerId,
          'name': device.name,
          'oxygen': device.capabilities.oxygenInstalled,
        },
    };
    final write = _pending.then(
      (_) => storage.write(storageKey, data, limit: 16000),
    );
    _pending = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  final Duration latency;
  final _devices = <String, ComposterDevice>{};
  static const pairingCodes = ['ECO-001', 'ECO-002', 'ECO-003'];
  static const timeoutCode = 'ECO-TIMEOUT';

  @override
  List<ComposterDevice> list(String ownerId) => [
    for (final device in _devices.values)
      if (device.ownership.ownerId == ownerId) device,
  ];

  @override
  ComposterDevice? find(String ownerId, String id) {
    final device = _devices[id];
    return device?.ownership.ownerId == ownerId ? device : null;
  }

  @override
  Future<PairingCandidate> discover(String code) async {
    await Future<void>.delayed(latency);
    final id = code.trim().toUpperCase();
    if (id == timeoutCode) throw PairingFailure.timeout;
    if (!pairingCodes.contains(id)) throw PairingFailure.invalidCode;
    if (_devices.containsKey(id)) throw PairingFailure.alreadyPaired;
    return PairingCandidate(id);
  }

  @override
  ComposterDevice pair(
    String ownerId,
    PairingCandidate candidate,
    String name,
  ) {
    if (!pairingCodes.contains(candidate.id)) throw PairingFailure.invalidCode;
    if (_devices.containsKey(candidate.id)) throw PairingFailure.alreadyPaired;
    return _devices[candidate.id] = ComposterDevice(
      id: candidate.id,
      name: name,
      ownership: DeviceOwnership(ownerId),
      connection: DeviceConnectionState.connected,
    );
  }

  @override
  ComposterDevice addDemo(String ownerId, String name) {
    final id = 'demo-$ownerId';
    return _devices.putIfAbsent(
      id,
      () => ComposterDevice(
        id: id,
        name: name,
        ownership: DeviceOwnership(ownerId),
        connection: DeviceConnectionState.connected,
        isDemo: true,
      ),
    );
  }

  @override
  void rename(String ownerId, String id, String name) {
    final device = find(ownerId, id);
    if (device != null) _devices[id] = device.copyWith(name: name);
  }

  @override
  void remove(String ownerId, String id) {
    if (find(ownerId, id) != null) _devices.remove(id);
  }

  @override
  void recordTelemetry(
    String ownerId,
    String id,
    DeviceConnectionState connection,
    DateTime time,
  ) {
    final device = find(ownerId, id);
    if (device != null) {
      _devices[id] = device.copyWith(
        connection: connection,
        lastTelemetry: time,
      );
    }
  }
}

class MockProvisioningService implements ProvisioningService {
  const MockProvisioningService({
    this.latency = const Duration(milliseconds: 500),
  });
  final Duration latency;

  static const demoNetwork = 'EcoCompost Demo';
  static const unavailableNetwork = 'EcoCompost Offline';
  static const timeoutNetwork = 'EcoCompost Timeout';
  static const demoPassword = 'compost123';

  @override
  List<String> get networks => const [
    demoNetwork,
    unavailableNetwork,
    timeoutNetwork,
  ];

  @override
  Future<void> connect(String network, String password) async {
    await Future<void>.delayed(latency);
    if (network == timeoutNetwork) throw ProvisioningFailure.timeout;
    if (network != demoNetwork) throw ProvisioningFailure.unavailable;
    if (password != demoPassword) throw ProvisioningFailure.incorrectPassword;
  }
}
