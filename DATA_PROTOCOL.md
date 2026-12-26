# Data protocol

## Application contracts

MachineRepository is device-scoped and exposes live machine snapshots and alerts, batch records and events, and sensor history by stable sensor ID and a half-open time range. The snapshot contains source, timestamp, subsystems, current batches, latest samples and actuator states. Use source timestamps for freshness and a configurable freshness policy. Send timestamps as UTC when the wire format is defined.

Preserve IDs across telemetry and history. Identify sensor kind, unit and quality separately. Distinct temperature probes have distinct IDs. An unavailable reading has no numeric value. Actuator requests and confirmations have independent timestamps. Automatic action events carry the trigger, actuator evidence, start and end. Discharge events carry final measured weight when available. Stable reason and alert codes allow localization.

Command results correlate by command ID and distinguish requested, acknowledged, executed, rejected, failed and timed out. Acknowledgement records receipt. Execution requires authoritative evidence. Hardware rejects unsafe requests locally. No transport or cloud implementation is included in this foundation.

The optional preparation target is an adapter-supplied snapshot value in grams. Home uses it to show buffer collection progress, independently of biological maturity.

## Simulation adapter

The repository replays the latest snapshot and publishes updates from a deterministic engine. It keeps batch events and sensor history in memory for the selected scenario. Snapshots carry a bounded recent sample window for charts, alerts, and readiness criteria. Stale and disconnected scenarios preserve the last reported source timestamp and values. An unavailable sample carries a fresh timestamp and no value. Retry is a simulation capability with correlated request, acknowledgement, and disposition. Duplicate IDs replay the latest disposition, and reset fails pending requests.

Snapshots advertise the optional oxygen capability. An uninstalled probe produces no sample or history, while an installed sensor fault produces an unavailable sample. Readiness separates met, unmet and not measured. The shared fan has one actuator identity. Its state carries the active control reasons and associated readings and thresholds where applicable. Each command event retains its own request reasons, timestamp and confirmation outcome. Schedule-driven requests have no sensor reading.

## Phase 7 presentation contract

Live Process consumes the selected device's repository snapshot through the existing controller. Stage details match reports to the stage's batch ID. Recent events retain their reported IDs, timestamps, and batch association. Buffer and dosing progress use a reported weight and target. Other stages currently use reported categorical states.

The current contract lacks press cycle counts, camera confidence and imagery, and independent requested and confirmed positions for the transfer gate, sawdust mixer, and screw feeder. Camera evidence needs a capture timestamp, batch association, confidence, and an optional image reference. Press evidence needs completed and target cycle counts. Transfer gate and sawdust feeder evidence need independent request and confirmation states, source timestamps, and an explicit availability indicator. These are protocol gaps for documented equipment. Oxygen installation is an optional device capability, and an installed sensor may separately report an unavailable reading. The snapshot distinguishes an omitted conveyor direction from a reported stopped conveyor. A hardware adapter still needs a stable sensor ID mapping, batch associations for actuator evidence where applicable, and a policy for telemetry freshness and readiness evidence. The Arduino remains authoritative for safety interlocks and physical confirmations.

## Pending wire decisions

Confirm schema versioning, IDs and clock synchronization, transport and authentication, sampling cadence, freshness limits, event ordering and deduplication, command payloads and acknowledgement semantics, retries, permissions, and connection recovery. Domain types are frontend contracts and do not define an Arduino, ESP32 or Firebase wire format.
