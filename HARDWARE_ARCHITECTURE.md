# Hardware architecture

## Confirmed machine responsibilities

| Stage | Signals, states and outcomes to represent |
| --- | --- |
| AI classification and conveyor | Detect material and capture a classification image. Show organic acceptance or non-organic rejection, confidence and image when available, conveyor direction, operating state and faults. |
| Cutting and pressing | Detect received material, allow settling, count current and total cycles, track mechanism state, timeout and completion, then deliver processed material to the buffer. |
| Organic waste buffer | Use load cells for stable organic weight. Track batch ID, capacity, collection and transfer availability while another batch occupies the reactor. Prevent overflow. |
| Sawdust dosing | Freeze stable organic weight, calculate a configurable dose, run the screw and track target, actual, remaining and completion. |
| Batch transfer | Require reactor availability and completed preparation. Block conflicting intake and dosing, track gate and progress and confirm transfer before reassigning the batch. |
| Reactor | Monitor exactly two temperature probes, one moisture sensor, one NH₃ sensor, and load cells underneath the reactor. Track the mixer motor, heating pads, water spraying system, and one shared ventilation fan for aeration and gas ventilation. Explain automatic commands and confirmations. |
| Readiness and output | Evaluate individual criteria, maintain distinct process-completion and maturity states, gate discharge on readiness and interlocks, and record discharge and measured final weight. |

Arduino owns physical control and local safety. ESP32 will carry communication over Wi-Fi. Firebase will eventually support identity, ownership, telemetry, commands, historical records and notifications.

Oxygen sensing is optional. The owner has confirmed that the sensor has yet to be purchased. The current prototype capability defaults to oxygen uninstalled. Periodic mixing and fan operation work with the confirmed hardware.

## Provisional and unresolved details

Sensor ranges and calibration, load-cell stability, conveyor reject mechanics, actuator confirmation signals, fan and spray duty limits, fault and timeout mapping, dosing tolerance, capacities and readiness thresholds require confirmation. The simulator uses provisional scenario parameters.

## Phase 12 · Integration readiness and component testing

Empty-reactor component testing is intentionally unavailable: current manual ON guards require an owned, actively processing reactor batch. A safe service/test mode requires hardware-team approval before implementation. Define permitted components, an explicit service-mode signal, local operator authorization, door/guard and emergency-stop evidence, current sensor requirements, maximum run times/duty limits, mutually exclusive actions, authoritative position/contactor feedback, timeout and abort behavior, and recovery after telemetry loss. Do not assume those signals or capabilities exist. Arduino must enforce every physical interlock independently of the frontend.

Before an ESP32 adapter can replace simulation, agree stable device/sensor/actuator and batch IDs, schema/version and units, calibrated quality and absent-sensor reporting, observation clocks/cadence/freshness, command correlation and rejection codes, acknowledgement versus physical confirmation, fault/resolution lifecycle, authenticated device ownership and reconnect/replay behavior. Confirm thresholds, readiness verification and safety limits. The repository boundary is ready for an adapter; the wire protocol and hardware safety design remain unresolved. No integration is implemented in Phase 12.
