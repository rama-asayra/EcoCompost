import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/mock/demo_preferences.dart';
import '../data/mock/demo_store.dart';
import '../data/mock/mock_auth_repository.dart';
import '../data/mock/mock_device_services.dart';
import '../data/simulation/simulation_controller.dart';
import '../domain/auth.dart';
import '../domain/devices.dart';
import '../domain/machine_models.dart';
import '../features/auth/auth_screen.dart';
import '../features/auth/authentication_controller.dart';
import '../features/dashboard/dashboard.dart';
import '../features/devices/add_device_screen.dart';
import '../features/devices/device_management_controller.dart';
import '../features/devices/my_devices_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/splash_screen.dart';
import '../l10n/eco_localizations.dart';

class EcoApp extends StatefulWidget {
  const EcoApp({
    super.key,
    this.preferences,
    this.authRepository,
    this.deviceRepository,
    this.provisioning,
  });

  final DemoPreferences? preferences;
  final AuthRepository? authRepository;
  final DeviceRepository? deviceRepository;
  final ProvisioningService? provisioning;

  @override
  State<EcoApp> createState() => _EcoAppState();
}

class _EcoAppState extends State<EcoApp> with WidgetsBindingObserver {
  static const _onboardingKey = 'ecocompost.onboarding.complete';
  static const _languageKey = 'ecocompost.language';

