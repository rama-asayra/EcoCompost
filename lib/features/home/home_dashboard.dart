import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import 'home_overview.dart';

enum HomeShortcut { process, reactor, history, notifications }

EcoStatusChip telemetryChip(HomeOverview overview, EcoLocalizations s) {
  final simulated = overview.snapshot.source == DataSource.simulated;
  final (status, label) = switch (overview.telemetry) {
    HomeTelemetry.live =>
      simulated
          ? (EcoStatus.simulated, s.simulatedTelemetryLive)
          : (EcoStatus.live, s.homeLiveHardware),
    HomeTelemetry.recorded => (
      EcoStatus.stale,
      simulated ? s.heldTelemetry : s.homeRecordedHardware,
    ),
    HomeTelemetry.stale => (EcoStatus.stale, s.staleTelemetry),
    HomeTelemetry.disconnected => (
      EcoStatus.disconnected,
      simulated ? s.simulatedOffline : s.deviceDisconnected,
    ),
    HomeTelemetry.unavailable => (EcoStatus.unavailable, s.homeNoTelemetry),
  };
  return EcoStatusChip(status: status, label: label);
}

class DashboardTelemetryHeader extends StatelessWidget {
  const DashboardTelemetryHeader({
    super.key,
    required this.overview,
    required this.deviceId,
  });

