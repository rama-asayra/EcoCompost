import '../../l10n/eco_localizations.dart';
import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';

String simulationLabel(String code, EcoLocalizations strings) {
  final label = switch (code) {
    'lowTemperature' => strings.lowTemperature,
    'lowMoisture' => strings.lowMoisture,
    'lowOxygen' => strings.lowOxygen,
    'highTemperature' => strings.highTemperature,
    'highAmmonia' => strings.highAmmonia,
    'idle' => strings.idle,
    'capturing' => strings.capturingWasteImage,
    'conveying' => strings.organicDemo,
    'rejecting' => strings.rejectingNonOrganicWaste,
    'rejected' => strings.nonOrganicWasteRejected,
    'intake_blocked' => strings.intakeInterlocked,
    'settling' => strings.settling,
    'cutting' => strings.cutting,
    'pressing' => strings.pressing,
    'delivered' => strings.deliveredToBuffer,
    'collecting' => strings.collecting,
    'stabilizing' => strings.stabilizingWeight,
    'capacity_reached' => strings.capacityReached,
    'weight_frozen' => strings.stableWeightLocked,
    'dispensing' => strings.dispensingSawdust,
    'dose_verified' => strings.doseVerified,
    'dosing_timeout' => strings.dosingTimedOut,
    'awaiting_transfer' => strings.awaitingTransfer,
    'reactor_occupied' => strings.reactorOccupied,
    'transferring' => strings.transferring,
    'transfer_confirmed' => strings.transferConfirmed,
    'transfer_failed' => strings.transferUnconfirmed,
    'processing' => strings.processing,
    'processing_complete' => strings.processingComplete2,
    'maturity_unverified' => strings.maturityUnverified,
    'readiness_blocked' => strings.readinessInterlockActive,
    'readiness_verified' => strings.readinessVerifiedSimulated,
    'discharging' => strings.discharging,
    'discharged' => strings.discharged,
    'sensor_unavailable' => strings.sensorUnavailable,
    'stale_telemetry' => strings.staleTelemetry,
    'disconnected' => strings.deviceDisconnected,
    'control_demand' => strings.controlRequest,
    'no_control_demand' => strings.controlDemandCleared,
    'control_request_superseded' => strings.controlRequestSuperseded,
    _ => strings.unknownStatus,
  };
  return label;
}

String scenarioLabel(SimulationScenario scenario, EcoLocalizations strings) {
  final label = switch (scenario) {
    SimulationScenario.normal => strings.normalConcurrentOperation,
    SimulationScenario.rejection => strings.nonOrganicWasteRejection,
    SimulationScenario.occupiedBuffer => strings.collectWithReactorOccupied,
    SimulationScenario.capacity => strings.bufferCapacityReached,
    SimulationScenario.dosing => strings.sawdustDosing,
    SimulationScenario.dosingFailure => strings.dosingTimeout,
    SimulationScenario.transfer => strings.successfulTransfer,
    SimulationScenario.blockedTransfer => strings.blockedTransfer,
    SimulationScenario.transferFailure => strings.unconfirmedTransferAndRetry,
    SimulationScenario.highTemperature => strings.highTemperature,
    SimulationScenario.lowMoisture => strings.lowMoisture,
    SimulationScenario.lowOxygen => strings.lowOxygenOptionalSensorFitted,
    SimulationScenario.oxygenUnavailable =>
      strings.oxygenSensorFaultOptionalSensorFitted,
    SimulationScenario.highAmmonia => strings.highAmmonia,
    SimulationScenario.sensorUnavailable => strings.sensorUnavailable2,
    SimulationScenario.staleTelemetry => strings.staleTelemetry,
    SimulationScenario.disconnected => strings.deviceDisconnected,
    SimulationScenario.unverifiedMaturity =>
      strings.completionWithoutVerifiedMaturity,
    SimulationScenario.verifiedDischarge =>
      strings.verifiedReadinessAndDischarge,
  };
  return label;
}

String commandLabel(CommandStatus status, EcoLocalizations strings) {
  final label = switch (status) {
    CommandStatus.requested => strings.requested,
    CommandStatus.acknowledged => strings.acknowledged,
    CommandStatus.executed => strings.executed,
    CommandStatus.rejected => strings.rejected,
    CommandStatus.failed => strings.failed,
    CommandStatus.timedOut => strings.timedOut,
  };
  return label;
}
