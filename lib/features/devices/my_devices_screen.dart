import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/flow_art.dart';
import '../../core/design_system/flow_layout.dart';
import '../../core/design_system/tokens.dart';
import '../../domain/auth.dart';
import '../../domain/devices.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import 'device_management_controller.dart';

class MyDevicesScreen extends StatefulWidget {
  const MyDevicesScreen({
    super.key,
    required this.controller,
    required this.user,
    required this.onAdd,
    required this.onOpen,
    required this.onLogout,
    required this.languageAction,
  });

  final DeviceManagementController controller;
  final UserProfile user;
  final VoidCallback onAdd, onLogout;
  final ValueChanged<String> onOpen;
  final Widget languageAction;

  @override
  State<MyDevicesScreen> createState() => _MyDevicesScreenState();
}

class _MyDevicesScreenState extends State<MyDevicesScreen> {
  String? _detailsId;
  bool _saving = false;
  bool _storageError = false;

  Future<void> _save(Future<void> Function() operation) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    try {
      await operation();
    } catch (_) {
      if (mounted) setState(() => _storageError = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove(ComposterDevice device) async {
    final s = EcoLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => EcoConfirmationDialog(
        title: s.removeDevice,
        message: s.removeDeviceDetail,
        cancelLabel: s.cancelAction,
        confirmLabel: s.removeDevice,
      ),
    );
    if (!mounted || confirmed != true) return;
    await _save(() => widget.controller.remove(device.id));
    if (mounted) setState(() => _detailsId = null);
  }

  Future<void> _rename(ComposterDevice device) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(device.name),
    );
    if (mounted && name != null) {
      await _save(() => widget.controller.rename(device.id, name));
    }
  }

  Widget _status(
    ComposterDevice device,
    MachineSnapshot? snapshot,
    EcoLocalizations s,
  ) {
    if (snapshot?.telemetry == TelemetryStatus.disconnected) {
      return EcoStatusChip(
        status: EcoStatus.disconnected,
        label: s.simulatedOffline,
      );
    }
    if (snapshot != null) {
      return EcoStatusChip(status: EcoStatus.stale, label: s.heldTelemetry);
    }
    return EcoStatusChip(
      status: EcoStatus.simulated,
      label: s.simulatedConnection,
    );
  }

  Widget _summary(ComposterDevice device, EcoLocalizations s) {
    final snapshot = widget.controller.snapshotFor?.call(device.id);
    final time = snapshot?.observedAt ?? device.lastTelemetry;
    return EcoFlowCard(
      children: [
        Text(
          s.labelValue(s.deviceIdLabel, '\u2066${device.id}\u2069'),
          style: EcoType.caption,
        ),
        Text(
          '${s.composterType} · ${device.isDemo ? s.demoDevice : s.deviceSimulation}',
          style: EcoType.caption,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _status(device, snapshot, s),
        ),
        if (time != null)
          Text(
            s.labelValue(
              s.lastTelemetryLabel,
              DateFormat.yMMMd(s.localeName).add_jms().format(time.toLocal()),
            ),
            style: EcoType.caption,
          ),
        if (snapshot != null)
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xxs,
            children: [
              for (final (subsystem, label) in [
                (Subsystem.reactor, s.reactorBatch2),
                (Subsystem.buffer, s.bufferBatch),
              ])
                if (snapshot.subsystems[subsystem]?.batchId case final id?)
                  Chip(
                    label: Text(
                      s.labelValue(label, s.batchIdentifier('\u2066$id\u2069')),
                    ),
                  ),
            ],
          ),
      ],
    );
  }

  Widget _card(ComposterDevice device, EcoLocalizations s) => EcoCard(
    key: ValueKey(device.id),
    child: EcoFlowCard(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: EcoColors.sage,
            foregroundColor: EcoColors.forest,
            child: Icon(
              device.isDemo ? Icons.science_outlined : Icons.memory_outlined,
            ),
          ),
          title: Text(device.name, style: EcoType.section),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => setState(() => _detailsId = device.id),
        ),
        _summary(device, s),
        EcoPrimaryButton(
          label: s.openDashboard,
          onPressed: () => widget.onOpen(device.id),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final s = EcoLocalizations.of(context);
      final devices = widget.controller.devices;
      final device = _detailsId == null
          ? null
          : widget.controller.find(_detailsId!);
      final profileName = widget.user.name;
      final count = MaterialLocalizations.of(
        context,
      ).formatDecimal(devices.length);
      return PopScope(
        canPop: device == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && device != null) setState(() => _detailsId = null);
        },
        child: EcoFlowLayout(
          title: device == null ? s.myDevices : s.deviceDetails,
          actions: [widget.languageAction],
          child: EcoFlowCard(
            children: [
              if (_storageError)
                EcoErrorState(
                  title: s.errorTitle,
                  message: s.storageUnavailable,
                ),
              if (device == null) ...[
                Text(
                  profileName == null
                      ? s.deviceCollection
                      : '${s.profileWelcome} · $profileName',
                  style: EcoType.screenTitle,
                ),
                Text(
                  s.labelValue(s.deviceCountLabel, count),
                  style: EcoType.body,
                ),
                if (devices.isEmpty) ...[
                  const EcoFlowArt(EcoScene.composter),
                  EcoSectionHeader(
                    title: s.firstComposter,
                    subtitle: s.noDevices,
                  ),
                  Text(s.noDevicesDetail),
                ] else ...[
                  Text(s.deviceWorkspace),
                  for (final device in devices) _card(device, s),
                ],
                EcoPrimaryButton(
                  label: s.addDevice,
                  onPressed: _saving ? null : widget.onAdd,
                ),
                if (!devices.any((device) => device.isDemo))
                  EcoCard(
                    child: EcoFlowCard(
                      children: [
                        EcoSectionHeader(
                          title: s.demoDeviceName,
                          subtitle: s.demoExplore,
                        ),
                        EcoSecondaryButton(
                          label: s.addDemoDevice,
                          onPressed: _saving
                              ? null
                              : () => _save(() async {
                                  await widget.controller.addDemo(
                                    s.demoDeviceName,
                                  );
                                }),
                        ),
                      ],
                    ),
                  ),
                TextButton(
                  onPressed: _saving ? null : widget.onLogout,
                  child: Text(s.signOut),
                ),
              ] else ...[
                Text(device.name, style: EcoType.screenTitle),
                _summary(device, s),
                Text(
                  s.labelValue(
                    s.oxygenSymbol,
                    device.capabilities.oxygenInstalled
                        ? s.sensorsAvailable
                        : s.notInstalled,
                  ),
                ),
                EcoPrimaryButton(
                  label: s.openDashboard,
                  onPressed: _saving ? null : () => widget.onOpen(device.id),
                ),
                EcoSecondaryButton(
                  label: s.renameDevice,
                  onPressed: _saving ? null : () => _rename(device),
                ),
                EcoSecondaryButton(
                  label: s.removeDevice,
                  onPressed: _saving ? null : () => _remove(device),
                ),
                TextButton(
                  onPressed: () => setState(() => _detailsId = null),
                  child: Text(s.backAction),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name);
  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.name);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop(_name.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(s.renameDevice),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 60,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
          decoration: InputDecoration(labelText: s.deviceName),
          validator: (value) =>
              value == null || value.trim().isEmpty ? s.requiredField : null,
        ),
      ),
      actions: [
        EcoSecondaryButton(
          label: s.cancelAction,
          onPressed: () => Navigator.of(context).pop(),
        ),
        EcoPrimaryButton(label: s.saveName, onPressed: _save),
      ],
    );
  }
}
