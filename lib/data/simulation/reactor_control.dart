import '../../domain/machine_models.dart';
import 'simulation_scenario.dart';

/// Latches sensor-driven requests independently through their hysteresis bands.
class ReactorControl {
  ReactorControl(this.parameters);

  final SimulationParameters parameters;
  final _latched = <ControlReason>{};

  void reset() => _latched.clear();
  Iterable<ControlReason> get latched => _latched;
  void restore(Iterable<ControlReason> reasons) => _latched
    ..clear()
    ..addAll(reasons);

  Map<ActuatorKind, List<ControlDemand>> evaluate(
    List<SensorSample> samples, {
    required int age,
    required bool processing,
  }) {
    SensorSample? sample(String id) =>
        samples.where((sample) => sample.sensorId == id).firstOrNull;
    final first = sample('temperature-1');
    final second = sample('temperature-2');
    final bothTemperaturesAvailable =
        first?.value != null && second?.value != null;
    final hottest = bothTemperaturesAvailable
        ? (first!.value! >= second!.value! ? first : second)
        : (first?.value != null ? first : second);
    final moisture = sample('moisture');
    final ammonia = sample('ammonia');
    final oxygen = sample('oxygen');

    final heat = _threshold(
      ControlReason.lowTemperature,
      processing && bothTemperaturesAvailable ? hottest : null,
      parameters.heatingBelow,
      parameters.temperatureHysteresis,
      below: true,
    );
    final water = _threshold(
      ControlReason.lowMoisture,
      processing ? moisture : null,
      parameters.wateringBelow,
      parameters.moistureHysteresis,
      below: true,
    );
    final hot = _threshold(
      ControlReason.highTemperature,
      hottest,
      parameters.coolingAbove,
      parameters.temperatureHysteresis,
    );
    final gas = _threshold(
      ControlReason.highAmmonia,
      ammonia,
      parameters.ammoniaFanAbove,
      parameters.ammoniaHysteresis,
    );
    final lowOxygen = _threshold(
      ControlReason.lowOxygen,
      processing ? oxygen : null,
      parameters.oxygenFanBelow,
      parameters.oxygenHysteresis,
      below: true,
    );
    return {
      ActuatorKind.mixer: [
        if (processing &&
            age % parameters.mixingIntervalSteps < parameters.mixingRunSteps)
          const ControlDemand(ControlReason.periodicMixing),
      ],
      ActuatorKind.heater: [?heat],
      ActuatorKind.waterPump: [?water],
      ActuatorKind.ventilationFan: [
        ?gas,
        ?hot,
        ?lowOxygen,
        if (processing &&
            age % parameters.ventilationIntervalSteps <
                parameters.ventilationRunSteps)
          const ControlDemand(ControlReason.periodicAeration),
      ],
    };
  }

  ControlDemand? _threshold(
    ControlReason reason,
    SensorSample? reading,
    double threshold,
    double hysteresis, {
    bool below = false,
  }) {
    final held = _latched.contains(reason);
    final limit = held
        ? threshold + (below ? hysteresis : -hysteresis)
        : threshold;
    final value = reading?.value;
    final requested = value != null && (below ? value < limit : value > limit);
    if (!requested) {
      _latched.remove(reason);
      return null;
    }
    _latched.add(reason);
    return ControlDemand(reason, reading: reading, threshold: limit);
  }
}
