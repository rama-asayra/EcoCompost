import 'package:flutter/material.dart';
import '../../core/design_system/components.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import '../reactor/reactor_labels.dart';
import '../reactor/reactor_overview.dart';

class ControlMaintenance extends StatelessWidget {
  const ControlMaintenance({super.key, required this.controller});
  final SimulationController controller;

  Future<void> _confirm(
    BuildContext context,
    String title,
    VoidCallback send, {
    String? detail,
  }) async {
    final s = EcoLocalizations.of(context);
    final device = controller.snapshot.deviceId;
    controller.dismissControlFeedback();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail ?? s.controlConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancelAction),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.confirmAction),
          ),
        ],
      ),
    );
    if (accepted == true &&
        context.mounted &&
        device == controller.snapshot.deviceId &&
        !controller.isHeld &&
        !controller.controlPending) {
      send();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final snapshot = controller.snapshot;
    final manual = snapshot.operatingMode == OperatingMode.manual;
    final available =
        !controller.isHeld &&
        snapshot.telemetry == TelemetryStatus.live &&
        !controller.controlPending;
    final reactor = ReactorOverview(snapshot, held: controller.isHeld);
    final command = controller.controlCommand;
    final faults = snapshot.alerts.where((a) => a.resolvedAt == null);
    return EcoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.controlNotice),
          if (controller.isHeld)
            Text(s.heldTelemetry)
          else if (snapshot.telemetry != TelemetryStatus.live)
            Text(
              snapshot.telemetry == TelemetryStatus.stale
                  ? s.staleTelemetry
                  : s.deviceDisconnected,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final mode in OperatingMode.values)
                ChoiceChip(
                  label: Text(
                    mode == OperatingMode.manual
                        ? s.controlManual
                        : s.controlAutomatic,
                  ),
                  selected: snapshot.operatingMode == mode,
                  onSelected: available && snapshot.operatingMode != mode
                      ? (_) => _confirm(
                          context,
                          mode == OperatingMode.manual
                              ? s.controlManual
                              : s.controlAutomatic,
                          () => controller.requestControl(mode: mode),
                          detail: mode == OperatingMode.manual
                              ? s.controlEnterManual
                              : s.controlReturnAuto,
                        )
                      : null,
                ),
            ],
          ),
          if (manual && reactor.batch?.stage != BatchStage.processing)
            Text(
              reactor.batch?.stage == BatchStage.processed
                  ? s.controlProcessingEnded
                  : s.controlNeedsProcessing,
            ),
          if (controller.commandResult case final result?
              when command?.id == result.commandId) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (command?.mode case final mode?)
                  mode == OperatingMode.manual
                      ? s.controlManual
                      : s.controlAutomatic,
                if (command?.actuator case final kind?)
                  s.labelValue(
                    labels.actuator(kind),
                    labels.position(command?.position),
                  ),
                s.labelValue(
                  switch (result.status) {
                    CommandStatus.requested ||
                    CommandStatus.acknowledged => s.controlPending,
                    CommandStatus.executed => s.controlConfirmed,
                    _ => commandLabel(result.status, s),
                  },
                  result.reasonCode == null
                      ? labels.clock(result.updatedAt)
                      : simulationLabel(result.reasonCode!, s),
                ),
              ].join(' \u00b7 '),
              key: const ValueKey('control-result'),
            ),
          ],
          for (final kind in ActuatorKind.values) ...[
            const Divider(),
            Builder(
              builder: (context) {
                final state = snapshot.actuators
                    .where((a) => a.kind == kind)
                    .firstOrNull;
                return SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  key: ValueKey('control-${kind.name}'),
                  title: Text(labels.actuator(kind)),
                  subtitle: Text(
                    [
                      s.labelValue(
                        s.controlConfirmed,
                        state?.confirmed == null
                            ? s.unavailable
                            : labels.position(state?.confirmed),
                      ),
                      if (state?.commanded != state?.confirmed)
                        s.labelValue(
                          s.controlPending,
                          labels.position(state?.commanded),
                        ),
                    ].join(' · '),
                  ),
                  value: state?.confirmed == ActuatorPosition.on,
                  onChanged:
                      available &&
                          manual &&
                          state?.confirmed != null &&
                          state?.commanded == state?.confirmed &&
                          reactor.batch?.stage == BatchStage.processing
                      ? (enabled) {
                          final position = enabled
                              ? ActuatorPosition.on
                              : ActuatorPosition.off;
                          _confirm(
                            context,
                            s.labelValue(
                              labels.actuator(kind),
                              labels.position(position),
                            ),
                            () => controller.requestControl(
                              actuator: kind,
                              position: position,
                            ),
                          );
                        }
                      : null,
                );
              },
            ),
          ],
          const Divider(),
          Text(
            s.controlComponents,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (faults.isEmpty &&
              !snapshot.subsystems.values.any(
                (stage) => stage.state == OperatingState.fault,
              ))
            Text(s.controlNoFaults),
          if (reactor.batch?.stage != BatchStage.processing)
            Text(s.controlEmptyTesting),
          if (!reactor.recorded &&
              reactor.channels.every(
                (channel) => reactor.current(channel)?.value != null,
              ))
            Text(s.controlSensorsHealthy),
          for (final fault in faults)
            Text(s.labelValue(s.faultStatus, simulationLabel(fault.code, s))),
          for (final stage in snapshot.subsystems.values.where(
            (stage) => stage.state == OperatingState.fault,
          ))
            Text(
              s.labelValue(
                labels.subsystem(stage.subsystem),
                simulationLabel(stage.reasonCode ?? '', s),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final channel in reactor.channels)
                if (reactor.recorded || reactor.current(channel)?.value == null)
                  Chip(
                    avatar: Icon(
                      reactor.current(channel)?.value == null
                          ? Icons.warning_amber
                          : Icons.check_circle_outline,
                      size: 18,
                    ),
                    label: Text(
                      s.labelValue(
                        reactorChannelLabel(channel, s),
                        controller.isHeld ||
                                snapshot.telemetry != TelemetryStatus.live
                            ? s.heldTelemetry
                            : reactor.current(channel)?.value == null
                            ? s.unavailable
                            : s.sensorsAvailable,
                      ),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
