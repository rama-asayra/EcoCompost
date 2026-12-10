# Development plan

## Phase 1 · Architecture foundation

Preserve the prototype and five tabs, isolate app shell and demo lifecycle, define typed models and repository contracts, repair analyzer/test dependencies, verify the app shell and domain behavior, and run the Flutter checks. Review the foundation before expanding scope.

## Phase 2 · Deterministic simulation

1. Define the scenario clock, state transitions, shared-resource coordinator and event recording.
2. Implement intake through transfer, with stable batch IDs and two batches active concurrently.
3. Add reactor samples, actuator actions and confirmations, readiness and gated output. Review parameters with the hardware team.
4. Implement the simulation repository and migrate all existing tabs to its snapshots and events. Demonstrate nominal, blocked and fault scenarios.
5. Apply the confirmed reactor hardware correction in Phase 2. Keep optional O₂ capability, shared fan coordination, and provisional control and readiness tuning in the simulator.

## Subsequent phases

Phase 2 provides the independent subsystem simulation, repository integration across the existing five tabs, and deterministic fixtures for faults, telemetry and readiness. Follow the Chrome walkthrough in README.md to review the simulation before progressing.

Build the state-driven digital twin and complete process and reactor views. Add simulated onboarding, device operations, alerts, history, analytics and maintenance with English and Arabic coverage. Schedule real hardware and Firebase integration after protocol and interlock review.
