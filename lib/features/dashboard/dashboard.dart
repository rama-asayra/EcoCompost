import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';
import 'simulation_labels.dart';
import '../machine_twin/machine_painter.dart';
import '../reactor/trend_painter.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key, required this.ar, required this.toggle});
  final bool ar;
  final VoidCallback toggle;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int page = 0;
  final demo = SimulationController();
  MachineSnapshot get snapshot => demo.snapshot;
  SubsystemState stage(int i) => snapshot.subsystems[Subsystem.values[i]]!;
  bool active(int i) => stage(i).state == OperatingState.active;
  String status(int i) => simulationLabel(stage(i).reasonCode!, widget.ar);
  String get bufferId => snapshot.subsystems[Subsystem.buffer]!.batchId!;
  String? get reactorId => snapshot.subsystems[Subsystem.reactor]!.batchId;
  BatchRecord? batch(String? id) =>
      snapshot.batches.where((batch) => batch.id == id).firstOrNull;
  SensorSample? sample(String id) =>
      snapshot.samples.where((sample) => sample.sensorId == id).firstOrNull;
  String batchLabel(String? id) => id == null ? '—' : '#$id';
  String grams(double? value) =>
      value == null ? '—' : '${value.toStringAsFixed(0)} g';
  String clock(DateTime time) =>
      time.toUtc().toIso8601String().substring(11, 19);
  String reading(SensorSample? data) {
    final value = data?.value;
    if (value == null) return tr('Unavailable', 'غير متاح');
    final unit = switch (data!.unit) {
      SensorUnit.celsius => '°C',
      SensorUnit.percent => '%',
      SensorUnit.partsPerMillion => 'ppm',
      SensorUnit.grams => 'g',
      SensorUnit.ph => 'pH',
    };
    return '${value.toStringAsFixed(1)} $unit';
  }

  String tr(String en, String ar) => widget.ar ? ar : en;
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
    tr('AI & conveyor', 'الكاميرا والناقل'),
    tr('Cutting press', 'المكبس'),
    tr('Buffer', 'البفر'),
    tr('Sawdust dosing', 'إضافة النشارة'),
    tr('Batch transfer', 'نقل الدفعة'),
    tr('Reactor', 'الرياكتور'),
    tr('Output', 'المخرجات'),
  ];

  @override
  void dispose() {
    demo.dispose();
    super.dispose();
  }

  Widget panel(Widget child) => Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
  Widget metric(String name, String value) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: green,
          ),
        ),
      ],
    ),
  );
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
      [tr('Batch', 'الدفعة'), batchLabel(record?.id)],
      [tr('Updated', 'آخر تحديث'), clock(stage(i).updatedAt)],
      ...switch (Subsystem.values[i]) {
        Subsystem.intake => [
          [
            tr('Conveyor', 'الناقل'),
            switch (snapshot.conveyor) {
              ConveyorDirection.stopped => tr('Stopped', 'متوقف'),
              ConveyorDirection.forward => tr('Forward', 'إلى الأمام'),
              ConveyorDirection.reverse => tr('Reverse', 'إلى الخلف'),
            },
          ],
          [
            tr('Latest classification', 'آخر تصنيف'),
            switch (snapshot.classification) {
              WasteClassification.organic => tr('Organic', 'عضوي'),
              WasteClassification.nonOrganic => tr('Non-organic', 'غير عضوي'),
              null => '—',
            },
          ],
        ],
        Subsystem.buffer => [
          [
            tr('Organic weight', 'الوزن العضوي'),
            reading(sample('buffer-weight')),
          ],
          [tr('Capacity', 'السعة'), grams(snapshot.bufferCapacityGrams)],
        ],
        Subsystem.dosing => [
          [
            tr('Stable organic weight', 'الوزن العضوي المستقر'),
            grams(record?.organicGrams),
          ],
          [
            tr('Target sawdust', 'هدف النشارة'),
            grams(record?.sawdustTargetGrams),
          ],
          [
            tr('Actual sawdust', 'النشارة المضافة'),
            grams(record?.sawdustGrams),
          ],
        ],
        Subsystem.reactor => [
          for (final (id, label) in sensorLabels)
            if (id != 'buffer-weight') [label, sensorReading(id)],
          if (!snapshot.capabilities.oxygenInstalled)
            ['O₂', tr('Not installed', 'غير مركّب')],
        ],
        Subsystem.output => [
          [tr('Maturity', 'النضج'), maturity(record)],
          [tr('Output weight', 'وزن المخرجات'), grams(record?.outputGrams)],
        ],
        _ => <List<String>>[],
      },
    ];
  }

  String maturity(BatchRecord? record) => record == null
      ? '—'
      : record.maturity == MaturityStatus.verified
      ? tr('Verified (simulated)', 'مؤكد (محاكاة)')
      : tr('Unverified', 'غير مؤكد');

  List<(String, String)> get sensorLabels => [
    ('temperature-1', tr('Temperature probe 1', 'مجس الحرارة ١')),
    ('temperature-2', tr('Temperature probe 2', 'مجس الحرارة ٢')),
    ('moisture', tr('Moisture', 'الرطوبة')),
    if (snapshot.capabilities.oxygenInstalled) ('oxygen', 'O₂'),
    ('ammonia', 'NH₃'),
    ('reactor-weight', tr('Reactor weight', 'وزن المفاعل')),
    ('buffer-weight', tr('Buffer weight', 'وزن المخزن')),
  ];

  String sensorReading(String id) {
    final current = sample(id);
    if (id == 'oxygen' && current?.value == null) {
      return tr('Unavailable (installed)', 'غير متاح (مركّب)');
    }
    return reading(current);
  }

  String actuatorLabel(ActuatorKind kind) => switch (kind) {
    ActuatorKind.mixer => tr('Mixer', 'الخلاط'),
    ActuatorKind.heater => tr('Heating pads', 'وسادات التسخين'),
    ActuatorKind.waterPump => tr('Water sprayer', 'مرش المياه'),
    ActuatorKind.ventilationFan => tr('Ventilation fan', 'مروحة التهوية'),
  };

  String demandLabel(ControlDemand demand) {
    final reason = switch (demand.reason) {
      ControlReason.periodicMixing => tr('Periodic mixing', 'الخلط الدوري'),
      ControlReason.periodicAeration => tr(
        'Periodic aeration',
        'التهوية الدورية',
      ),
      ControlReason.lowTemperature => tr('Low temperature', 'حرارة منخفضة'),
      ControlReason.lowMoisture => tr('Low moisture', 'رطوبة منخفضة'),
      ControlReason.highTemperature => tr('High temperature', 'حرارة مرتفعة'),
      ControlReason.highAmmonia => tr('High ammonia', 'أمونيا مرتفعة'),
      ControlReason.lowOxygen => tr('Low oxygen', 'أكسجين منخفض'),
    };
    return demand.reading == null
        ? reason
        : '$reason · ${reading(demand.reading)} / ${tr('Limit', 'الحد')} ${demand.threshold}';
  }

  String position(ActuatorPosition? value) => switch (value) {
    ActuatorPosition.on => tr('On', 'تشغيل'),
    ActuatorPosition.off => tr('Off', 'إيقاف'),
    ActuatorPosition.open => tr('Open', 'مفتوح'),
    ActuatorPosition.closed => tr('Closed', 'مغلق'),
    null => '—',
  };

  void showStage(int i) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (_) => ListenableBuilder(
      listenable: demo,
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(names[i], style: Theme.of(context).textTheme.headlineSmall),
            Text(status(i)),
            const Divider(),
            ...details(i).map((d) => pair(d[0], d[1])),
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
          tr('Machine overview', 'مخطط الجهاز'),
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
            Text(
              '● ${tr('Active', 'نشط')}',
              style: const TextStyle(color: green),
            ),
            Text(
              '● ${tr('Waiting / idle', 'انتظار')}',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
        Text(
          tr(
            'Tap a machine component for details',
            'اضغطي على أي جزء لعرض التفاصيل',
          ),
        ),
      ],
    ),
  );
  String chartSensor = 'temperature-1';

  String criterionLabel(ReadinessCriterion criterion) => switch (criterion) {
    ReadinessCriterion.processingComplete => tr(
      'Processing complete',
      'اكتمال المعالجة',
    ),
    ReadinessCriterion.verificationEvidence => tr(
      'Verification evidence',
      'أدلة التحقق',
    ),
    ReadinessCriterion.sensorsAvailable => tr(
      'Sensors available',
      'المستشعرات متاحة',
    ),
    ReadinessCriterion.temperature => tr('Temperature', 'الحرارة'),
    ReadinessCriterion.moisture => tr('Moisture', 'الرطوبة'),
    ReadinessCriterion.oxygen => tr('Oxygen', 'الأكسجين'),
    ReadinessCriterion.ammonia => tr('Ammonia', 'الأمونيا'),
    ReadinessCriterion.actuatorsStopped => tr(
      'Actuators stopped',
      'المشغلات متوقفة',
    ),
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
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButton<String>(
            value: selected,
            isExpanded: true,
            items: [
              for (final (id, label) in sensorLabels)
                DropdownMenuItem(value: id, child: Text(label)),
            ],
            onChanged: (value) => setState(() => chartSensor = value!),
          ),
          if (series.any((sample) => sample.value != null)) ...[
            SizedBox(
              height: 130,
              child: CustomPaint(painter: TrendPainter(series)),
            ),
            pair(
              '${clock(series.first.observedAt)} UTC',
              '${clock(series.last.observedAt)} UTC',
            ),
          ] else
            Text(tr('No readings available', 'لا توجد قراءات متاحة')),
        ],
      ),
    );
  }

  Widget reactor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${tr('Reactor · Batch', 'الرياكتور · الدفعة')} ${batchLabel(reactorId)}',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      for (final (id, label) in sensorLabels)
        panel(pair(label, sensorReading(id))),
      if (!snapshot.capabilities.oxygenInstalled)
        panel(pair('O₂', tr('Not installed', 'غير مركّب'))),
      trend(),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Composting controls', 'التحكم في التسميد')),
            for (final actuator in snapshot.actuators) ...[
              pair(
                actuatorLabel(actuator.kind),
                '${position(actuator.commanded)} / ${position(actuator.confirmed)}',
              ),
              for (final demand in actuator.demands) Text(demandLabel(demand)),
            ],
            Text(tr('Requested / confirmed', 'مطلوب / مؤكد')),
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
                  '${actuatorLabel(event.actuator!.kind)} · ${commandLabel(event.result!, widget.ar)}',
                ),
                subtitle: Text(
                  [
                    simulationLabel(event.reasonCode!, widget.ar),
                    ...event.actuator!.demands.map(demandLabel),
                    '${clock(event.startedAt)} – ${clock(event.endedAt!)}',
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
            Text(tr('Readiness assessment', 'تقييم الجاهزية')),
            pair(tr('Maturity', 'النضج'), maturity(batch(reactorId))),
            pair(tr('Output', 'المخرجات'), status(Subsystem.output.index)),
            for (final entry in snapshot.readiness.entries)
              pair(criterionLabel(entry.key), switch (entry.value) {
                CriterionStatus.met => tr('Met', 'مستوفى'),
                CriterionStatus.unmet => tr('Pending', 'غير مستوفى'),
                CriterionStatus.notMeasured => tr('Not measured', 'غير مقاس'),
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
                child: Icon(icons[i], color: green),
              ),
              title: Text(names[i]),
              subtitle: Text(status(i)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showStage(i),
            ),
          ),
          if (i < 6) const Icon(Icons.arrow_downward, color: Colors.grey),
        ],
      ),
    ),
  );
  Widget home() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      twin(),
      Row(
        children: [
          Expanded(
            child: metric(
              tr('Buffer batch', 'دفعة البفر'),
              batchLabel(bufferId),
            ),
          ),
          Expanded(
            child: metric(
              tr('Reactor batch', 'دفعة الرياكتور'),
              batchLabel(reactorId),
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: metric(
              tr('Organic waste', 'المواد العضوية'),
              reading(sample('buffer-weight')),
            ),
          ),
          Expanded(
            child: metric(
              tr('Temperature', 'الحرارة'),
              reading(sample('temperature-1')),
            ),
          ),
        ],
      ),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('Currently happening', 'العمليات الحالية'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            TextButton(
              onPressed: () => setState(() => page = 1),
              child: Text(tr('View all processes', 'عرض جميع العمليات')),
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
        Text(tr('Simulation controls only', 'التحكم بالمحاكاة فقط')),
        DropdownButton<SimulationScenario>(
          isExpanded: true,
          value: demo.scenario,
          items: [
            for (final scenario in SimulationScenario.values)
              DropdownMenuItem(
                value: scenario,
                child: Text(
                  scenarioLabel(scenario, widget.ar),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => demo.reset(value!),
        ),
        SwitchListTile(
          title: Text(tr('Run simulation', 'تشغيل المحاكاة')),
          value: demo.running,
          onChanged: demo.setRunning,
        ),
        pair(tr('Speed', 'السرعة'), ''),
        SegmentedButton<int>(
          segments: [
            for (final speed in [1, 2, 4])
              ButtonSegment(value: speed, label: Text('$speed×')),
          ],
          selected: {demo.speed},
          onSelectionChanged: (selection) => demo.setSpeed(selection.single),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => demo.reset(),
          child: Text(tr('Reset simulation', 'إعادة المحاكاة')),
        ),
        if (snapshot.subsystems.values.any(
          (state) => state.state == OperatingState.fault,
        ))
          OutlinedButton(
            onPressed: switch (demo.commandResult?.status) {
              CommandStatus.requested || CommandStatus.acknowledged => null,
              _ => demo.retryPreparation,
            },
            child: Text(tr('Retry preparation', 'إعادة محاولة التجهيز')),
          ),
        if (demo.commandResult case final result?)
          Text(commandLabel(result.status, widget.ar)),
      ],
    ),
  );

  Widget history() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Batch records', 'سجل الدفعات')),
        for (final record in snapshot.batches.reversed)
          ExpansionTile(
            key: PageStorageKey(record.id),
            title: Text('${batchLabel(record.id)} · ${maturity(record)}'),
            subtitle: Text(clock(record.updatedAt)),
            children: [
              pair(
                tr('Organic weight', 'الوزن العضوي'),
                grams(record.organicGrams),
              ),
              pair(
                tr('Sawdust target / actual', 'هدف النشارة / المضاف'),
                '${grams(record.sawdustTargetGrams)} / ${grams(record.sawdustGrams)}',
              ),
              pair(
                tr('Output weight', 'وزن المخرجات'),
                grams(record.outputGrams),
              ),
              for (final event
                  in snapshot.events
                      .where((event) => event.batchId == record.id)
                      .toList()
                      .reversed
                      .take(35))
                pair(
                  simulationLabel(
                    event.reasonCode ?? event.kind.name,
                    widget.ar,
                  ),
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
        controls(),
        ListTile(
          title: Text(tr('Language', 'اللغة')),
          trailing: TextButton(
            onPressed: widget.toggle,
            child: Text(widget.ar ? 'English' : 'العربية'),
          ),
        ),
        pair(tr('Connection', 'الاتصال'), tr('Simulation only', 'محاكاة فقط')),
        Text(
          tr(
            'Account and device pairing will be added with Firebase.',
            'سيتم إضافة الحساب وربط الجهاز مع Firebase.',
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demo,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: const Text('EcoCompost'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => ListenableBuilder(
                listenable: demo,
                builder: (context, _) => AlertDialog(
                  title: Text(tr('Notifications', 'الإشعارات')),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (snapshot.alerts.isEmpty)
                          Text(tr('No alerts', 'لا تنبيهات')),
                        for (final alert in snapshot.alerts.reversed)
                          pair(
                            simulationLabel(alert.code, widget.ar),
                            clock(alert.raisedAt),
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
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(
              tr(
                'SIMULATION • Not connected to hardware',
                'محاكاة • غير متصل بالجهاز',
              ),
              style: const TextStyle(
                color: Colors.brown,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(switch (snapshot.telemetry) {
              TelemetryStatus.live => tr(
                'Simulated telemetry live',
                'بيانات المحاكاة مباشرة',
              ),
              TelemetryStatus.stale => simulationLabel(
                'stale_telemetry',
                widget.ar,
              ),
              TelemetryStatus.disconnected => simulationLabel(
                'disconnected',
                widget.ar,
              ),
            }),
            Text(
              '${tr('Last reading', 'آخر قراءة')} · ${clock(snapshot.observedAt)} UTC',
            ),
            const SizedBox(height: 12),
            [home, process, reactor, history, settings][page](),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: (v) => setState(() => page = v),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            label: tr('Home', 'الرئيسية'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_tree_outlined),
            label: tr('Process', 'المراحل'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.monitor_heart_outlined),
            label: tr('Reactor', 'الرياكتور'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.history),
            label: tr('History', 'السجل'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: tr('Profile', 'الحساب'),
          ),
        ],
      ),
    ),
  );
}
