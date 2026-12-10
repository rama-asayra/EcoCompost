# EcoCompost project specification

## Confirmed scope

EcoCompost is a mobile frontend for a smart aerobic composter. The complete experience includes splash, onboarding, simulated sign-in and registration, pairing and Wi-Fi setup, My Devices, Home, digital twin, live process and stage details, reactor charts, automatic action explanations, readiness and output, device control, notifications, batch history, production and environmental analytics, maintenance and calibration, profile and settings.

The seven machine stages and concurrency requirements are detailed in HARDWARE_ARCHITECTURE.md and STATE_MACHINE.md. Frontend development uses simulation because hardware is unavailable. All operational screens will use a shared authoritative snapshot. English and Arabic are required. Production connectivity is a future phase.

## Provisional prototype behavior

The existing three-second tick and compressed cycle, 20% sawdust ratio, readings, chart points, and displayed setpoint ranges are illustrative demo fixtures. They carry no engineering or biological validity. Phase 1 preserves the prototype flow while creating implementation boundaries.

## Unresolved

Confirm calibration, setpoints, dosing rules, buffer capacity, maturity criteria, telemetry and command protocol, and mechanical timing with the hardware team. Analytics methods and conversion factors need independent definitions before displaying impact figures.
