# EcoCompost project specification

## Confirmed scope

EcoCompost is a mobile frontend for a smart aerobic composter. The complete experience includes splash, onboarding, simulated sign-in and registration, pairing and Wi-Fi setup, My Devices, Home, digital twin, live process and stage details, reactor charts, automatic action explanations, readiness and output, device control, notifications, batch history, production and environmental analytics, maintenance and calibration, profile and settings.

The seven machine stages and concurrency requirements are detailed in HARDWARE_ARCHITECTURE.md and STATE_MACHINE.md. Frontend development uses simulation because hardware is unavailable. All operational screens will use a shared authoritative snapshot. English and Arabic are required. Production connectivity is a future phase.

The confirmed reactor uses two temperature probes, moisture and NH₃ sensors, and underside load cells. The mixer, heating pads, water sprayer, and shared ventilation fan are the four confirmed reactor actuators. Oxygen is an optional device capability, disabled for the default prototype.

## Provisional simulation behavior

Phase 2 uses one simulated second per step, an 800 g buffer capacity, a 600 g preparation target, 200 g feed portions, two full stable-weight steps, a 20% sawdust ratio and a 36-step reactor cycle by default. These are configurable demonstration values. Reactor readings are deterministic fixtures, and laboratory verification is represented by explicit scenario evidence.

The simulator uses provisional 10-step mixing and 12-step ventilation intervals with 3-step run windows, 2-step minimum confirmed ON and OFF durations, and an exponential sensor filter with coefficient 0.5. Control thresholds, hysteresis, and separate discharge criteria are configurable in `SimulationParameters`. Optional oxygen can be required by an explicit discharge policy. Its readiness status stays unmeasured when absent.

## Phase 5 Home monitoring

Home presents the selected device, source and freshness, parallel batch ownership, organic collection progress, reactor conditions, concurrent operations, and automatic control outcomes from the same device snapshot as Process and Reactor. Readiness verification is separate from organic collection progress. Phase 5 adds the simulator's effective organic preparation target to its snapshot without changing transition rules or checkpoint format.

## Phase 6 Digital Twin

The Digital Twin depicts the documented material path and hardware inventory as an interactive 2D illustration. Component details use the same snapshot as Home, and the visualization follows confirmed actions and reported material evidence without issuing commands.

## Unresolved

Confirm calibration, setpoints, dosing rules, buffer capacity, maturity criteria, telemetry and command protocol, and mechanical timing with the hardware team. Analytics methods and conversion factors need independent definitions before displaying impact figures.

## Phase 4 demo experience

The frontend restores an expiring demo session and the onboarding and language preferences at startup. Authentication and device provisioning are local mock flows. Each mock account has its own device list. Operational dashboard state is keyed by account and device and restored from bounded, versioned local checkpoints.

The demo persists profiles, salted password verifiers, expiring session metadata, preferences, device ownership, and bounded history locally. Plaintext passwords are never persisted. Wi-Fi passwords are used only for the simulated connection attempt. No requests reach a camera, network, email service, Arduino, ESP32, or Firebase.

Firebase Authentication can implement `AuthRepository`. An authenticated backend must enforce ownership for telemetry, provisioning, and commands. Production pairing requires secure proof of control of the physical device, replay protection, and backend authorization. An ESP32 adapter can implement `ProvisioningService` once its transport, credential handling, and confirmation protocol are defined.

## Phase 12 · Final frontend scope

EcoCompost is a lightweight hardware monitoring and control frontend. Home keeps device/telemetry status, concurrent batches, the machine overview and important warnings. Process keeps concise stage status and reported progress. Reactor keeps compact readings, one selectable trend, confirmed actuator status and unresolved maturity criteria. History keeps batch weights, duration, outcome, trend and important milestones/faults. Detailed samples, readiness and technical events remain in the device/account archive; they are not rendered as routine logs. Existing analytics calculations and missing-evidence exclusions remain unchanged. No networking, firmware, cloud service or backend is added.
