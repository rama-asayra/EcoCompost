# State-machine requirements

## Confirmed behavior

Run independent subsystem machines against one coordinator. Each transition emits an authoritative snapshot and relevant events. Stable batch IDs survive collection, preparation, transfer, processing, readiness evaluation and discharge. Processing completion and verified biological maturity are separate.

| Subsystem | Conceptual flow |
| --- | --- |
| Intake | Detect → capture → classify → accept or reject → clear. Track conveyor movement and faults. |
| Cutting and press | Receive → settle when required → execute cycles → confirm delivery. Handle timeout as a fault. |
| Buffer | Collect → reach a stable weight → reserve batch for preparation. Stop intake when capacity or a reservation prevents it. |
| Dosing | Freeze organic weight → calculate configured target → dispense → verify added weight. |
| Transfer | Reserve reactor and prepared batch → interlock intake/dosing → open gate and transfer → confirm receipt → assign reactor batch and open a fresh buffer batch. |
| Reactor | Load → process → record processing completion. Schedule actuator actions and retain triggers and confirmations. |
| Output | Evaluate criteria and interlocks → authorize → discharge → confirm final weight and record event. |

A reactor batch and a buffer batch can coexist while new material is inspected or cut. Reservations guard shared resources and prevent double assignment. On incomplete transfer, retain ownership and require a defined recovery before another transfer. Elapsed time alone cannot verify maturity.

## Phase 2 scenario design

Each engine step advances reactor processing, evaluates output, coordinates transfer and buffer preparation, then advances dosing, pressing and intake. Transition timing depends on each subsystem's own state and counters. A portion can enter only when it fits the buffer. Dosing reserves a stable weight and freezes intake. A transfer fault leaves the batch reserved in the buffer with the reactor unassigned. Retry preserves the measured partial dose or restarts simulated transfer confirmation, as applicable.

| Area | Selectable scenarios |
| --- | --- |
| Intake and buffer | Normal concurrent operation, non-organic rejection, collection with reactor occupied, buffer capacity reached |
| Preparation and transfer | Sawdust dosing, dosing timeout, successful transfer, occupied reactor, unconfirmed transfer with retry |
| Reactor and controls | Periodic mixing and ventilation without O₂, high temperature, low moisture, low oxygen with the optional sensor fitted, high ammonia |
| Sensor and transport | Missing moisture reading, faulted optional oxygen, stale telemetry, disconnected device |
| Readiness | Processing complete without verified maturity, explicit verification evidence with safe discharge |

The shared fan receives the union of periodic aeration, elevated ammonia, high temperature and optional low oxygen requests. Each sensor rule releases at its own hysteresis threshold. The fan stays requested while any demand remains active. If demand returns before a simulated stop confirms, the stop is superseded. Minimum dwell times start at confirmation. Missing input for the heating pads or sprayer can cancel operation without waiting for the minimum ON time. Reactor environmental readings use exponential filtering. Load-cell samples used for mass accounting remain unchanged by that filter.

Final readiness uses its own temperature, moisture, ammonia and configured oxygen criteria. Unmeasured oxygen remains explicit. The simulated discharge policy can omit an uninstalled optional probe or require oxygen evidence. An installed sensor fault prevents discharge. Processing, valid sensor conditions, stopped actuators, report availability and explicit external verification evidence still gate simulated discharge. Timing, press fault behavior, recovery and engineering readiness checks require hardware confirmation.

## Phase 11 · Provisional manual control

The simulation adapter owns mode changes and manual intents. Entering manual mode clears manual intents, suspends periodic/automatic reactor schedules, and waits for prior actions to settle; sensor-driven shared-fan demands remain active. Heater and sprayer ON requests require available, current reactor sensor evidence, an actively processing reactor, no machine faults and no conflicting confirmed or pending heater/sprayer action. Heating is blocked by cooling/gas/oxygen ventilation demands or the configured upper temperature; spraying is blocked at the configured upper moisture reference. Missing references use a conservative demonstration fallback. Other manual ON requests also require current installed sensor evidence. Transfer, output and missing reactor ownership prevent manual operation. Fan OFF cannot override sensor-driven safety demands.

Guards are checked again before application and during each engine step. Invalid manual intents clear; sensor-loss stops bypass minimum ON dwell. Returning to automatic clears manual intents and evaluates the existing automatic rules, with pending positions independently settled before mode completion is reported. Processing completion clears active manual intents before a later batch may use the reactor. These provisional demo rules require hardware review: Arduino independently owns physical commands, safety and interlocks.

## Phase 12 · Presentation-only controls

Switches render independent confirmed actuator positions and submit existing manual intents only after confirmation. They do not infer physical state or bypass any Phase 11 guard. Empty-batch testing remains blocked; no service state or additional actuator capability is introduced. Routine transitions continue to be recorded even when omitted from the inbox and normal screen presentation.
