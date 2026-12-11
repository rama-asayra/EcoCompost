import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';
import '../design_showcase/design_showcase.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';
import 'simulation_labels.dart';
import '../machine_twin/machine_painter.dart';
import '../reactor/trend_painter.dart';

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
  });
  final bool ar;
  final VoidCallback toggle;
  final SimulationController? controller;
  final VoidCallback? onSwitchDevice, onLogout;
  final String? deviceName, deviceId;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int page = 0;
  late final demo = widget.controller ?? SimulationController();
  MachineSnapshot get snapshot => demo.snapshot;
  SubsystemState stage(int i) => snapshot.subsystems[Subsystem.values[i]]!;
  bool active(int i) => stage(i).state == OperatingState.active;
  String status(int i) => simulationLabel(stage(i).reasonCode!, strings);
  String get bufferId => snapshot.subsystems[Subsystem.buffer]!.batchId!;
  String? get reactorId => snapshot.subsystems[Subsystem.reactor]!.batchId;
  BatchRecord? batch(String? id) =>
      snapshot.batches.where((batch) => batch.id == id).firstOrNull;
  SensorSample? sample(String id) =>
      snapshot.samples.where((sample) => sample.sensorId == id).firstOrNull;
  String batchLabel(String? id) {
    if (id == null) return strings.noValue;
    final digits = NumberFormat.decimalPattern(strings.localeName);
    final localizedId = id.replaceAllMapped(
      RegExp(r'[0-9]'),
      (match) => digits.format(int.parse(match[0]!)),
    );
    return strings.batchIdentifier(localizedId);
  }

  String number(double value, int digits) => NumberFormat.decimalPatternDigits(
    locale: strings.localeName,
    decimalDigits: digits,
  ).format(value);

  String grams(double? value) => value == null
      ? strings.noValue
      : strings.formattedReading(number(value, 0), strings.unitGrams);

  String clock(DateTime time) =>
      DateFormat.yMMMd(strings.localeName).add_jms().format(time.toLocal());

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
  };

  EcoStatus stageStatus(OperatingState state) => switch (state) {
    OperatingState.active => EcoStatus.active,
    OperatingState.completed => EcoStatus.completed,
    OperatingState.waiting => EcoStatus.waiting,
    OperatingState.idle => EcoStatus.idle,
    OperatingState.blocked => EcoStatus.interlocked,
    OperatingState.fault => EcoStatus.fault,
    OperatingState.unavailable => EcoStatus.unavailable,
  };

  EcoLocalizations get strings => EcoLocalizations.of(context);
  final icons = [
    Icons.camera_alt_outlined,
    Icons.content_cut,
    Icons.inventory_2_outlined,
    Icons.grain,
    Icons.swap_vert,
    Icons.device_thermostat,
    Icons.eco_outlined,
  ];
  List<String> get names => [
    strings.aiConveyor,
    strings.cuttingPress,
    strings.buffer,
    strings.sawdustDosing,
    strings.batchTransfer,
    strings.reactor,
    strings.output,
  ];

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
      detail:
          hasValue &&
              (telemetry != TelemetryStatus.live || held || warning != null)
          ? source
          : null,
    );
  }

  String? _sensorWarning(SensorSample sample) {
    final value = sample.value;
    if (value == null) return null;
    for (final actuator in snapshot.actuators) {
      for (final demand in actuator.demands) {
        final trigger = demand.reading;
        final threshold = demand.threshold;
        if (trigger == null || threshold == null) continue;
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
  List<List<String>> details(int i) {
    final record = batch(stage(i).batchId);
    return [
      [strings.batch, batchLabel(record?.id)],
      [strings.updated, clock(stage(i).updatedAt)],
      ...switch (Subsystem.values[i]) {
        Subsystem.intake => [
          [
            strings.conveyor,
            switch (snapshot.conveyor) {
              ConveyorDirection.stopped => strings.stopped,
              ConveyorDirection.forward => strings.forward,
              ConveyorDirection.reverse => strings.reverse,
            },
          ],
          [
            strings.latestClassification,
            switch (snapshot.classification) {
              WasteClassification.organic => strings.organic,
              WasteClassification.nonOrganic => strings.nonOrganic,
              null => strings.noValue,
            },
          ],
        ],
        Subsystem.buffer => [
          [strings.organicWeight, reading(sample('buffer-weight'))],
          [strings.capacity, grams(snapshot.bufferCapacityGrams)],
        ],
        Subsystem.dosing => [
          [strings.stableOrganicWeight, grams(record?.organicGrams)],
          [strings.targetSawdust, grams(record?.sawdustTargetGrams)],
          [strings.actualSawdust, grams(record?.sawdustGrams)],
        ],
        Subsystem.reactor => [
          for (final (id, label) in sensorLabels)
            if (id != 'buffer-weight') [label, sensorReading(id)],
          if (!snapshot.capabilities.oxygenInstalled)
            [strings.oxygenSymbol, strings.notInstalled],
        ],
        Subsystem.output => [
          [strings.maturity, maturity(record)],
          [strings.outputWeight, grams(record?.outputGrams)],
        ],
        _ => <List<String>>[],
      },
    ];
  }

  String maturity(BatchRecord? record) => record == null
      ? strings.noValue
      : record.maturity == MaturityStatus.verified
      ? strings.verifiedSimulated
      : strings.unverified;

  List<(String, String)> get sensorLabels => [
    ('temperature-1', strings.temperatureProbe1),
    ('temperature-2', strings.temperatureProbe2),
    ('moisture', strings.moisture),
    if (snapshot.capabilities.oxygenInstalled) ('oxygen', strings.oxygenSymbol),
    ('ammonia', strings.ammoniaSymbol),
    ('reactor-weight', strings.reactorWeight),
    ('buffer-weight', strings.bufferWeight),
  ];

  String sensorReading(String id) {
    final current = sample(id);
    if (id == 'oxygen' && current?.value == null) {
      return strings.unavailableInstalled;
    }
    return reading(current);
  }

  String actuatorLabel(ActuatorKind kind) => switch (kind) {
    ActuatorKind.mixer => strings.mixer,
    ActuatorKind.heater => strings.heatingPads,
    ActuatorKind.waterPump => strings.waterSprayer,
    ActuatorKind.ventilationFan => strings.ventilationFan,
  };

  String demandLabel(ControlDemand demand) {
    final reason = switch (demand.reason) {
      ControlReason.periodicMixing => strings.periodicMixing,
      ControlReason.periodicAeration => strings.periodicAeration,
      ControlReason.lowTemperature => strings.lowTemperature,
      ControlReason.lowMoisture => strings.lowMoisture,
      ControlReason.highTemperature => strings.highTemperature,
      ControlReason.highAmmonia => strings.highAmmonia,
      ControlReason.lowOxygen => strings.lowOxygen,
    };
    return demand.reading == null
        ? reason
        : strings.labelValue(
            reason,
            '${reading(demand.reading)} / ${strings.limit} ${number(demand.threshold!, 1)}',
          );
  }

  String position(ActuatorPosition? value) => switch (value) {
    ActuatorPosition.on => strings.on,
    ActuatorPosition.off => strings.off,
    ActuatorPosition.open => strings.open,
    ActuatorPosition.closed => strings.closed,
    null => strings.noValue,
  };

  void showStage(int i) => EcoDetailSheet.show<void>(
    context,
    (_) => ListenableBuilder(
      listenable: demo,
      builder: (context, _) => EcoDetailSheet(
        title: names[i],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EcoStatusChip(
              status: stageStatus(stage(i).state),
              label: status(i),
            ),
            const SizedBox(height: EcoSpace.xs),
            ...details(i).map((detail) => pair(detail[0], detail[1])),
          ],
        ),
      ),
    ),
  );
  Widget twin() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.machineOverview,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 340 / 260,
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: MachinePainter(
                      List.generate(7, active),
                      snapshot.observedAt.second,
                      conveyor: snapshot.conveyor,
                      labels: [
                        strings.conveyorLabel,
                        strings.pressLabel,
                        strings.buffer,
                        strings.sawdustLabel,
                        strings.reactor,
                        strings.output,
                      ],
                      textDirection: Directionality.of(context),
                      fontFamily: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.fontFamily,
                      mixerOn: snapshot.actuators.any(
                        (actuator) =>
                            actuator.kind == ActuatorKind.mixer &&
                            actuator.confirmed == ActuatorPosition.on,
                      ),
                    ),
                  ),
                ),
                ...List.generate(7, (i) {
                  final positions = [
                    const Offset(20, 10),
                    const Offset(139, 65),
                    const Offset(139, 137),
                    const Offset(230, 40),
                    const Offset(145, 180),
                    const Offset(100, 195),
                    const Offset(293, 210),
                  ];
                  final sizes = [
                    const Size(118, 75),
                    const Size(55, 72),
                    const Size(55, 43),
                    const Size(60, 100),
                    const Size(50, 15),
                    const Size(193, 45),
                    const Size(40, 35),
                  ];
                  return Positioned(
                    left: positions[i].dx * c.maxWidth / 340,
                    top: positions[i].dy * c.maxHeight / 260,
                    width: sizes[i].width * c.maxWidth / 340,
                    height: sizes[i].height * c.maxHeight / 260,
                    child: Semantics(
                      button: true,
                      label: names[i],
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showStage(i),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 14,
          children: [
            EcoStatusChip(status: EcoStatus.active, label: strings.active),
            EcoStatusChip(status: EcoStatus.idle, label: strings.waitingIdle),
          ],
        ),
        Text(strings.tapAMachineComponentForDetails),
      ],
    ),
  );
  String chartSensor = 'temperature-1';

  String criterionLabel(ReadinessCriterion criterion) => switch (criterion) {
    ReadinessCriterion.processingComplete => strings.processingComplete,
    ReadinessCriterion.verificationEvidence => strings.verificationEvidence,
    ReadinessCriterion.sensorsAvailable => strings.sensorsAvailable,
    ReadinessCriterion.temperature => strings.temperature,
    ReadinessCriterion.moisture => strings.moisture,
    ReadinessCriterion.oxygen => strings.oxygen,
    ReadinessCriterion.ammonia => strings.ammonia,
    ReadinessCriterion.actuatorsStopped => strings.actuatorsStopped,
  };

  Widget trend() {
    final selected = sensorLabels.any((label) => label.$1 == chartSensor)
        ? chartSensor
        : 'temperature-1';
    final current =
        sample(selected) ??
        snapshot.recentSamples.reversed
            .where((sample) => sample.sensorId == selected)
            .firstOrNull;
    final series = snapshot.recentSamples
        .where(
          (sample) =>
              sample.sensorId == selected &&
              (current == null || sample.batchId == current.batchId),
        )
        .toList();
    return EcoChartContainer(
      controls: DropdownButton<String>(
        value: selected,
        isExpanded: true,
        items: [
          for (final (id, label) in sensorLabels)
            DropdownMenuItem(value: id, child: Text(label)),
        ],
        onChanged: (value) => setState(() => chartSensor = value!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (series.any((sample) => sample.value != null)) ...[
            Semantics(
              label: strings.chartAccessibility,
              child: SizedBox(
                height: 130,
                child: CustomPaint(painter: TrendPainter(series)),
              ),
            ),
            pair(clock(series.first.observedAt), clock(series.last.observedAt)),
          ] else
            Text(strings.noReadingsAvailable),
        ],
      ),
    );
  }

  Widget reactor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        strings.labelValue(strings.reactorBatch2, batchLabel(reactorId)),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      EcoGrid(
        maxColumns: 2,
        children: [
          for (final (id, label) in sensorLabels) sensorCard(id, label),
          if (!snapshot.capabilities.oxygenInstalled)
            EcoSensorCard(
              title: strings.oxygenSymbol,
              icon: Icons.air,
              status: EcoStatusChip(
                status: EcoStatus.notInstalled,
                label: strings.notInstalled,
              ),
            ),
        ],
      ),
      trend(),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.compostingControls),
            for (final actuator in snapshot.actuators)
              EcoActuatorCard(
                title: actuatorLabel(actuator.kind),
                icon: switch (actuator.kind) {
                  ActuatorKind.mixer => Icons.rotate_right,
                  ActuatorKind.heater => Icons.local_fire_department_outlined,
                  ActuatorKind.waterPump => Icons.water_drop_outlined,
                  ActuatorKind.ventilationFan => Icons.air,
                },
                statuses: [
                  if (actuator.confirmed == ActuatorPosition.on)
                    EcoStatusChip(status: EcoStatus.on, label: strings.on),
                  if (actuator.confirmed == ActuatorPosition.off)
                    EcoStatusChip(status: EcoStatus.off, label: strings.off),
                  if (actuator.commanded != actuator.confirmed)
                    EcoStatusChip(
                      status: EcoStatus.waiting,
                      label: strings.pendingConfirmation,
                    ),
                ],
                requested: strings.labelValue(
                  strings.requestedState,
                  position(actuator.commanded),
                ),
                confirmed: strings.labelValue(
                  strings.confirmedState,
                  position(actuator.confirmed),
                ),
                reasons: actuator.demands.map(demandLabel).toList(),
              ),
            for (final event
                in snapshot.events.reversed
                    .where(
                      (event) =>
                          event.kind == ProcessEventKind.automaticAction &&
                          event.batchId == reactorId,
                    )
                    .take(5))
              ListTile(
                title: Text(
                  '${actuatorLabel(event.actuator!.kind)} · ${commandLabel(event.result!, strings)}',
                ),
                subtitle: Text(
                  [
                    simulationLabel(event.reasonCode!, strings),
                    ...event.actuator!.demands.map(demandLabel),
                    strings.timeRange(
                      clock(event.startedAt),
                      clock(event.endedAt!),
                    ),
                  ].join('\n'),
                ),
                trailing: Text(position(event.actuator!.confirmed)),
              ),
          ],
        ),
      ),
      panel(
        Column(
          children: [
            Text(strings.readinessAssessment),
            pair(strings.maturity, maturity(batch(reactorId))),
            pair(strings.output, status(Subsystem.output.index)),
            for (final entry in snapshot.readiness.entries)
              pair(criterionLabel(entry.key), switch (entry.value) {
                CriterionStatus.met => strings.met,
                CriterionStatus.unmet => strings.pending,
                CriterionStatus.notMeasured => strings.notMeasured,
              }),
          ],
        ),
      ),
    ],
  );

  Widget process() => Column(
    children: List.generate(
      7,
      (i) => Column(
        children: [
          panel(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: active(i)
                    ? const Color(0xffdceedd)
                    : Colors.grey.shade200,
                child: Icon(icons[i], color: EcoColors.forest),
              ),
              title: Text(names[i]),
              subtitle: Align(
                alignment: AlignmentDirectional.centerStart,
                child: EcoStatusChip(
                  status: stageStatus(stage(i).state),
                  label: status(i),
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showStage(i),
            ),
          ),
          if (i == Subsystem.dosing.index)
            if (dosingProgress() case final progress?) progress,
          if (i < 6) const Icon(Icons.arrow_downward, color: Colors.grey),
        ],
      ),
    ),
  );
  Widget? dosingProgress() {
    final record = batch(bufferId);
    final target = record?.sawdustTargetGrams;
    final actual = record?.sawdustGrams;
    if (target == null || target <= 0 || actual == null) return null;

    final progress = (actual / target).clamp(0.0, 1.0);
    return EcoProgressCard(
      title: strings.sawdustDosing,
      value: progress,
      valueLabel: NumberFormat.percentPattern(
        strings.localeName,
      ).format(progress),
      detail: strings.labelValue(
        strings.sawdustTargetActual,
        '${grams(target)} / ${grams(actual)}',
      ),
    );
  }

  Widget home() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EcoSectionHeader(title: strings.home, subtitle: strings.tagline),
      EcoGrid(
        maxColumns: 2,
        children: [
          EcoBatchCard(
            title: strings.bufferBatch,
            identifier: batchLabel(bufferId),
            status: EcoStatusChip(
              status: stageStatus(stage(2).state),
              label: status(2),
            ),
            detail: strings.labelValue(
              strings.organicWeight,
              grams(batch(bufferId)?.organicGrams),
            ),
          ),
          EcoBatchCard(
            title: strings.reactorBatch2,
            identifier: batchLabel(reactorId),
            status: EcoStatusChip(
              status: stageStatus(stage(5).state),
              label: status(5),
            ),
            detail: batch(reactorId) == null
                ? null
                : strings.labelValue(
                    strings.organicWeight,
                    grams(batch(reactorId)?.organicGrams),
                  ),
          ),
          sensorCard('buffer-weight', strings.organicWaste),
          sensorCard('temperature-1', strings.temperature),
        ],
      ),
      twin(),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.currentlyHappening,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextButton(
              onPressed: () => setState(() => page = 1),
              child: Text(strings.viewAllProcesses),
            ),
            ...List.generate(
              7,
              (i) => active(i)
                  ? pair(names[i], status(i))
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    ],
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

  Widget history() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.batchRecords),
        for (final record in snapshot.batches.reversed)
          ExpansionTile(
            key: PageStorageKey(record.id),
            title: Text(
              strings.labelValue(batchLabel(record.id), maturity(record)),
            ),
            subtitle: Text(clock(record.updatedAt)),
            children: [
              pair(strings.organicWeight, grams(record.organicGrams)),
              pair(
                strings.sawdustTargetActual,
                '${grams(record.sawdustTargetGrams)} / ${grams(record.sawdustGrams)}',
              ),
              pair(strings.outputWeight, grams(record.outputGrams)),
              for (final event
                  in snapshot.events
                      .where((event) => event.batchId == record.id)
                      .toList()
                      .reversed
                      .take(35))
                pair(
                  simulationLabel(event.reasonCode ?? event.kind.name, strings),
                  clock(event.startedAt),
                ),
            ],
          ),
      ],
    ),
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
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demo,
    builder: (context, _) => EcoScaffold(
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
            icon: const Icon(Icons.notifications_outlined),
            tooltip: strings.notifications,
            onPressed: () => showDialog(
              context: context,
              builder: (_) => ListenableBuilder(
                listenable: demo,
                builder: (context, _) => AlertDialog(
                  title: Text(strings.notifications),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (snapshot.alerts.isEmpty)
                          EcoEmptyState(title: strings.noAlerts),
                        for (final alert in snapshot.alerts.reversed)
                          EcoAlertCard(
                            title: simulationLabel(alert.code, strings),
                            message: alert.batchId == null
                                ? null
                                : strings.labelValue(
                                    strings.batch,
                                    batchLabel(alert.batchId),
                                  ),
                            timestamp: clock(alert.raisedAt),
                            status: switch (alert.severity) {
                              AlertSeverity.information => EcoStatusChip(
                                status: EcoStatus.idle,
                                label: strings.notifications,
                              ),
                              AlertSeverity.warning => EcoStatusChip(
                                status: EcoStatus.warning,
                                label: strings.warningStatus,
                              ),
                              AlertSeverity.critical => EcoStatusChip(
                                status: EcoStatus.fault,
                                label: strings.faultStatus,
                              ),
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EcoConnectionBanner(
            title: widget.deviceId == null
                ? strings.simulationNotConnectedToHardware
                : '${strings.simulationOnly} · ${strings.labelValue(strings.deviceIdLabel, '\u2066${widget.deviceId}\u2069')}',
            status: switch (snapshot.telemetry) {
              TelemetryStatus.live when demo.isHeld => EcoStatusChip(
                status: EcoStatus.stale,
                label: strings.heldTelemetry,
              ),
              TelemetryStatus.live => EcoStatusChip(
                status: EcoStatus.simulated,
                label: strings.simulatedTelemetryLive,
              ),
              TelemetryStatus.stale => EcoStatusChip(
                status: EcoStatus.stale,
                label: strings.staleTelemetry,
              ),
              TelemetryStatus.disconnected => EcoStatusChip(
                status: EcoStatus.disconnected,
                label: strings.simulatedOffline,
              ),
            },
            timestamp: strings.lastReadingAt(clock(snapshot.observedAt)),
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
