import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';
import '../design_showcase/design_showcase.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';
import 'simulation_labels.dart';
import 'machine_presentation.dart';
import '../home/home_dashboard.dart';
import '../control/control_maintenance.dart';
import '../home/home_overview.dart';
import '../live_process/live_process.dart';
import '../live_process/process_overview.dart';
import '../machine_twin/digital_twin.dart';
import '../machine_twin/twin_details.dart';
import '../reactor/reactor_monitoring.dart';
import '../reactor/reactor_overview.dart';
import '../history/history_screen.dart';
import '../history/history_batch_card.dart';
import '../../data/simulation/simulation_engine.dart';
import '../../data/simulation/notification_store.dart';
import '../notifications/notification_center.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.ar,
    required this.toggle,
    this.controller,
    this.onSwitchDevice,
    this.onLogout,
    this.deviceName,
    this.deviceId,
    this.userName,
  });
  final bool ar;
  final VoidCallback toggle;
  final SimulationController? controller;
  final VoidCallback? onSwitchDevice, onLogout;
  final String? deviceName, deviceId, userName;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int page = 0;
  late SimulationController demo = widget.controller ?? SimulationController();

  @override
  void didUpdateWidget(Dashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller == null) demo.dispose();
      demo = widget.controller ?? SimulationController();
    }
  }

  MachineSnapshot get snapshot => demo.snapshot;
  SensorSample? sample(String id) => ReactorOverview(
    snapshot,
  ).current(ReactorChannel.values.firstWhere((c) => c.id == id));
  MachinePresentation get labels => MachinePresentation(strings);
  String batchLabel(String? id) => labels.batchId(id);
  String number(double value, int digits) => labels.number(value, digits);
  String grams(double? value) => labels.grams(value);
  String clock(DateTime time) => labels.clock(time);

  String reading(SensorSample? data) {
    final value = data?.value;
    if (value == null) return strings.unavailable;
    return strings.formattedReading(number(value, 1), sensorUnit(data!.unit));
  }

  String sensorUnit(SensorUnit unit) => switch (unit) {
    SensorUnit.celsius => strings.unitCelsius,
    SensorUnit.percent => strings.unitPercent,
    SensorUnit.partsPerMillion => strings.unitPpm,
    SensorUnit.grams => strings.unitGrams,
    SensorUnit.ph => strings.unitPh,
    SensorUnit.raw => strings.reactorRawUnit,
  };

  EcoLocalizations get strings => EcoLocalizations.of(context);

  @override
  void dispose() {
    if (widget.controller == null) demo.dispose();
    super.dispose();
  }

  Widget panel(Widget child) => EcoCard(child: child);

  Widget sensorCard(String id, String label) {
    final readingSample = sample(id);
    final hasValue = readingSample?.value != null;
    final telemetry = snapshot.telemetry;
    final held = demo.isHeld;
    final warning = readingSample == null
        ? null
        : _sensorWarning(readingSample);
    final source = readingSample?.quality == SampleQuality.simulated
        ? strings.simulatedReading
        : strings.measuredReading;
    return EcoSensorCard(
      title: label,
      icon: switch (readingSample?.kind) {
        SensorKind.temperature => Icons.device_thermostat,
        SensorKind.moisture => Icons.water_drop_outlined,
        SensorKind.weight => Icons.scale_outlined,
        SensorKind.oxygen => Icons.air,
        SensorKind.ammonia => Icons.science_outlined,
        _ => Icons.sensors,
      },
      value: hasValue ? number(readingSample!.value!, 1) : null,
      unit: hasValue ? sensorUnit(readingSample!.unit) : null,
      status: switch (telemetry) {
        TelemetryStatus.stale => EcoStatusChip(
          status: EcoStatus.stale,
          label: strings.staleTelemetry,
        ),
        TelemetryStatus.disconnected => EcoStatusChip(
          status: EcoStatus.disconnected,
          label: strings.simulatedOffline,
        ),
        TelemetryStatus.live when !hasValue => EcoStatusChip(
          status:
              readingSample?.quality == SampleQuality.unavailable &&
                  snapshot.alerts.any(
                    (alert) =>
                        alert.code == 'sensor_unavailable' &&
                        alert.resolvedAt == null,
                  )
              ? EcoStatus.fault
              : EcoStatus.unavailable,
          label: sensorReading(id),
        ),
        TelemetryStatus.live when held => EcoStatusChip(
          status: EcoStatus.stale,
          label: strings.heldTelemetry,
        ),
        TelemetryStatus.live when warning != null => EcoStatusChip(
          status: EcoStatus.warning,
          label: warning,
        ),
        TelemetryStatus.live => EcoStatusChip(
          status: readingSample?.quality == SampleQuality.simulated
              ? EcoStatus.simulated
              : EcoStatus.live,
          label: source,
        ),
      },
      detail: !hasValue && telemetry != TelemetryStatus.live
          ? sensorReading(id)
          : hasValue &&
                (telemetry != TelemetryStatus.live || held || warning != null)
          ? source
          : null,
    );
  }

  String? _sensorWarning(SensorSample sample) {
    final value = sample.value;
    if (value == null || sample.unit == SensorUnit.raw) return null;
    for (final actuator in snapshot.actuators) {
      for (final demand in actuator.demands) {
        final trigger = demand.reading;
        final threshold = demand.threshold;
        if (trigger == null ||
            trigger.unit != sample.unit ||
            trigger.batchId != sample.batchId ||
            threshold == null) {
          continue;
        }
        if (trigger.sensorId != sample.sensorId &&
            !(trigger.kind == SensorKind.temperature &&
                sample.kind == SensorKind.temperature)) {
          continue;
        }
        final reason = demand.reason;
        if (switch (reason) {
          ControlReason.highTemperature ||
          ControlReason.highAmmonia => value > threshold,
          ControlReason.lowTemperature ||
          ControlReason.lowMoisture ||
          ControlReason.lowOxygen => value < threshold,
          _ => false,
        }) {
          return switch (reason) {
            ControlReason.highTemperature => strings.highTemperature,
            ControlReason.highAmmonia => strings.highAmmonia,
            ControlReason.lowMoisture => strings.lowMoisture,
            ControlReason.lowOxygen => strings.lowOxygen,
            _ => strings.lowTemperature,
          };
        }
      }
    }
    return null;
  }

  Widget pair(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(a)),
        Flexible(
          child: Text(
            b,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  String maturity(BatchRecord? record) => labels.maturity(record);

  String sensorReading(String id) {
    final current = sample(id);
    if (id == 'oxygen' && current?.value == null) {
      return strings.unavailableInstalled;
    }
    return reading(current);
  }

  void showStage(Subsystem subsystem) => EcoDetailSheet.show<void>(
    context,
    (_) => ListenableBuilder(
      listenable: demo,
      builder: (context, _) => ProcessStageDetails(
        stage: ProcessOverview(snapshot).stage(subsystem),
        onOpenReactor: subsystem == Subsystem.reactor
            ? () {
                Navigator.of(context).pop();
                _navigate(HomeShortcut.reactor);
              }
            : null,
        held: demo.isHeld,
      ),
    ),
  );

  Widget twin() => DigitalTwinCard(
    controller: demo,
    onNavigate: (destination) => _navigate(switch (destination) {
      TwinDestination.process => HomeShortcut.process,
      TwinDestination.reactor => HomeShortcut.reactor,
    }),
  );

  Widget reactor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EcoSecondaryButton(
        label: strings.controlMaintenance,
        onPressed: _showControls,
      ),
      ReactorMonitoring(overview: ReactorOverview(snapshot, held: demo.isHeld)),
    ],
  );

  Widget process() =>
      LiveProcess(overview: ProcessOverview(snapshot), onOpenStage: showStage);

  HomeOverview get overview => HomeOverview(snapshot, held: demo.isHeld);

  void _navigate(HomeShortcut shortcut) {
    switch (shortcut) {
      case HomeShortcut.process:
        setState(() => page = 1);
      case HomeShortcut.reactor:
        setState(() => page = 2);
      case HomeShortcut.history:
        setState(() => page = 3);
      case HomeShortcut.notifications:
        _showNotifications();
    }
  }

  Widget home() => HomeDashboard(
    overview: overview,
    schematic: twin(),
    sensorBuilder: sensorCard,
    onNavigate: _navigate,
    onStage: showStage,
    userName: widget.userName,
  );

  Widget controls() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.simulationControlsOnly),
        DropdownButton<SimulationScenario>(
          isExpanded: true,
          value: demo.scenario,
          items: [
            for (final scenario in SimulationScenario.values)
              DropdownMenuItem(
                value: scenario,
                child: Text(
                  scenarioLabel(scenario, strings),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => demo.reset(value!),
        ),
        SwitchListTile(
          title: Text(strings.runSimulation),
          value: demo.running,
          onChanged: demo.setRunning,
        ),
        pair(strings.speed, ''),
        SegmentedButton<int>(
          segments: [
            for (final speed in [1, 2, 4])
              ButtonSegment(
                value: speed,
                label: Text(
                  strings.speedMultiplier(number(speed.toDouble(), 0)),
                ),
              ),
          ],
          selected: {demo.speed},
          onSelectionChanged: (selection) => demo.setSpeed(selection.single),
        ),
        const SizedBox(height: 12),
        EcoPrimaryButton(
          label: strings.resetSimulation,
          onPressed: () => demo.reset(),
        ),
        if (kDebugMode)
          EcoSecondaryButton(
            label: strings.showcaseTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DesignShowcase()),
            ),
          ),
        if (snapshot.subsystems.values.any(
          (state) => state.state == OperatingState.fault,
        ))
          EcoSecondaryButton(
            label: strings.retryPreparation,
            onPressed: switch (demo.commandResult?.status) {
              CommandStatus.requested || CommandStatus.acknowledged => null,
              _ => demo.retryPreparation,
            },
          ),
        if (demo.commandResult case final result?)
          Text(commandLabel(result.status, strings)),
      ],
    ),
  );

  Widget history() => HistoryScreen(
    key: ValueKey(snapshot.deviceId),
    snapshot: snapshot,
    archive: demo.archive,
    currentRunId: demo.archiveRunId,
    archiveFailed: demo.archiveFailed,
    onRetryArchive: demo.retryArchive,
    onNotifications: (run, batch) => _showNotifications(run: run, batch: batch),
  );

  Widget settings() => panel(
    Column(
      children: [
        ListTile(
          title: Text(strings.language),
          trailing: TextButton(
            onPressed: widget.toggle,
            child: Text(
              widget.ar ? strings.switchToEnglish : strings.switchToArabic,
            ),
          ),
        ),
        pair(strings.connection, strings.simulationOnly),
        EcoSecondaryButton(
          label: strings.controlMaintenance,
          onPressed: _showControls,
        ),
        controls(),
        if (widget.deviceName != null)
          pair(strings.deviceName, widget.deviceName!),
        if (widget.onSwitchDevice != null)
          EcoSecondaryButton(
            label: strings.switchDevice,
            onPressed: widget.onSwitchDevice,
          ),
        if (widget.onLogout != null)
          TextButton(onPressed: widget.onLogout, child: Text(strings.signOut)),
      ],
    ),
  );
  void _showControls() {
    final controller = demo;
    final deviceName = widget.deviceName ?? snapshot.deviceId;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(
              EcoLocalizations.of(context).labelValue(
                EcoLocalizations.of(context).controlMaintenance,
                deviceName,
              ),
            ),
          ),
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [ControlMaintenance(controller: controller)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showNotifications({String? run, String? batch}) {
    final controller = demo;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationCenter(
          store: controller.notifications,
          run: run,
          batch: batch,
          onOpen: (n) => _openNotification(n, controller),
        ),
      ),
    );
  }

  void _openNotification(
    RecordedNotification n,
    SimulationController controller,
  ) {
    MachineSnapshot? evidence;
    for (final entry
        in controller.archive?.entries ?? <Map<String, dynamic>>[]) {
      if (entry['run'] == n.run &&
          SimulationArchiveCodec.readBatch(entry['batch']).id == n.batch) {
        evidence = archivedSnapshot(entry, controller.snapshot.deviceId);
        break;
      }
    }
    if (evidence == null &&
        n.run == controller.archiveRunId &&
        !(controller.archive?.isDeleted(n.run, n.batch ?? '') ?? false)) {
      evidence = controller.snapshot;
    }
    final target = evidence;
    final batches =
        target?.batches.where((b) => b.id == n.batch).toList() ??
        <BatchRecord>[];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(strings.notificationEvidence)),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(simulationLabel(n.code, strings)),
                if (batches.isNotEmpty)
                  HistoryBatchCard(
                    snapshot: target!,
                    batch: batches.single,
                    identity: (controller.snapshot.deviceId, n.run, n.batch),
                    archived: true,
                  )
                else if (target != null &&
                    n.stage != null &&
                    n.run == controller.archiveRunId &&
                    (n.batch == null ||
                        target.subsystems[n.stage]?.batchId == n.batch))
                  ProcessStageDetails(
                    stage: ProcessOverview(target).stage(n.stage!),
                    held: controller.isHeld,
                  )
                else
                  Text(strings.unavailable),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demo,
    builder: (context, _) => EcoScaffold(
      scrollKey: PageStorageKey((snapshot.deviceId, page)),
      appBar: EcoAppBar(
        brand: true,
        title: widget.deviceName ?? strings.appName,
        actions: [
          if (widget.onSwitchDevice != null)
            IconButton(
              tooltip: strings.switchDevice,
              icon: const Icon(Icons.swap_horiz),
              onPressed: widget.onSwitchDevice,
            ),
          IconButton(
            icon: Badge(
              isLabelVisible: demo.notifications.unread > 0,
              label: Text(
                labels.number(demo.notifications.unread.toDouble(), 0),
              ),
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: strings.notifications,
            onPressed: _showNotifications,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardTelemetryHeader(
            overview: overview,
            deviceId: widget.deviceId ?? snapshot.deviceId,
          ),
          const SizedBox(height: EcoSpace.xs),
          [home, process, reactor, history, settings][page](),
        ],
      ),
      navigation: EcoBottomNavigation(
        selectedIndex: page,
        onSelected: (v) => setState(() => page = v),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            label: strings.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_tree_outlined),
            label: strings.process,
          ),
          NavigationDestination(
            icon: const Icon(Icons.monitor_heart_outlined),
            label: strings.reactor,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history),
            label: strings.history,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: strings.profile,
          ),
        ],
      ),
    ),
  );
}
