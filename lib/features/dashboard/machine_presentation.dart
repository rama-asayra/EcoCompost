import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/tokens.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';

class MachinePresentation {
  const MachinePresentation(this.strings);

  final EcoLocalizations strings;

  String number(double value, int digits) => NumberFormat.decimalPatternDigits(
    locale: strings.localeName,
    decimalDigits: digits,
  ).format(value);

  String batchId(String? id) => id == null
      ? strings.noValue
      : strings.batchIdentifier(
          id.replaceAllMapped(
            RegExp(r'[0-9]'),
            (match) => number(double.parse(match[0]!), 0),
          ),
        );

  String grams(double? value) => value == null
      ? strings.noValue
      : strings.formattedReading(number(value, 0), strings.unitGrams);

  String clock(DateTime time) =>
      DateFormat.yMMMd(strings.localeName).add_jms().format(time.toLocal());

  String subsystem(Subsystem value) => switch (value) {
    Subsystem.intake => strings.aiConveyor,
    Subsystem.cuttingPress => strings.cuttingPress,
    Subsystem.buffer => strings.buffer,
    Subsystem.dosing => strings.sawdustDosing,
    Subsystem.transfer => strings.batchTransfer,
    Subsystem.reactor => strings.reactor,
    Subsystem.output => strings.output,
  };

  String actuator(ActuatorKind kind) => switch (kind) {
    ActuatorKind.mixer => strings.mixer,
    ActuatorKind.heater => strings.heatingPads,
    ActuatorKind.waterPump => strings.waterSprayer,
    ActuatorKind.ventilationFan => strings.ventilationFan,
  };

  String controlReason(ControlReason reason) => switch (reason) {
    ControlReason.periodicMixing => strings.periodicMixing,
    ControlReason.periodicAeration => strings.periodicAeration,
    ControlReason.lowTemperature => strings.lowTemperature,
    ControlReason.lowMoisture => strings.lowMoisture,
    ControlReason.highTemperature => strings.highTemperature,
    ControlReason.highAmmonia => strings.highAmmonia,
    ControlReason.lowOxygen => strings.lowOxygen,
  };

  String position(ActuatorPosition? value) => switch (value) {
    ActuatorPosition.on => strings.on,
    ActuatorPosition.off => strings.off,
    ActuatorPosition.open => strings.open,
    ActuatorPosition.closed => strings.closed,
    null => strings.noValue,
  };

  String maturity(BatchRecord? record) => switch (record?.maturity) {
    MaturityStatus.verified => strings.verifiedSimulated,
    MaturityStatus.unverified => strings.unverified,
    null => strings.noValue,
  };
}

EcoStatus operatingStatus(OperatingState state) => switch (state) {
  OperatingState.active => EcoStatus.active,
  OperatingState.completed => EcoStatus.completed,
  OperatingState.waiting => EcoStatus.waiting,
  OperatingState.idle => EcoStatus.idle,
  OperatingState.blocked => EcoStatus.interlocked,
  OperatingState.fault => EcoStatus.fault,
  OperatingState.unavailable => EcoStatus.unavailable,
};

IconData subsystemIcon(Subsystem value) => switch (value) {
  Subsystem.intake => Icons.camera_alt_outlined,
  Subsystem.cuttingPress => Icons.content_cut,
  Subsystem.buffer => Icons.inventory_2_outlined,
  Subsystem.dosing => Icons.grain,
  Subsystem.transfer => Icons.swap_vert,
  Subsystem.reactor => Icons.device_thermostat,
  Subsystem.output => Icons.eco_outlined,
};

IconData actuatorIcon(ActuatorKind kind) => switch (kind) {
  ActuatorKind.mixer => Icons.rotate_right,
  ActuatorKind.heater => Icons.local_fire_department_outlined,
  ActuatorKind.waterPump => Icons.water_drop_outlined,
  ActuatorKind.ventilationFan => Icons.air,
};
