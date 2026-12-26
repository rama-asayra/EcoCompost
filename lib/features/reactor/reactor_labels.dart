import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import 'reactor_overview.dart';

String reactorChannelLabel(ReactorChannel channel, EcoLocalizations s) =>
    switch (channel) {
      ReactorChannel.firstTemperature => s.temperatureProbe1,
      ReactorChannel.secondTemperature => s.temperatureProbe2,
      ReactorChannel.moisture => s.moisture,
      ReactorChannel.ammonia => s.ammoniaSymbol,
      ReactorChannel.weight => s.reactorWeight,
      ReactorChannel.oxygen => s.oxygenSymbol,
    };

String reactorUnit(SensorUnit unit, EcoLocalizations s) => switch (unit) {
  SensorUnit.celsius => s.unitCelsius,
  SensorUnit.percent => s.unitPercent,
  SensorUnit.partsPerMillion => s.unitPpm,
  SensorUnit.grams => s.unitGrams,
  SensorUnit.raw => s.reactorRawUnit,
  SensorUnit.ph => s.unitPh,
};

String reactorReferenceLabel(
  ReactorReference range,
  EcoLocalizations s,
  String Function(double) format,
) {
  final unit = reactorUnit(range.unit, s);
  return [
    if (range.minimum case final value?)
      s.labelValue(s.reactorMin, s.formattedReading(format(value), unit)),
    if (range.maximum case final value?)
      s.labelValue(s.reactorMax, s.formattedReading(format(value), unit)),
  ].join(' · ');
}
