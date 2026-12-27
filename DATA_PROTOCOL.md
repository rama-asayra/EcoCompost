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

## Phase 8 · Reactor monitoring

Publish one immutable snapshot per device. Scope current readings, recent history, processing transitions, actions, alerts and readiness to the reactor batch. Clear current readings and readiness on reassignment. Device IDs must partition storage even when batch IDs repeat. Report the original observation time and transport status during outages. A paused simulator holds the last report. Never append repeated samples during a hold. The simulator retains at most 630 samples across channels per engine.

| Sensor ID | Calibrated unit |
| --- | --- |
| temperature-1 and temperature-2 | °C |
| moisture | % |
| ammonia | ppm |
| reactor-weight | g |
| oxygen | % only when the capability is enabled |

Use measured quality for hardware. Send uncalibrated counts as raw and failed observations as unavailable with a null value. Omit absent oxygen. Include a timestamped unavailable observation for each missed channel at an expected sampling time. Charts use engineering values only, break at unavailable points or gaps longer than the supplied sample interval, and never backfill the current reading. The absolute probe difference requires matching timestamps. The adapter owns calibration, clock normalization, sample expiry and device identity checks.

ReactorReferences supplies optional operating bounds in calibrated units, a separate absolute difference limit in °C, oxygen policy, expected sample interval, stability window and maximum permitted spread by sensor kind. Missing bounds are unknown. SimulationParameters uses the existing control thresholds plus configurable display assumptions of 65% upper moisture and 5 °C maximum probe difference. For demonstration, both probes individually, weight and ammonia use peak-to-peak limits of 2 °C, 5 g and 1 ppm over 10 simulated seconds at one-second intervals. A gap, short history or missing current endpoint leaves stability unknown. These checks are informational and do not change control, discharge or emergency limits.

Report one ventilation fan with all demands, separate command and confirmation timestamps and explicit command outcomes. Missing confirmation does not mean off. Arduino owns physical interlocks. Hardware still needs approved ranges, emergency and actuator fault codes, per-actuator interlock and batch metadata, named composting phases, ambient temperature evidence and a validated stability policy. The simulation uses scenario evidence and its existing discharge checks. Real verification requires authoritative batch readiness and traceable manual or laboratory evidence with method, result and time. The present contract only carries a combined verification criterion. No individual laboratory result can be inferred.

## Local simulation archive

The archive is stored separately from simulation checkpoints, partitioned by account and device. Each run has an identifier preserved in its checkpoint and regenerated on reset. Batch identity in the archive combines that run identifier with the reported batch ID. Samples are deduplicated by sensor ID and observation time, and events and alerts by their reported IDs within that batch. The archive retains recorded readiness states when the batch occupies the reactor. It does not infer missing evidence.

There is no automatic age or count based deletion. A user can explicitly delete an archived batch, including its readings and events. The local preferences store has finite platform capacity, and write or read failures are shown as storage failures. Removing a device currently removes its simulation checkpoint but retains the separate archive.

Archive writes are serialized. Failed recording writes retain in-memory evidence for retry; pending startup observations are replayed in order after a successful load. Corrupt or mismatched archives are rejected without overwriting stored data. Deletion becomes visible only after storage confirms the write, and persisted deletion markers prevent retained checkpoint batches from recreating deleted entries. Unsaved evidence cannot survive application termination during a storage outage.

History uses the archive for the current run as well as previous runs, with live snapshot fallback only for batches not yet archived. Completed-batch totals and averages use recorded processing start/completion transitions and initial reactor-weight observations paired with final output weight. Missing evidence is excluded, with separate evidence counts; no environmental conversion factors or maturity evidence are inferred.

## Phase 10 · Local notifications

The notification center consumes recorded simulation events and alerts, including sensor-driven automatic action evidence. Account/device storage is independent of checkpoints and the batch archive. Identity combines the checkpoint-preserved run ID, evidence type and reported ID; new simulation runs retain separate evidence even when their batch/event IDs repeat. Replays preserve read and acknowledgement states. Acknowledgement records user attention and never resolves a machine alert. Resolution requires a recorded resolution timestamp; a reset does not invent one.

Archive evidence is imported on startup for historical batch notifications. Batch history can open a run/batch-filtered inbox. Notification links preserve that identity, and unavailable or explicitly deleted batch evidence is not replaced with a later run's batch. There is no automatic history eviction. Storage failures are visible and retryable; unsaved local changes cannot survive termination during a storage outage. No push service or external delivery is included.

## Phase 11 · Simulated commands

`ControlCommand` expresses a mode or one supported reactor actuator position. Correlation IDs replay the latest result within the repository; requests are serialized per device. Requested and acknowledged results remain pending. Execution requires the simulator's reported mode and settled actuator evidence. Commands are bound to the original reactor batch, except a return to automatic operation. Reset fails pending commands; telemetry loss times out without inventing confirmation. Missing actuator confirmation fails after eight simulation steps. A deterministic adapter fixture (`failManualConfirmation`) withholds manual ON confirmation for tests.

Command events retain correlation ID, requested mode or actuator intent, independent confirmed state, lifecycle outcome and batch identity. The existing archive and local inbox consume these events. Checkpoints retain reported mode and manual intent; older checkpoints default to automatic. A restart fails checkpointed in-flight control requests and clears their applied manual intents without inventing actuator confirmation. Command-result subscriptions remain session-local; archived evidence remains available across restarts. These are simulation contracts, not an ESP32 wire protocol.


Control rejection codes identify the actual blocking condition: reactor ownership/processing, transfer/output, faulted subsystem, the missing sensor channel, a temperature/moisture bound, a competing heater/sprayer action, required fan demand, or batch reassignment. Older generic codes remain readable for archived evidence. Control feedback is correlated to the selected command ID and includes its mode or actuator/position; dismissing feedback never deletes the recorded evidence.

## Phase 12 · User-facing evidence selection

Routine subsystem transitions remain in snapshots and archived event history, but do not generate new inbox entries. Transition notifications are limited to processing completion and readiness verification. Faults, discharge, terminal manual-command outcomes and confirmed sensor-triggered ON actions remain eligible; periodic actions, sensor-triggered stops and intermediate command acknowledgements remain internal evidence. Existing notification persistence, identity, read/acknowledgement state and resolution semantics are unchanged; previously saved notices are retained. Presentation removes raw technical identifiers and evidence panels without deleting source evidence.

Phase 12 review: History chart projections filter both recent and current samples by the record’s batch ID. The archive remains partitioned by account/device/run/batch; processing-start, completion and discharge events retain their original association and times. Post-completion readings remain part of the same reactor occupancy until discharge, rather than being relabeled as another batch. No sample or event is deleted from storage.
