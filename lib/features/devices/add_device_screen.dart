import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/flow_layout.dart';
import '../../core/design_system/flow_art.dart';
import '../../core/design_system/tokens.dart';
import '../../data/mock/mock_device_services.dart';
import '../../domain/devices.dart';
import '../../l10n/eco_localizations.dart';
import 'device_management_controller.dart';

enum _PairStep { discovery, confirm, wifi, success }

class AddDeviceScreen extends StatefulWidget {
  const AddDeviceScreen({
    super.key,
    required this.devices,
    required this.provisioning,
    required this.onClose,
    required this.onOpen,
  });

  final DeviceManagementController devices;
  final ProvisioningService provisioning;
  final VoidCallback onClose;
  final ValueChanged<String> onOpen;

  @override
  State<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends State<AddDeviceScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _network = TextEditingController();
  final _password = TextEditingController();
  _PairStep _step = _PairStep.discovery;
  PairingCandidate? _candidate;
  PairingFailure? _pairingError;
  ProvisioningFailure? _wifiError;
  bool _busy = false;
  bool _storageError = false;
  bool _closed = false;
  bool get _canUpdate => mounted && !_closed;

  void _close() {
    _closed = true;
    _password.clear();
    widget.onClose();
  }

  bool _manual = false;
  bool _showQr = false;
  String? _selectedNetwork;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _network.dispose();
    _password.dispose();
    super.dispose();
  }

  void _move(_PairStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _pairingError = null;
      _wifiError = null;
    });
  }

  Future<void> _discover() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _pairingError = null;
    });
    try {
      final candidate = await widget.devices.discover(_code.text);
      if (!_canUpdate) return;
      _candidate = candidate;
      _move(_PairStep.confirm);
    } on PairingFailure catch (failure) {
      if (_canUpdate) setState(() => _pairingError = failure);
    } finally {
      if (_canUpdate) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final network = _manual ? _network.text.trim() : _selectedNetwork!;
    final password = _password.text;
    _password.clear();
    setState(() {
      _busy = true;
      _wifiError = null;
      _pairingError = null;
      _storageError = false;
    });
    try {
      await widget.provisioning.connect(network, password);
      if (!_canUpdate) return;
      final paired = await widget.devices.pair(_candidate!, _name.text.trim());
      if (_canUpdate && paired) {
        _move(_PairStep.success);
      }
    } on ProvisioningFailure catch (failure) {
      if (_canUpdate) setState(() => _wifiError = failure);
    } on PairingFailure catch (failure) {
      if (_canUpdate) {
        _move(_PairStep.discovery);
        setState(() => _pairingError = failure);
      }
    } catch (_) {
      if (_canUpdate) setState(() => _storageError = true);
    } finally {
      if (_canUpdate) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final error = _storageError
        ? s.storageUnavailable
        : switch (_pairingError) {
            PairingFailure.invalidCode => s.invalidDeviceCode,
            PairingFailure.alreadyPaired => s.deviceAlreadyPaired,
            PairingFailure.timeout => s.pairingTimeout,
            null => switch (_wifiError) {
              ProvisioningFailure.incorrectPassword => s.wrongWifiPassword,
              ProvisioningFailure.unavailable => s.wifiUnavailable,
              ProvisioningFailure.timeout => s.wifiTimeout,
              null => null,
            },
          };
    final errorTitle = _storageError
        ? s.storageUnavailable
        : switch (_pairingError) {
            PairingFailure.invalidCode => s.invalidDeviceCodeTitle,
            PairingFailure.alreadyPaired => s.deviceAlreadyPairedTitle,
            PairingFailure.timeout => s.pairingTimeout,
            null => s.wifiSetup,
          };
    final fields = switch (_step) {
      _PairStep.discovery => _discovery(s),
      _PairStep.confirm => _confirm(s),
      _PairStep.wifi => _wifi(s),
      _PairStep.success => [
        const EcoFlowArt(EcoScene.success),
        EcoStatusChip(status: EcoStatus.completed, label: s.wifiSuccess),
        EcoSectionHeader(
          title: s.pairingSuccess,
          subtitle: s.pairingSuccessDetail,
        ),
        Text(_name.text.trim(), style: EcoType.section),
        Text(s.labelValue(s.deviceIdLabel, '\u2066${_candidate!.id}\u2069')),
        EcoStatusChip(
          status: EcoStatus.simulated,
          label: s.simulatedConnection,
        ),
        EcoPrimaryButton(
          label: s.openDashboard,
          onPressed: () => widget.onOpen(_candidate!.id),
        ),
        EcoSecondaryButton(label: s.backToDevices, onPressed: _close),
      ],
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: EcoFlowLayout(
        title: s.addDevice,
        child: Form(
          key: _form,
          child: EcoFlowCard(
            children: [
              _progress(s),
              if (error != null)
                EcoErrorState(title: errorTitle, message: error),
              ...fields,
              if (_busy)
                EcoLoadingState(
                  label: _step == _PairStep.wifi
                      ? s.wifiConnecting
                      : s.discoveringDevice,
                ),
              if (_step != _PairStep.success)
                EcoSecondaryButton(label: s.cancelAction, onPressed: _close),
            ],
          ),
        ),
      ),
    );
  }

  Widget _progress(EcoLocalizations s) {
    final current = switch (_step) {
      _PairStep.discovery || _PairStep.confirm => 0,
      _PairStep.wifi => 1,
      _PairStep.success => 2,
    };
    final number = MaterialLocalizations.of(context);
    return Wrap(
      spacing: EcoSpace.xs,
      runSpacing: EcoSpace.xxs,
      children: [
        for (final (i, label) in [s.pairStep, s.wifiStep, s.finishStep].indexed)
          EcoStatusChip(
            status: i < current || _step == _PairStep.success
                ? EcoStatus.completed
                : i == current
                ? EcoStatus.active
                : EcoStatus.waiting,
            label: '${number.formatDecimal(i + 1)} · $label',
          ),
      ],
    );
  }

  List<Widget> _discovery(EcoLocalizations s) => [
    const EcoFlowArt(EcoScene.pairing),
    EcoSectionHeader(title: s.pairStep, subtitle: s.pairIntro),
    EcoSecondaryButton(
      label: s.qrPreview,
      onPressed: _busy ? null : () => setState(() => _showQr = !_showQr),
    ),
    if (_showQr) ...[
      Text(s.qrPreviewDetail),
      TextButton(
        onPressed: _busy
            ? null
            : () => _code.text = MockDeviceRepository.pairingCodes.first,
        child: Text(s.useSampleCode),
      ),
    ],
    TextFormField(
      key: const ValueKey('pairing-code'),
      controller: _code,
      enabled: !_busy,
      textCapitalization: TextCapitalization.characters,
      textDirection: TextDirection.ltr,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _discover(),
      decoration: InputDecoration(
        labelText: s.manualCode,
        prefixIcon: const Icon(Icons.pin_outlined),
      ),
      validator: (value) =>
          value == null || value.trim().isEmpty ? s.requiredField : null,
    ),
    EcoPrimaryButton(
      label: _pairingError == null ? s.discoverDevice : s.retryAction,
      onPressed: _busy ? null : _discover,
    ),
    EcoCard(
      child: EcoSectionHeader(
        title: s.devicePairing,
        subtitle: s.pairingCodeHint,
      ),
    ),
    TextButton(onPressed: _close, child: Text(s.backAction)),
  ];

  List<Widget> _confirm(EcoLocalizations s) => [
    const EcoFlowArt(EcoScene.composter),
    EcoSectionHeader(
      title: s.pairingDiscovered,
      subtitle: s.labelValue(s.deviceIdLabel, _candidate!.id),
    ),
    Text(s.composterType, style: EcoType.caption),
    TextFormField(
      key: const ValueKey('pairing-name'),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      controller: _name,
      maxLength: 60,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: s.deviceName),
      validator: (value) =>
          value == null || value.trim().isEmpty ? s.requiredField : null,
    ),
    EcoPrimaryButton(
      label: s.confirmPairing,
      onPressed: () {
        if (_form.currentState!.validate()) _move(_PairStep.wifi);
      },
    ),
    TextButton(
      onPressed: () => _move(_PairStep.discovery),
      child: Text(s.backAction),
    ),
  ];

  String _networkLabel(String network, EcoLocalizations s) => switch (network) {
    MockProvisioningService.demoNetwork => s.wifiDemoNetwork,
    MockProvisioningService.unavailableNetwork => s.wifiOfflineNetwork,
    MockProvisioningService.timeoutNetwork => s.wifiTimeoutNetwork,
    _ => network,
  };

  List<Widget> _wifi(EcoLocalizations s) => [
    const EcoFlowArt(EcoScene.wifi, compact: true),
    Text(s.labelValue(s.deviceName, _name.text.trim()), style: EcoType.card),
    EcoSectionHeader(title: s.wifiSetup, subtitle: s.wifiPrivacy),
    if (_manual)
      TextFormField(
        key: const ValueKey('wifi-manual-network'),
        controller: _network,
        enabled: !_busy,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: s.networkName),
        validator: (value) =>
            value == null || value.trim().isEmpty ? s.requiredField : null,
      )
    else
      DropdownButtonFormField<String>(
        initialValue: _selectedNetwork,
        isExpanded: true,
        decoration: InputDecoration(labelText: s.wifiNetwork),
        items: [
          for (final network in widget.provisioning.networks)
            DropdownMenuItem(
              value: network,
              child: Text(
                _networkLabel(network, s),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: _busy
            ? null
            : (value) => setState(() => _selectedNetwork = value),
        validator: (value) => value == null ? s.requiredField : null,
      ),
    TextButton(
      onPressed: _busy ? null : () => setState(() => _manual = !_manual),
      child: Text(_manual ? s.wifiNetwork : s.manualNetwork),
    ),
    EcoPasswordField(
      key: const ValueKey('wifi-password'),
      controller: _password,
      enabled: !_busy,
      label: s.passwordLabel,
      showLabel: s.showPassword,
      hideLabel: s.hidePassword,
      validator: (value) =>
          value == null || value.isEmpty ? s.requiredField : null,
      onSubmitted: _connect,
    ),
    EcoPrimaryButton(
      label: _wifiError == null ? s.connectWifi : s.retryAction,
      onPressed: _busy ? null : _connect,
    ),
    TextButton(
      onPressed: _busy
          ? null
          : () {
              _password.clear();
              _move(_PairStep.confirm);
            },
      child: Text(s.backAction),
    ),
  ];
}
