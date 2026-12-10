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