  late final _preferences = widget.preferences ?? LocalDemoPreferences();
  late final _auth = AuthenticationController(
    widget.authRepository ?? MockAuthRepository(_preferences),
  );
  late final _store = DemoStore(_preferences);
  late final _repository =
      widget.deviceRepository ?? MockDeviceRepository(store: _store);
  late final _provisioning =
      widget.provisioning ?? const MockProvisioningService();
  final _simulations = <(String, String), SimulationController>{};
  final _writes = <(String, String), Future<void>>{};
  final _navigator = GlobalKey<NavigatorState>();
  DeviceManagementController? _devices;
  String? _ownerId, _deviceId;
  bool _initialized = false;
  bool _loadingDevices = false;
  bool _onboarded = false;
  bool _adding = false;
  bool _ar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth.addListener(_authChanged);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      final preferences = await Future.wait([
        _preferences.read(_onboardingKey),
        _preferences.read(_languageKey),
      ]);
      if (!mounted) return;
      _onboarded = preferences[0] == 'true';
      _ar = preferences[1] == 'ar';
    } catch (_) {
      // Onboarding can retry the local write if platform storage recovers.
    }
    if (!mounted) return;
    final repository = _repository;
    if (repository is MockDeviceRepository) {
      try {
        await repository.restore();
      } catch (_) {
        _storageMessage();
      }
    }
    if (!mounted) return;
    await _auth.restore();
    if (mounted) setState(() => _initialized = true);
  }

  void _authChanged() {
    final state = _auth.state;
    final owner = state is SignedIn ? state.session.user.id : null;
    if (_ownerId != owner) {
      _pauseDashboard();
      _devices?.dispose();
      _ownerId = owner;
      final repository = _repository;
      _devices = owner == null
          ? null
          : DeviceManagementController(
              repository,
              owner,
              mutate: repository is MockDeviceRepository
                  ? repository.mutate
                  : null,
              onRemoved: (id) => _removeSimulation((owner, id)),
              snapshotFor: (id) => _simulations[(owner, id)]?.snapshot,
            );
      _loadingDevices = owner != null;
      if (owner != null) unawaited(_restoreSimulations(owner));
      _adding = false;
      // An expired session can have a device dialog or showcase route open.
      _navigator.currentState?.popUntil((route) => route.isFirst);
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _auth.checkExpiration();
  }

  Future<bool> _completeOnboarding() async {
    try {
      await _preferences.write(_onboardingKey, 'true');
      if (mounted) setState(() => _onboarded = true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _toggleLanguage() async {
    setState(() => _ar = !_ar);
    try {
      await _preferences.write(_languageKey, _ar ? 'ar' : 'en');
    } catch (_) {
      _storageMessage();
    }
  }

  void _storageMessage() {
    final context = _navigator.currentContext;
    if (!mounted || context == null) return;
    final strings = EcoLocalizations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(strings.storageUnavailable)));
  }

  Future<void> _logout() async {
    if (!await _auth.logout()) _storageMessage();
  }

  String _checkpointKey((String, String) key) =>
      'ecocompost.sim.${key.$1}.${key.$2}';

  Future<void> _restoreSimulations(String owner) async {
    try {
      await Future.wait([
        for (final device in _repository.list(owner))
          _restoreSimulation(owner, device),
      ]);
    } catch (_) {
      _storageMessage();
    } finally {
      if (mounted && _ownerId == owner) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _restoreSimulation(String owner, ComposterDevice device) async {
    final key = (owner, device.id);
    if (_simulations.containsKey(key)) return;
    final data = await _store.read(_checkpointKey(key));
    if (!mounted || _ownerId != owner || data == null) return;
    final simulation = _createSimulation(key, device, data);
    if (simulation.restored) {
      _simulations[key] = simulation;
    } else {
      simulation.dispose();
    }
  }

  SimulationController _createSimulation(
    (String, String) key,
    ComposterDevice device, [
    Map<String, dynamic>? checkpoint,
  ]) {
    final simulation = SimulationController(
      deviceId: device.id,
      capabilities: device.capabilities,
      active: false,
      checkpoint: checkpoint,
      archivePreferences: _preferences,
      archiveOwnerId: key.$1,
    );
    // Replaying the repository's initial stream value should not rewrite a checkpoint.
    MachineSnapshot last = simulation.snapshot;
    var lastSpeed = simulation.speed;
    var lastRunning = simulation.running;
    simulation.addListener(() {
      if (identical(last, simulation.snapshot) &&
          lastSpeed == simulation.speed &&
          lastRunning == simulation.running) {
        return;
      }
      last = simulation.snapshot;
      lastSpeed = simulation.speed;
      lastRunning = simulation.running;
      _saveSimulation(key, simulation);
    });
    return simulation;
  }

  void _saveSimulation((String, String) key, SimulationController simulation) {
    _queueCheckpoint(
      key,
      () => _store.write(_checkpointKey(key), simulation.checkpoint()),
    );
  }

  Future<void> _queueCheckpoint(
    (String, String) key,
    Future<void> Function() operation,
  ) {
    final pending = (_writes[key] ?? Future<void>.value())
        .then((_) => operation())
        .catchError((Object _) => _storageMessage());
    _writes[key] = pending;
    unawaited(
      pending.whenComplete(() {
        if (identical(_writes[key], pending)) _writes.remove(key);
      }),
    );
    return pending;
  }

  Future<void> _removeSimulation((String, String) key) async {
    _simulations.remove(key)?.dispose();
    await _queueCheckpoint(
      key,
      () => _preferences.write(_checkpointKey(key), null),
    );
  }

  void _openDashboard(String id) {
    _auth.checkExpiration();
    final device = _devices?.find(id);
    if (device == null) return;
    _adding = false;
    _pauseDashboard();
    final simulation = _simulations.putIfAbsent((
      _ownerId!,
      id,
    ), () => _createSimulation((_ownerId!, id), device));
    simulation.setActive(true);
    _saveSimulation((_ownerId!, id), simulation);
    setState(() => _deviceId = id);
  }

  void _pauseDashboard() {
    final id = _deviceId;
    final simulation = _simulations[(_ownerId, id)];
    if (id != null && simulation != null) {
      final snapshot = simulation.snapshot;
      simulation.setActive(false);
      _saveSimulation((_ownerId!, id), simulation);
      _devices?.recordTelemetry(id, switch (snapshot.telemetry) {
        TelemetryStatus.live => DeviceConnectionState.connected,
        TelemetryStatus.stale => DeviceConnectionState.stale,
        TelemetryStatus.disconnected => DeviceConnectionState.disconnected,
      }, snapshot.observedAt);
    }
    _deviceId = null;
  }

  void _exitDeviceFlow() {
    setState(() {
      _pauseDashboard();
      _adding = false;
    });
  }

  Widget _screen(BuildContext context) {
    if (!_initialized) return const SplashScreen();
    final s = EcoLocalizations.of(context);
    final languageAction = TextButton(
      onPressed: _toggleLanguage,
      child: Text(_ar ? s.switchToEnglish : s.switchToArabic),
    );
    if (!_onboarded) {
      return OnboardingScreen(
        onComplete: _completeOnboarding,
        languageAction: languageAction,
      );
    }
    final state = _auth.state;
    if (state is! SignedIn) {
      return AuthScreen(
        controller: _auth,
        languageAction: languageAction,
        demoEmail:
            widget.authRepository == null ||
                widget.authRepository is MockAuthRepository
            ? MockAuthRepository.demoEmail
            : '',
        demoPassword:
            widget.authRepository == null ||
                widget.authRepository is MockAuthRepository
            ? MockAuthRepository.demoPassword
            : '',
      );
    }
    if (_loadingDevices) return const SplashScreen();
    final devices = _devices!;
    final device = _deviceId == null ? null : devices.find(_deviceId!);
    if (device != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _exitDeviceFlow();
        },
        child: Dashboard(
          key: ValueKey((_ownerId, device.id)),
          ar: _ar,
          toggle: _toggleLanguage,
          controller: _simulations[(_ownerId, device.id)]!,
          deviceName: device.name,
          userName: state.session.user.name,
          deviceId: device.id,
          onSwitchDevice: _exitDeviceFlow,
          onLogout: _logout,
        ),
      );
    }
    if (_adding) {
      return AddDeviceScreen(
        devices: devices,
        provisioning: _provisioning,
        onClose: _exitDeviceFlow,
        onOpen: _openDashboard,
      );
    }
    return MyDevicesScreen(
      key: ValueKey(_ownerId),
      controller: devices,
      user: state.session.user,
      onAdd: () => setState(() => _adding = true),
      onOpen: _openDashboard,
      onLogout: _logout,
      languageAction: languageAction,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_authChanged);
    _auth.dispose();
    _devices?.dispose();
    for (final simulation in _simulations.values) {
      simulation.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = Locale(_ar ? 'ar' : 'en');
    return MaterialApp(
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: EcoLocalizations.supportedLocales,
      localizationsDelegates: EcoLocalizations.localizationsDelegates,
      onGenerateTitle: (context) => EcoLocalizations.of(context).appName,
      theme: buildEcoTheme(locale: locale),
      home: Builder(builder: _screen),
    );
  }
}
