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

Use a controllable clock and deterministic inputs. Cover parallel batches, rejection, stalled press, buffer capacity, dosing error, transfer blocked or unconfirmed, stale telemetry, automatic actions, and completed processing with unavailable discharge. Timing, retries, fault recovery and readiness checks require parameter and hardware confirmation.
