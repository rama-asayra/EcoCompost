import 'machine_models.dart';

enum DeviceConnectionState { connected, disconnected, stale }

class DeviceOwnership {
  const DeviceOwnership(this.ownerId);
  final String ownerId;
}

class ComposterDevice {
  const ComposterDevice({
    required this.id,
    required this.name,
    required this.ownership,
    required this.connection,
    this.capabilities = const DeviceCapabilities(),
    this.lastTelemetry,
    this.isDemo = false,
  });

  final String id, name;
  final DeviceOwnership ownership;
  final DeviceConnectionState connection;
  final DeviceCapabilities capabilities;
  final DateTime? lastTelemetry;
  final bool isDemo;

  ComposterDevice copyWith({
    String? name,
    DeviceConnectionState? connection,
    DateTime? lastTelemetry,
  }) => ComposterDevice(
    id: id,
    name: name ?? this.name,
    ownership: ownership,
    connection: connection ?? this.connection,
    capabilities: capabilities,
    lastTelemetry: lastTelemetry ?? this.lastTelemetry,
    isDemo: isDemo,
  );
}

enum PairingFailure { invalidCode, alreadyPaired, timeout }

class PairingCandidate {
  const PairingCandidate(this.id);
  final String id;
}

abstract interface class DeviceRepository {
  List<ComposterDevice> list(String ownerId);
  ComposterDevice? find(String ownerId, String id);
  Future<PairingCandidate> discover(String code);
  ComposterDevice pair(String ownerId, PairingCandidate candidate, String name);
  ComposterDevice addDemo(String ownerId, String name);
  void rename(String ownerId, String id, String name);
  void remove(String ownerId, String id);
  void recordTelemetry(
    String ownerId,
    String id,
    DeviceConnectionState connection,
    DateTime time,
  );
}

enum ProvisioningFailure { incorrectPassword, unavailable, timeout }

abstract interface class ProvisioningService {
  List<String> get networks;
  Future<void> connect(String network, String password);
}
