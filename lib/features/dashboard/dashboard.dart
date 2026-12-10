import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/demo/demo_controller.dart';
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
  final demo = DemoController();
  DemoFrame get frame => demo.value;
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

  List<String> get states => [
    frame.intakeActive
        ? tr('Inspecting / conveying', 'فحص ونقل')
        : tr('Idle', 'متوقف'),
    frame.pressActive ? tr('Cutting', 'تقطيع') : tr('Idle', 'متوقف'),
    frame.collecting
        ? tr('Collecting', 'تجميع')
        : tr('Locked for dosing / transfer', 'مغلق للتجهيز'),
    frame.dosing ? tr('Dispensing', 'إضافة') : tr('Waiting', 'انتظار'),
    frame.transferring ? tr('Transferring', 'نقل') : tr('Waiting', 'انتظار'),
    frame.transferring
        ? tr('Loading', 'تحميل')
        : frame.discharging
        ? tr('Discharging processed material', 'تفريغ المواد المعالجة')
        : tr('Processing', 'معالجة'),
    frame.discharging ? tr('Discharging', 'تفريغ') : tr('Waiting', 'انتظار'),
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
        Text(b, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
  List<List<String>> details(int i) {
    switch (i) {
      case 0:
        return [
          [
            tr('Classification', 'التصنيف'),
            tr('Organic (demo)', 'عضوي (محاكاة)'),
          ],
          [
            tr('Conveyor command', 'أمر الناقل'),
            frame.intakeActive ? 'ON' : 'OFF',
          ],
        ];
      case 1:
        return [
          [
            tr('Cycle', 'الدورة'),
            frame.pressActive ? '${frame.pressCycle}/3' : '—',
          ],
        ];
      case 2:
        return [
          ['Batch', '#${frame.bufferBatch}'],
          [tr('Organic weight', 'وزن العضوي'), '${frame.organicGrams} g'],
          [
            tr('Reactor', 'الرياكتور'),
            frame.reactorAvailable
                ? tr('Available', 'متاح')
                : tr('Occupied', 'مشغول'),
          ],
        ];
      case 3:
        return [
          [
            tr('Target (demo ratio 20%)', 'الهدف (نسبة افتراضية ٢٠٪)'),
            '${frame.sawdustTarget} g',
          ],
          [tr('Added', 'المضاف'), '${frame.sawdustGrams} g'],
          [tr('Screw command', 'أمر السكرو'), frame.dosing ? 'ON' : 'OFF'],
        ];
      case 4:
        return [
          [
            tr('Transfer command', 'أمر النقل'),
            frame.transferring ? 'ON' : 'OFF',
          ],
        ];
      case 5:
        return [
          [
            tr('Temperature', 'الحرارة'),
            '${frame.temperature.toStringAsFixed(1)} °C',
          ],
          [tr('Moisture', 'الرطوبة'), '54%'],
          ['O₂', '15.2%'],
          ['NH₃', '8 ppm'],
          [tr('Weight', 'الوزن'), '1.42 kg'],
          [tr('Mixer command', 'أمر الخلاط'), frame.mixerOn ? 'ON' : 'OFF'],
        ];
      default:
        return [
          [tr('Maturity', 'النضج'), tr('Not verified', 'غير مؤكد')],
          [
            tr('Output command', 'أمر الإخراج'),
            frame.discharging ? 'ON' : 'OFF',
          ],
        ];
    }
  }

  void showStage(int i) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (_) => ListenableBuilder(
      listenable: demo,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(names[i], style: Theme.of(context).textTheme.headlineSmall),
            Text(states[i]),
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
                    painter: MachinePainter(frame.active, frame.tick),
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
  Widget reactor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${tr('Reactor · Batch', 'الرياكتور · الدفعة')} #${frame.reactorBatch}',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      ...[
        [
          tr('Temperature', 'الحرارة'),
          '${frame.temperature.toStringAsFixed(1)} °C',
          '45–60 °C',
          .65,
        ],
        [tr('Moisture', 'الرطوبة'), '54%', '50–60%', .54],
        ['O₂', '15.2%', '10–18%', .61],
        ['NH₃', '8 ppm', tr('Monitor trend', 'مراقبة الاتجاه'), .08],
        [
          tr('Weight', 'الوزن'),
          '1.42 kg',
          tr('Initial: 1.50 kg', 'الأولي: 1.50 kg'),
          .95,
        ],
      ].map(
        (d) => panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pair(d[0] as String, d[1] as String),
              Text(d[2] as String),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: d[3] as double,
                color: green,
                backgroundColor: const Color(0xffe4ece4),
              ),
            ],
          ),
        ),
      ),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Temperature trend · demo', 'منحنى الحرارة · محاكاة')),
            SizedBox(
              height: 130,
              width: double.infinity,
              child: CustomPaint(painter: TrendPainter()),
            ),
            const Text('08:00                 10:00                 12:00'),
          ],
        ),
      ),
      panel(
        Column(
          children: [
            Text(tr('Automatic control', 'التحكم التلقائي')),
            pair(
              tr('Mixer command', 'أمر الخلاط'),
              frame.mixerOn ? 'ON' : 'OFF',
            ),
            pair(tr('Heater', 'السخان'), 'OFF'),
            pair(tr('Water pump', 'المضخة'), 'OFF'),
            pair(tr('Air valve', 'صمام الهواء'), 'OPEN'),
          ],
        ),
      ),
      panel(
        Column(
          children: [
            Text(tr('Readiness assessment', 'تقييم الجاهزية')),
            pair(tr('Maturity', 'النضج'), tr('Not verified', 'غير مؤكد')),
            pair(tr('Output gate', 'بوابة الإخراج'), tr('Locked', 'مغلقة')),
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
                backgroundColor: frame.active[i]
                    ? const Color(0xffdceedd)
                    : Colors.grey.shade200,
                child: Icon(icons[i], color: green),
              ),
              title: Text(names[i]),
              subtitle: Text(states[i]),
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
              '#${frame.bufferBatch}',
            ),
          ),
          Expanded(
            child: metric(
              tr('Reactor batch', 'دفعة الرياكتور'),
              '#${frame.reactorBatch}',
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: metric(
              tr('Organic waste', 'المواد العضوية'),
              '${frame.organicGrams} g',
            ),
          ),
          Expanded(
            child: metric(
              tr('Temperature', 'الحرارة'),
              '${frame.temperature.toStringAsFixed(1)} °C',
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
              (i) => frame.active[i]
                  ? pair(names[i], states[i])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    ],
  );
  Widget controls() => panel(
    Column(
      children: [
        Text(tr('Simulation controls only', 'التحكم بالمحاكاة فقط')),
        SwitchListTile(
          title: Text(tr('Run simulation', 'تشغيل المحاكاة')),
          value: demo.running,
          onChanged: demo.setRunning,
        ),
        FilledButton(
          onPressed: demo.reset,
          child: Text(tr('Reset demo', 'إعادة المحاكاة')),
        ),
        const SizedBox(height: 12),
        Text(
          tr(
            'Physical commands are disabled until hardware integration and safety validation.',
            'أوامر الجهاز معطلة حتى الربط والتحقق من الأمان.',
          ),
        ),
      ],
    ),
  );
  Widget history() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('Demo batch history', 'سجل الدفعات التجريبي')),
        if (frame.completedCycles == 0)
          Text(
            tr(
              'No completed demo cycles yet',
              'لا توجد دورات محاكاة مكتملة بعد',
            ),
          ),
        ...List.generate(
          frame.completedCycles,
          (i) => pair(
            'Batch #${i + 1}',
            tr('Demo cycle ended', 'انتهت دورة المحاكاة'),
          ),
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
              builder: (_) => AlertDialog(
                title: Text(tr('Notifications', 'الإشعارات')),
                content: Text(
                  tr(
                    'Demo only: push notifications are not connected.',
                    'محاكاة فقط: الإشعارات الخارجية غير مربوطة.',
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
