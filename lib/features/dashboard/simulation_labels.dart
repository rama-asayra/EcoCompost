import '../../l10n/eco_localizations.dart';
import '../../data/simulation/simulation_scenario.dart';
import '../../domain/machine_models.dart';
import 'machine_presentation.dart';
import '../reactor/reactor_labels.dart';
import '../reactor/reactor_overview.dart';

String simulationLabel(String code, EcoLocalizations strings) {
  if (code.startsWith('control_fault_')) {
    final stage = Subsystem.values
        .where((s) => code == 'control_fault_${s.name}')
        .firstOrNull;
    if (stage != null) {
      return strings.controlFaultIn(
        MachinePresentation(strings).subsystem(stage),
      );
    }
  }
  if (code.startsWith('control_sensor_')) {
    final channel = ReactorChannel.values
        .where((s) => code == 'control_sensor_${s.id}')
        .firstOrNull;
    if (channel != null) {
      return strings.controlSensorMissing(
        reactorChannelLabel(channel, strings),
      );
    }
  }
  for (final reason in [
    ControlReason.highTemperature,
    ControlReason.highAmmonia,
    ControlReason.lowOxygen,
  ]) {
    if (code == 'control_fan_${reason.name}') {
      return strings.controlFanSafety(
        MachinePresentation(strings).controlReason(reason),
      );
    }
    if (code == 'control_heater_${reason.name}') {
      return strings.controlHeaterSafety(
        MachinePresentation(strings).controlReason(reason),
      );
    }
  }
  final label = switch (code) {
    'lowTemperature' => strings.lowTemperature,
    'lowMoisture' => strings.lowMoisture,
    'lowOxygen' => strings.lowOxygen,
    'highTemperature' => strings.highTemperature,
    'highAmmonia' => strings.highAmmonia,
    'control_automatic' => strings.controlAutomatic,
    'control_manual' => strings.controlManual,
    'manual_requested' => strings.requested,
    'manual_acknowledged' => strings.controlPending,
    'manual_executed' => strings.controlConfirmed,
    'manual_rejected' => strings.rejected,
    'manual_failed' => strings.failed,
    'manual_timedOut' => strings.timedOut,
    'control_no_reactor' => strings.controlNoReactor,
    'control_processing_complete' => strings.controlProcessingEnded,
    'control_processing_required' => strings.controlNeedsProcessing,
    'control_transfer_active' => strings.controlTransferBusy,
    'control_output_active' => strings.controlOutputBusy,
    'control_batch_changed' => strings.controlBatchChanged,
    'control_temperature_limit' => strings.controlTempLimit,
    'control_moisture_limit' => strings.controlMoistureLimit,
    'control_sprayer_running' => strings.controlWaitSprayer,
    'control_heater_running' => strings.controlWaitHeater,
    'unsupported_command' => strings.controlUnsupported,
    'control_interlocked' => strings.controlBlocked,
    'control_sensor_required' => strings.controlSensorRequired,
    'safety_fan_required' => strings.controlFanRequired,
    'manual_required' => strings.controlManualRequired,
    'control_pending' => strings.controlBusy,
    'control_unconfirmed' => strings.controlUnconfirmed,
    'telemetry_unavailable' => strings.unavailable,
    'simulation_reset' => strings.resetSimulation,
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