  final HomeOverview overview;
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return EcoCard(
      padding: const EdgeInsets.all(EcoSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: EcoSpace.sm,
            runSpacing: EcoSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.labelValue(s.deviceIdLabel, '\u2066$deviceId\u2069'),
                style: EcoType.card,
              ),
              telemetryChip(overview, s),
            ],
          ),
          const SizedBox(height: EcoSpace.xxs),
          if (overview.telemetry != HomeTelemetry.unavailable)
            Text(
              s.lastReadingAt(
                MachinePresentation(s).clock(overview.snapshot.observedAt),
              ),
              style: EcoType.caption,
            ),
          if (overview.snapshot.source == DataSource.simulated &&
              overview.telemetry != HomeTelemetry.live)
            Text(s.simulationNotConnectedToHardware, style: EcoType.caption),
        ],
      ),
    );
  }
}

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({
    super.key,
    required this.overview,
    required this.schematic,
    required this.sensorBuilder,
    required this.onNavigate,
    required this.onStage,
    this.userName,
  });

  final HomeOverview overview;
  final Widget schematic;
  final Widget Function(String sensorId, String label) sensorBuilder;
  final ValueChanged<HomeShortcut> onNavigate;
  final ValueChanged<Subsystem> onStage;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final warnings = _warnings(overview, labels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Hero(
          overview: overview,
          labels: labels,
          warning: warnings.firstOrNull,
          userName: userName,
        ),
        const SizedBox(height: EcoSpace.sm),
        _Shortcuts(onNavigate: onNavigate),
        const SizedBox(height: EcoSpace.lg),
        EcoSectionHeader(title: s.homeBatchHeading),
        EcoGrid(
          maxColumns: 2,
          children: [
            _BatchCard(
              overview: overview,
              labels: labels,
              subsystem: Subsystem.buffer,
            ),
            _BatchCard(
              overview: overview,
              labels: labels,
              subsystem: Subsystem.reactor,
            ),
          ],
        ),
        const SizedBox(height: EcoSpace.lg),
        schematic,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            icon: const Icon(Icons.account_tree_outlined),
            onPressed: () => onNavigate(HomeShortcut.process),
            label: Text(s.viewAllProcesses),
          ),
        ),
        const SizedBox(height: EcoSpace.lg),
        EcoSectionHeader(title: s.homeReactorConditions),
        EcoGrid(
          maxColumns: 2,
          children: [
            sensorBuilder('temperature-1', s.temperatureProbe1),
            sensorBuilder('temperature-2', s.temperatureProbe2),
            sensorBuilder('moisture', s.moisture),
            sensorBuilder('ammonia', s.ammoniaSymbol),
            sensorBuilder('reactor-weight', s.reactorWeight),
            if (overview.snapshot.capabilities.oxygenInstalled)
              sensorBuilder('oxygen', s.oxygenSymbol),
          ],
        ),
        if (!overview.snapshot.capabilities.oxygenInstalled)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: EcoSpace.xs,
              start: EcoSpace.xxs,
            ),
            child: Text(
              s.labelValue(s.oxygenSymbol, s.notInstalled),
              style: EcoType.caption,
            ),
          ),
        const SizedBox(height: EcoSpace.lg),
        _Activity(overview: overview, labels: labels, onStage: onStage),
        const SizedBox(height: EcoSpace.lg),
        _Attention(overview: overview, labels: labels, warnings: warnings),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.overview,
    required this.labels,
    required this.warning,
    this.userName,
  });
  final HomeOverview overview;
  final MachinePresentation labels;
  final _Warning? warning;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final status = overview.machineStatus;
    final headline = switch (status) {
      OperatingState.active => s.homeWorking,
      OperatingState.waiting => s.waitingStatus,
      OperatingState.idle => s.idle,
      OperatingState.blocked => s.interlocked,
      OperatingState.fault => s.faultStatus,
      OperatingState.completed => s.completedStatus,
      OperatingState.unavailable => s.homeNoTelemetry,
    };
    final active = {
      for (final stage in overview.running)
        simulationLabel(stage.reasonCode ?? '', s),
      for (final actuator in overview.activeActuators)
        if (actuator.confirmed == ActuatorPosition.on)
          labels.actuator(actuator.kind),
    };
    final pending = overview.activeActuators.any(overview.pending);
    final fallback = overview.operations.firstOrNull;
    final summary = active.isNotEmpty
        ? active.take(3).join(' · ')
        : pending
        ? s.pendingConfirmation
        : fallback != null
        ? simulationLabel(fallback.reasonCode ?? '', s)
        : s.homeIdleDetail;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(EcoSpace.radius),
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [EcoColors.forest, EcoColors.ink],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(EcoSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              userName == null || userName!.trim().isEmpty
                  ? s.profileWelcome
                  : s.homeGreeting(userName!),
              style: EcoType.body.copyWith(color: EcoColors.sage),
            ),
            const SizedBox(height: EcoSpace.xs),
            Text(
              overview.telemetry == HomeTelemetry.live
                  ? s.homeMachineStatus
                  : s.homeRecordedActivity,
              style: EcoType.caption.copyWith(color: EcoColors.sage),
            ),
            const SizedBox(height: EcoSpace.xxs),
            Semantics(
              header: true,
              child: Text(
                headline,
                style: EcoType.screenTitle.copyWith(color: EcoColors.surface),
              ),
            ),
            const SizedBox(height: EcoSpace.xs),
            Text(summary, style: EcoType.body.copyWith(color: EcoColors.cream)),
            const SizedBox(height: EcoSpace.md),
            Wrap(
              spacing: EcoSpace.xs,
              runSpacing: EcoSpace.xs,
              children: [
                EcoStatusChip(
                  status: overview.activeBatchCount == 0
                      ? EcoStatus.idle
                      : EcoStatus.active,
                  label: s.labelValue(
                    s.homeActiveBatches,
                    labels.number(overview.activeBatchCount.toDouble(), 0),
                  ),
                ),
                if (warning case final value?)
                  EcoStatusChip(status: value.status, label: value.title),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.onNavigate});
  final ValueChanged<HomeShortcut> onNavigate;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return EcoGrid(
      maxColumns: 2,
      children: [
        for (final (destination, label, icon) in [
          (
            HomeShortcut.process,
            s.homeHomeShortcut,
            Icons.account_tree_outlined,
          ),
          (
            HomeShortcut.reactor,
            s.homeOpenReactor,
            Icons.monitor_heart_outlined,
          ),
          (HomeShortcut.history, s.homeOpenHistory, Icons.history),
          (
            HomeShortcut.notifications,
            s.homeOpenNotifications,
            Icons.notifications_outlined,
          ),
        ])
          OutlinedButton.icon(
            onPressed: () => onNavigate(destination),
            icon: Icon(icon, size: 18),
            label: Text(label, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({
    required this.overview,
    required this.labels,
    required this.subsystem,
  });
  final HomeOverview overview;
  final MachinePresentation labels;
  final Subsystem subsystem;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final isBuffer = subsystem == Subsystem.buffer;
    final record = isBuffer ? overview.buffer : overview.reactor;
    final stage = overview.stage(subsystem);
    final dosing = overview.stage(Subsystem.dosing);
    final output = overview.stage(Subsystem.output);
    final weight = overview
        .sample(isBuffer ? 'buffer-weight' : 'reactor-weight')
        ?.value;
    final target = overview.snapshot.preparationTargetGrams;
    final sawdust = record?.sawdustGrams;
    final sawdustTarget = record?.sawdustTargetGrams;
    final ratio = isBuffer && weight != null && target != null && target > 0
        ? (weight / target).clamp(0.0, 1.0)
        : null;
    final percentage = ratio == null
        ? null
        : NumberFormat.percentPattern(s.localeName).format(ratio);

    return EcoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconText(
            icon: subsystemIcon(subsystem),
            text: isBuffer ? s.bufferBatch : s.reactorBatch2,
          ),
          const SizedBox(height: EcoSpace.xs),
          if (record != null)
            Text(labels.batchId(record.id), style: EcoType.value),
          if (record == null)
            Text(
              isBuffer ? s.homeEmptyBuffer : s.homeNoReactorBatch,
              style: EcoType.body,
            ),
          if (stage != null) ...[
            const SizedBox(height: EcoSpace.xs),
            EcoStatusChip(
              status: operatingStatus(stage.state),
              label: simulationLabel(stage.reasonCode ?? '', s),
            ),
          ],
          if (record != null) ...[
            const SizedBox(height: EcoSpace.xs),
            Text(
              s.labelValue(
                isBuffer ? s.organicWeight : s.reactorWeight,
                labels.grams(weight),
              ),
              style: EcoType.body,
            ),
            if (isBuffer && overview.bufferEmpty)
              Text(s.homeEmptyBuffer, style: EcoType.caption),
            if (percentage != null) ...[
              const SizedBox(height: EcoSpace.sm),
              Text(s.homeCollectionTarget, style: EcoType.caption),
              Text(
                s.labelValue(percentage, labels.grams(target)),
                style: EcoType.card,
              ),
              const SizedBox(height: EcoSpace.xxs),
              LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                borderRadius: BorderRadius.circular(EcoSpace.xs),
                semanticsLabel: s.homeCollectionTarget,
                semanticsValue: percentage,
              ),
            ],
            if (isBuffer &&
                sawdustTarget != null &&
                dosing?.batchId == record.id) ...[
              const SizedBox(height: EcoSpace.sm),
              Text(
                simulationLabel(dosing?.reasonCode ?? '', s),
                style: EcoType.card,
              ),
              Text(
                s.labelValue(
                  s.sawdustTargetActual,
                  '${labels.grams(sawdustTarget)} / ${labels.grams(sawdust)}',
                ),
                style: EcoType.caption,
              ),
            ],
            if (!isBuffer) ...[
              const SizedBox(height: EcoSpace.xs),
              Text(
                s.labelValue(s.maturity, labels.maturity(record)),
                style: EcoType.caption,
              ),
              Text(
                s.labelValue(
                  s.readinessAssessment,
                  output?.batchId == record.id &&
                          output?.reasonCode != 'processing'
                      ? simulationLabel(output?.reasonCode ?? '', s)
                      : s.pending,
                ),
                style: EcoType.caption,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({
    required this.overview,
    required this.labels,
    required this.onStage,
  });
  final HomeOverview overview;
  final MachinePresentation labels;
  final ValueChanged<Subsystem> onStage;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final operations = overview.operations;
    final actuators = overview.activeActuators;
    final count =
        overview.running.length +
        actuators
            .where((actuator) => actuator.confirmed == ActuatorPosition.on)
            .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EcoSectionHeader(
          title: s.currentlyHappening,
          subtitle: overview.telemetry == HomeTelemetry.live
              ? s.homeActiveCount(labels.number(count.toDouble(), 0))
              : s.homeMomentRecorded,
        ),
        if (operations.isEmpty && actuators.isEmpty)
          EcoEmptyState(title: s.homeNoOperations, message: s.homeIdleDetail)
        else
          EcoCard(
            padding: const EdgeInsets.symmetric(horizontal: EcoSpace.sm),
            child: Column(
              children: [
                for (final operation in operations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      subsystemIcon(operation.subsystem),
                      color: EcoColors.forest,
                    ),
                    title: Text(
                      labels.subsystem(operation.subsystem),
                      style: EcoType.card,
                    ),
                    subtitle: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: EcoStatusChip(
                        status: operatingStatus(operation.state),
                        label: simulationLabel(operation.reasonCode ?? '', s),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => onStage(operation.subsystem),
                  ),
                for (final actuator in actuators)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      actuatorIcon(actuator.kind),
                      color: EcoColors.forest,
                    ),
                    title: Text(
                      labels.actuator(actuator.kind),
                      style: EcoType.card,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.labelValue(
                            s.confirmedState,
                            labels.position(actuator.confirmed),
                          ),
                        ),
                        if (overview.pending(actuator)) ...[
                          Text(
                            s.labelValue(
                              s.requestedState,
                              labels.position(actuator.commanded),
                            ),
                          ),
                          EcoStatusChip(
                            status: EcoStatus.waiting,
                            label: s.pendingConfirmation,
                          ),
                        ],
                        for (final demand in actuator.demands)
                          Text(
                            labels.controlReason(demand.reason),
                            style: EcoType.caption,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

typedef _Warning = ({String title, String? detail, EcoStatus status});

List<_Warning> _warnings(HomeOverview overview, MachinePresentation labels) {
  final s = labels.strings;
  final warnings = <String, _Warning>{};
  void add(String title, EcoStatus status, [String? detail]) => warnings
      .putIfAbsent(title, () => (title: title, detail: detail, status: status));

  if (overview.telemetry != HomeTelemetry.live &&
      overview.telemetry != HomeTelemetry.recorded) {
    final chip = telemetryChip(overview, s);
    add(chip.label, chip.status);
  }
  for (final alert in overview.openAlerts) {
    add(
      alert.code == 'disconnected' &&
              overview.snapshot.source == DataSource.simulated
          ? s.simulatedOffline
          : simulationLabel(alert.code, s),
      alert.severity == AlertSeverity.critical
          ? EcoStatus.fault
          : EcoStatus.warning,
      labels.clock(alert.raisedAt),
    );
  }
  for (final reason in overview.environmentalWarnings) {
    add(labels.controlReason(reason), EcoStatus.warning);
  }
  if (overview.stage(Subsystem.transfer) case final transfer?
      when transfer.state == OperatingState.blocked) {
    add(
      s.blockedTransfer,
      EcoStatus.interlocked,
      simulationLabel(transfer.reasonCode ?? '', s),
    );
  }
  if (overview.stage(Subsystem.output) case final output?
      when output.state == OperatingState.blocked &&
          (output.reasonCode == 'maturity_unverified' ||
              output.reasonCode == 'readiness_blocked')) {
    add(simulationLabel(output.reasonCode!, s), EcoStatus.interlocked);
  }
  for (final actuator in overview.activeActuators.where(overview.pending)) {
    add(
      s.labelValue(labels.actuator(actuator.kind), s.pendingConfirmation),
      EcoStatus.waiting,
    );
  }
  return warnings.values.toList();
}

class _Attention extends StatelessWidget {
  const _Attention({
    required this.overview,
    required this.labels,
    required this.warnings,
  });
  final HomeOverview overview;
  final MachinePresentation labels;
  final List<_Warning> warnings;

  @override
  Widget build(BuildContext context) {
    final s = labels.strings;
    final actions = overview.recentActions.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EcoSectionHeader(title: s.homeAttention),
        if (warnings.isEmpty)
          EcoEmptyState(title: s.homeNoWarnings)
        else
          EcoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, warning) in warnings.indexed) ...[
                  if (i > 0) const SizedBox(height: EcoSpace.xs),
                  _IconText(
                    icon: warning.status.style.$1,
                    text: warning.title,
                    color: warning.status.style.$2,
                  ),
                  if (warning.detail != null)
                    Text(warning.detail!, style: EcoType.caption),
                ],
              ],
            ),
          ),
        const SizedBox(height: EcoSpace.sm),
        EcoSectionHeader(title: s.homeRecentActions),
        if (actions.isEmpty)
          EcoEmptyState(title: s.homeNoActions)
        else
          EcoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, event) in actions.indexed) ...[
                  if (i > 0) const Divider(),
                  if (event.actuator case final actuator?) ...[
                    _IconText(
                      icon: actuatorIcon(actuator.kind),
                      text: labels.actuator(actuator.kind),
                    ),
                    if (event.result == CommandStatus.executed)
                      Text(
                        s.labelValue(
                          s.confirmedState,
                          labels.position(actuator.confirmed),
                        ),
                      ),
                  ],
                  if (event.result case final result?)
                    Text(commandLabel(result, s), style: EcoType.caption),
                  if (event.reasonCode case final reason?)
                    Text(simulationLabel(reason, s), style: EcoType.caption),
                  if (event.actuator case final actuator?)
                    for (final demand in actuator.demands)
                      Text(
                        labels.controlReason(demand.reason),
                        style: EcoType.caption,
                      ),
                  Text(
                    labels.clock(event.endedAt ?? event.startedAt),
                    style: EcoType.caption,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({
    required this.icon,
    required this.text,
    this.color = EcoColors.forest,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
      const SizedBox(width: EcoSpace.xs),
      Flexible(
        child: Text(text, style: EcoType.card.copyWith(color: color)),
      ),
    ],
  );
}
