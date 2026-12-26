import '../../domain/machine_models.dart';

enum ReactorChannel {
  firstTemperature('temperature-1', SensorKind.temperature, SensorUnit.celsius),
  secondTemperature(
    'temperature-2',
    SensorKind.temperature,
    SensorUnit.celsius,
  ),
  moisture('moisture', SensorKind.moisture, SensorUnit.percent),
  ammonia('ammonia', SensorKind.ammonia, SensorUnit.partsPerMillion),
  weight('reactor-weight', SensorKind.weight, SensorUnit.grams),
  oxygen('oxygen', SensorKind.oxygen, SensorUnit.percent);

  const ReactorChannel(this.id, this.kind, this.unit);
  final String id;
  final SensorKind kind;
  final SensorUnit unit;
}

enum ReactorCondition { below, above, within, unconfigured, unavailable }

enum ReactorEvidence { satisfied, unsatisfied, insufficient, notApplicable }

/// Projects one reported snapshot. History never falls back to a previous batch.
class ReactorOverview {
  const ReactorOverview(this.snapshot, {this.held = false});
  final bool held;
  bool get recorded => held || snapshot.telemetry != TelemetryStatus.live;
  final MachineSnapshot snapshot;

  SubsystemState? get stage => snapshot.subsystems[Subsystem.reactor];
  String? get batchId => stage?.batchId;
  BatchRecord? get batch =>
      snapshot.batches.where((record) => record.id == batchId).firstOrNull;
  SubsystemState? get output {
    final report = snapshot.subsystems[Subsystem.output];
    return batchId != null && report?.batchId == batchId ? report : null;
  }

  Iterable<ReactorChannel> get channels =>
      ReactorChannel.values.where(installed);

  bool installed(ReactorChannel channel) =>
      channel != ReactorChannel.oxygen || snapshot.capabilities.oxygenInstalled;

  bool _matches(SensorSample sample, ReactorChannel channel) =>
      installed(channel) &&
      batchId != null &&
      sample.batchId == batchId &&
      sample.sensorId == channel.id &&
      sample.kind == channel.kind &&
      !sample.observedAt.isAfter(snapshot.observedAt) &&
      (snapshot.source != DataSource.hardware ||
          sample.quality != SampleQuality.simulated);

  SensorSample? current(ReactorChannel channel) => snapshot.samples.reversed
      .where((sample) => _matches(sample, channel))
      .fold<SensorSample?>(
        null,
        (latest, sample) =>
            latest == null || sample.observedAt.isAfter(latest.observedAt)
            ? sample
            : latest,
      );

  List<SensorSample> history(ReactorChannel channel) {
    final byTime = <DateTime, SensorSample>{
      for (final sample in [...snapshot.recentSamples, ...snapshot.samples])
        if (_matches(sample, channel)) sample.observedAt: sample,
    };
    return byTime.values.toList()
      ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
  }

  double? engineeringValue(SensorSample? sample, ReactorChannel channel) {
    final value = sample?.value;
    return sample?.quality != SampleQuality.unavailable &&
            sample?.unit == channel.unit &&
            value != null &&
            value.isFinite
        ? value
        : null;
  }

  ReactorReference? reference(ReactorChannel channel) {
    final reference = snapshot.reactorReferences?.conditions[channel.kind];
    return installed(channel) && reference?.unit == channel.unit
        ? reference
        : null;
  }

  ReactorCondition condition(ReactorChannel channel) {
    final value = engineeringValue(current(channel), channel);
    if (value == null) return ReactorCondition.unavailable;
    final range = reference(channel);
    if (range == null || (range.minimum == null && range.maximum == null)) {
      return ReactorCondition.unconfigured;
    }
    if (range.minimum case final min? when value < min) {
      return ReactorCondition.below;
    }
    if (range.maximum case final max? when value > max) {
      return ReactorCondition.above;
    }
    return ReactorCondition.within;
  }

  ({double value, DateTime at})? get temperatureDifference {
    final first = current(ReactorChannel.firstTemperature);
    final second = current(ReactorChannel.secondTemperature);
    final a = engineeringValue(first, ReactorChannel.firstTemperature);
    final b = engineeringValue(second, ReactorChannel.secondTemperature);
    if (a == null || b == null || first!.observedAt != second!.observedAt) {
      return null;
    }
    return (value: (a - b).abs(), at: first.observedAt);
  }

  double? get differenceLimit =>
      snapshot.reactorReferences?.maxTemperatureDifference;

