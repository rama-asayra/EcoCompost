enum SimulationScenario {
  normal,
  rejection,
  occupiedBuffer,
  capacity,
  dosing,
  dosingFailure,
  transfer,
  blockedTransfer,
  transferFailure,
  highTemperature,
  lowMoisture,
  lowOxygen,
  oxygenUnavailable,
  highAmmonia,
  sensorUnavailable,
  staleTelemetry,
  disconnected,
  unverifiedMaturity,
  verifiedDischarge,
}

class SimulationParameters {
  const SimulationParameters({
    this.capacityGrams = 800,
    this.preparationGrams = 600,
    this.portionGrams = 200,
    this.sawdustRatio = .2,
    this.stableSteps = 2,
    this.processingSteps = 36,
    this.freshnessSteps = 3,
    this.heatingBelow = 42,
    this.coolingAbove = 60,
    this.wateringBelow = 48,
    this.monitoringMoistureMaximum = 65,
    this.monitoringTemperatureDifferenceMaximum = 5,
    this.stabilitySteps = 10,
    this.temperatureSpread = 2,
    this.weightSpread = 5,
    this.ammoniaSpread = 1,
    this.oxygenFanBelow = 12,
    this.ammoniaFanAbove = 14,
    this.temperatureHysteresis = 2,
    this.moistureHysteresis = 3,
    this.ammoniaHysteresis = 2,
    this.oxygenHysteresis = 1,
    this.sensorFilterAlpha = .5,
    this.minimumOnSteps = 2,
    this.minimumOffSteps = 2,
    this.mixingIntervalSteps = 10,
    this.mixingRunSteps = 3,
    this.ventilationIntervalSteps = 12,
    this.ventilationRunSteps = 3,
    this.dischargeBelow = 45,
    this.dischargeMoistureMinimum = 45,
    this.dischargeAmmoniaMaximum = 10,
    this.dischargeOxygenMinimum = 13,
    this.requireOxygenForDischarge = false,
  }) : assert(
         capacityGrams > 0 &&
             preparationGrams > 0 &&
             preparationGrams <= capacityGrams,
       ),
       assert(portionGrams > 0 && portionGrams <= capacityGrams),
       assert(
         sawdustRatio > 0 &&
             stableSteps > 0 &&
             processingSteps > 0 &&
             freshnessSteps > 0,
       ),
       assert(sensorFilterAlpha > 0 && sensorFilterAlpha <= 1),
       assert(minimumOnSteps >= 0 && minimumOffSteps >= 0),
       assert(
         temperatureHysteresis >= 0 &&
             moistureHysteresis >= 0 &&
             ammoniaHysteresis >= 0 &&
             oxygenHysteresis >= 0,
       ),
       assert(mixingRunSteps > 0 && mixingRunSteps < mixingIntervalSteps),
       assert(
         ventilationRunSteps > 0 &&
             ventilationRunSteps < ventilationIntervalSteps,
       );

  final double capacityGrams, preparationGrams, portionGrams, sawdustRatio;
  final int stableSteps, processingSteps, freshnessSteps;
  final double heatingBelow,
      coolingAbove,
      wateringBelow,
      oxygenFanBelow,
      ammoniaFanAbove;
  final double temperatureHysteresis,
      moistureHysteresis,
      ammoniaHysteresis,
      oxygenHysteresis;
  final double sensorFilterAlpha;
  final int minimumOnSteps, minimumOffSteps;
  final int mixingIntervalSteps,
      mixingRunSteps,
      ventilationIntervalSteps,
      ventilationRunSteps;
  final double dischargeBelow,
      dischargeMoistureMinimum,
      dischargeAmmoniaMaximum,
      dischargeOxygenMinimum;
  final bool requireOxygenForDischarge;
  final int stabilitySteps;
  final double temperatureSpread, weightSpread, ammoniaSpread;
  final double? monitoringMoistureMaximum,
      monitoringTemperatureDifferenceMaximum;
}
