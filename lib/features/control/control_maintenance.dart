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
          Text(
            s.controlMaintenance,
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      labels.actuator(kind),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      s.labelValue(
                        s.controlConfirmed,
                        state?.confirmed == null
                            ? s.unavailable
                            : labels.position(state?.confirmed),
                      ),
                    ),
                    if (state?.commanded != state?.confirmed)
                      Text(
                        s.labelValue(
                          s.requested,
                          labels.position(state?.commanded),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final position in [
                          ActuatorPosition.on,
                          ActuatorPosition.off,
                        ])
                          OutlinedButton(
                            key: ValueKey(
                              'control-${kind.name}-${position.name}',
                            ),
                            onPressed:
                                available &&
                                    manual &&
                                    reactor.batch?.stage ==
                                        BatchStage.processing
                                ? () => _confirm(
                                    context,
                                    s.labelValue(
                                      labels.actuator(kind),
                                      labels.position(position),
                                    ),
                                    () => controller.requestControl(
                                      actuator: kind,
                                      position: position,
                                    ),
                                  )
                                : null,
                            child: Text(labels.position(position)),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
          const Divider(),
          Text(
            s.controlComponents,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (faults.isEmpty) Text(s.controlNoFaults),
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