  Duration? get processingDuration {
    if (batchId == null) return null;
    final start = snapshot.events.reversed
        .where(
          (event) =>
              event.batchId == batchId &&
              event.subsystem == Subsystem.reactor &&
              event.kind == ProcessEventKind.transition &&
              event.reasonCode == 'processing',
        )
        .firstOrNull
        ?.startedAt;
    if (start == null) return null;
    final DateTime end;
    if (stage?.reasonCode == 'processing_complete') {
      end = stage!.updatedAt;
    } else if (stage?.reasonCode == 'processing') {
      end = snapshot.observedAt;
    } else {
      return null;
    }
    if (end.isAfter(snapshot.observedAt) || end.isBefore(start)) return null;
    return end.difference(start);
  }

  ReactorEvidence stability(ReactorChannel channel) {
    final refs = snapshot.reactorReferences;
    final window = refs?.stabilityWindow;
    final interval = refs?.sampleInterval;
    final limit = refs?.maximumSpread[channel.kind];
    if (window == null ||
        interval == null ||
        limit == null ||
        window <= Duration.zero ||
        interval <= Duration.zero ||
        current(channel)?.observedAt != snapshot.observedAt) {
      return ReactorEvidence.insufficient;
    }
    final start = snapshot.observedAt.subtract(window);
    var previous = snapshot.observedAt;
    var min = double.infinity;
    var max = double.negativeInfinity;
    for (final sample in history(channel).reversed) {
      final value = engineeringValue(sample, channel);
      if (value == null || previous.difference(sample.observedAt) > interval) {
        return ReactorEvidence.insufficient;
      }
      previous = sample.observedAt;
      if (value < min) min = value;
      if (value > max) max = value;
      if (!previous.isAfter(start)) {
        return max - min <= limit
            ? ReactorEvidence.satisfied
            : ReactorEvidence.unsatisfied;
      }
    }
    return ReactorEvidence.insufficient;
  }

  ReactorEvidence get durationEvidence {
    final results = [
      for (final channel in channels)
        if (snapshot.reactorReferences?.maximumSpread.containsKey(
              channel.kind,
            ) ??
            false)
          stability(channel),
    ];
    if (results.isEmpty || results.contains(ReactorEvidence.insufficient)) {
      return ReactorEvidence.insufficient;
    }
    return results.contains(ReactorEvidence.unsatisfied)
        ? ReactorEvidence.unsatisfied
        : ReactorEvidence.satisfied;
  }

  ReactorEvidence evidence(ReadinessCriterion criterion) {
    final reported = batchId == null ? null : snapshot.readiness[criterion];
    if (criterion == ReadinessCriterion.oxygen &&
        !snapshot.capabilities.oxygenInstalled) {
      // An absent probe is only exempt when the reported policy has no unmet criterion.
      return reported == CriterionStatus.unmet
          ? ReactorEvidence.unsatisfied
          : snapshot.reactorReferences?.oxygenRequired == true
          ? ReactorEvidence.insufficient
          : ReactorEvidence.notApplicable;
    }
    return switch (reported) {
      CriterionStatus.met => ReactorEvidence.satisfied,
      CriterionStatus.unmet => ReactorEvidence.unsatisfied,
      CriterionStatus.notMeasured || null => ReactorEvidence.insufficient,
    };
  }

  bool get verified =>
      batch?.maturity == MaturityStatus.verified &&
      ReadinessCriterion.values.every(
        (key) => switch (evidence(key)) {
          ReactorEvidence.satisfied || ReactorEvidence.notApplicable => true,
          _ => false,
        },
      ) &&
      channels.every(
        (channel) => engineeringValue(current(channel), channel) != null,
      );

  ActuatorState? actuator(ActuatorKind kind) =>
      snapshot.actuators.where((state) => state.kind == kind).firstOrNull;

  Iterable<ProcessEvent> get actions => snapshot.events.reversed
      .where(
        (event) =>
            batchId != null &&
            event.batchId == batchId &&
            event.subsystem == Subsystem.reactor &&
            event.kind == ProcessEventKind.automaticAction,
      )
      .take(5);

  Iterable<MachineAlert> get alerts => snapshot.alerts.reversed.where(
    (alert) =>
        alert.resolvedAt == null &&
        (alert.subsystem == null ||
            alert.subsystem == Subsystem.reactor ||
            alert.subsystem == Subsystem.output) &&
        (alert.batchId == null || alert.batchId == batchId),
  );
}
