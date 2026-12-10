# Data protocol

## Application contracts

MachineRepository is device-scoped and exposes live machine snapshots and alerts, batch records and events, and sensor history by stable sensor ID and a half-open time range. The snapshot contains source, timestamp, subsystems, current batches, latest samples and actuator states. Use source timestamps for freshness and a configurable freshness policy. Send timestamps as UTC when the wire format is defined.

Preserve IDs across telemetry and history. Identify sensor kind, unit and quality separately. Distinct temperature probes have distinct IDs. An unavailable reading has no numeric value. Actuator requests and confirmations have independent timestamps. Automatic action events carry the trigger, actuator evidence, start and end. Discharge events carry final measured weight when available. Stable reason and alert codes allow localization.

Command results correlate by command ID and distinguish requested, acknowledged, executed, rejected, failed and timed out. Acknowledgement records receipt. Execution requires authoritative evidence. Hardware rejects unsafe requests locally. No transport or cloud implementation is included in this foundation.

## Pending wire decisions

Confirm schema versioning, IDs and clock synchronization, transport and authentication, sampling cadence, freshness limits, event ordering and deduplication, command payloads and acknowledgement semantics, retries, permissions, and connection recovery. Domain types are frontend contracts and do not define an Arduino, ESP32 or Firebase wire format.
