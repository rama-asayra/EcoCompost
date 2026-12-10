import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';

String simulationLabel(String code, bool ar) {
  final label = switch (code) {
    'idle' => ('Idle', 'متوقف'),
    'capturing' => ('Capturing waste image', 'التقاط صورة للنفايات'),
    'conveying' => ('Organic (demo)', 'عضوي (محاكاة)'),
    'rejecting' => ('Rejecting non-organic waste', 'رفض نفايات غير عضوية'),
    'rejected' => ('Non-organic waste rejected', 'رُفضت نفايات غير عضوية'),
    'intake_blocked' => ('Intake interlocked', 'الإدخال مقفل'),
    'settling' => ('Settling', 'استقرار المواد'),
    'cutting' => ('Cutting', 'تقطيع'),
    'pressing' => ('Pressing', 'كبس'),
    'delivered' => ('Delivered to buffer', 'وصلت إلى المخزن'),
    'collecting' => ('Collecting', 'تجميع'),
    'stabilizing' => ('Stabilizing weight', 'استقرار الوزن'),
    'capacity_reached' => ('Capacity reached', 'بلغ السعة'),
    'weight_frozen' => ('Stable weight locked', 'تم تثبيت الوزن'),
    'dispensing' => ('Dispensing sawdust', 'إضافة النشارة'),
    'dose_verified' => ('Dose verified', 'تم التحقق من الجرعة'),
    'dosing_timeout' => ('Dosing timed out', 'انتهت مهلة إضافة النشارة'),
    'awaiting_transfer' => ('Awaiting transfer', 'بانتظار النقل'),
    'reactor_occupied' => ('Reactor occupied', 'المفاعل مشغول'),
    'transferring' => ('Transferring', 'جارٍ النقل'),
    'transfer_confirmed' => ('Transfer confirmed', 'تأكد النقل'),
    'transfer_failed' => ('Transfer unconfirmed', 'لم يتأكد النقل'),
    'processing' => ('Processing', 'جارٍ المعالجة'),
    'processing_complete' => ('Processing complete', 'اكتملت المعالجة'),
    'maturity_unverified' => ('Maturity unverified', 'النضج غير مؤكد'),
    'readiness_blocked' => ('Readiness interlock active', 'قفل الجاهزية نشط'),
    'readiness_verified' => (
      'Readiness verified (simulated)',
      'الجاهزية مؤكدة (محاكاة)',
    ),
    'discharging' => ('Discharging', 'جارٍ التفريغ'),
    'discharged' => ('Discharged', 'اكتمل التفريغ'),
    'sensor_unavailable' => ('Sensor unavailable', 'المستشعر غير متاح'),
    'stale_telemetry' => ('Stale telemetry', 'بيانات قديمة'),
    'disconnected' => ('Device disconnected', 'الجهاز غير متصل'),
    'control_demand' => ('Control request', 'طلب التحكم'),
    'no_control_demand' => (
      'Control demand cleared',
      'انتهت الحاجة إلى التحكم',
    ),
    'control_request_superseded' => (
      'Control request superseded',
      'تم استبدال طلب التحكم',
    ),
    _ => (code, code),
  };
  return ar ? label.$2 : label.$1;
}

String scenarioLabel(SimulationScenario scenario, bool ar) {
  final label = switch (scenario) {
    SimulationScenario.normal => (
      'Normal concurrent operation',
      'التشغيل المتزامن',
    ),
    SimulationScenario.rejection => (
      'Non-organic waste rejection',
      'رفض النفايات غير العضوية',
    ),
    SimulationScenario.occupiedBuffer => (
      'Collect with reactor occupied',
      'التجميع أثناء انشغال المفاعل',
    ),
    SimulationScenario.capacity => (
      'Buffer capacity reached',
      'بلوغ سعة المخزن',
    ),
    SimulationScenario.dosing => ('Sawdust dosing', 'إضافة النشارة'),
    SimulationScenario.dosingFailure => (
      'Dosing timeout',
      'انتهاء مهلة الإضافة',
    ),
    SimulationScenario.transfer => ('Successful transfer', 'نقل ناجح'),
    SimulationScenario.blockedTransfer => ('Blocked transfer', 'النقل محظور'),
    SimulationScenario.transferFailure => (
      'Unconfirmed transfer and retry',
      'نقل غير مؤكد وإعادة المحاولة',
    ),
    SimulationScenario.highTemperature => ('High temperature', 'حرارة مرتفعة'),
    SimulationScenario.lowMoisture => ('Low moisture', 'رطوبة منخفضة'),
    SimulationScenario.lowOxygen => (
      'Low oxygen (optional sensor fitted)',
      'أكسجين منخفض (مستشعر اختياري)',
    ),
    SimulationScenario.oxygenUnavailable => (
      'Oxygen sensor fault (optional sensor fitted)',
      'عطل مستشعر الأكسجين الاختياري',
    ),
    SimulationScenario.highAmmonia => ('High ammonia', 'أمونيا مرتفعة'),
    SimulationScenario.sensorUnavailable => (
      'Sensor unavailable',
      'مستشعر غير متاح',
    ),
    SimulationScenario.staleTelemetry => ('Stale telemetry', 'بيانات قديمة'),
    SimulationScenario.disconnected => (
      'Device disconnected',
      'الجهاز غير متصل',
    ),
    SimulationScenario.unverifiedMaturity => (
      'Completion without verified maturity',
      'اكتمال دون تأكيد النضج',
    ),
    SimulationScenario.verifiedDischarge => (
      'Verified readiness and discharge',
      'تأكيد الجاهزية والتفريغ',
    ),
  };
  return ar ? label.$2 : label.$1;
}

String commandLabel(CommandStatus status, bool ar) {
  final label = switch (status) {
    CommandStatus.requested => ('Requested', 'طُلب'),
    CommandStatus.acknowledged => ('Acknowledged', 'تم الاستلام'),
    CommandStatus.executed => ('Executed', 'نُفّذ'),
    CommandStatus.rejected => ('Rejected', 'رُفض'),
    CommandStatus.failed => ('Failed', 'فشل'),
    CommandStatus.timedOut => ('Timed out', 'انتهت المهلة'),
  };
  return ar ? label.$2 : label.$1;
}
