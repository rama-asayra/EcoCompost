# Development plan

## Phase 1 · Architecture foundation

Preserve the prototype and five tabs, isolate app shell and demo lifecycle, define typed models and repository contracts, repair analyzer/test dependencies, verify the app shell and domain behavior, and run the Flutter checks. Review the foundation before expanding scope.

## Phase 2 · Deterministic simulation

1. Define the scenario clock, state transitions, shared-resource coordinator and event recording.
2. Implement intake through transfer, with stable batch IDs and two batches active concurrently.
3. Add reactor samples, actuator actions and confirmations, readiness and gated output. Review parameters with the hardware team.
4. Implement the simulation repository and migrate all existing tabs to its snapshots and events. Demonstrate nominal, blocked and fault scenarios.
5. Apply the confirmed reactor hardware correction in Phase 2. Keep optional O₂ capability, shared fan coordination, and provisional control and readiness tuning in the simulator.

Phase 2 provides the independent subsystem simulation, repository integration across the existing five tabs, and deterministic fixtures for faults, telemetry and readiness. Follow the Chrome walkthrough in README.md to review the simulation before progressing.

## Phase 3 · Design system and visual identity

Introduce the EcoCompost brand, shared tokens and Flutter components, bundled English and Arabic fonts, and generated ARB localizations. Apply them to the existing app shell and representative cards. Review the debug showcase and keep the Phase 2 scenarios and tests in the regression suite.

## Phase 4 · Authentication, onboarding, and devices

Implement startup routing, bilingual onboarding, mock authentication, account-scoped devices, simulated pairing and Wi-Fi, and independent device dashboards. The Phase 4 refinement adds versioned local profiles, owned devices, and bounded simulator checkpoints. The 45 pre-refinement tests remain in the suite, with new restart, isolation, warning, and accessibility coverage. Review the Chrome path in README.md before starting the next phase.

## Phase 5 · Home dashboard

Extract a read-only Home projection and dedicated widgets for device telemetry, machine summary, concurrent batches, reactor conditions, activity, and warnings. Preserve dashboard navigation, the existing schematic, device isolation, and simulation safety rules. Review the Chrome walkthrough on port 8081 before starting Phase 6.

## Phase 6 · Interactive Digital Twin

Replace the Home schematic with a responsive, selectable renderer and expanded view. Map motion to snapshot evidence and preserve the existing simulation, device isolation, and checkpoint format. Review the Phase 6 Chrome walkthrough before proceeding.

## Phase 7 · Live Process Tracking

Render the seven stages and separate buffer and reactor batch ownership from the selected device snapshot. Keep live detail sheets, actionable interlock context, timestamped sensor and actuator evidence, and operational events available through the Process tab and existing shortcuts.

## Subsequent phases

Complete reactor views. Expand alerts, history, analytics and maintenance with English and Arabic coverage. Schedule real hardware and Firebase integration after protocol and interlock review.

## Phase 10 · Notifications

Provide a compact bilingual local inbox with severity and lifecycle filters, unread counts, persistent read/acknowledgement states, recorded evidence and identity-preserving batch/stage navigation. Reuse recorded simulation and archived evidence only. Validate generation, replay/reset/restart identity, storage and device isolation, read states, navigation and Arabic RTL with focused tests and the full Flutter checks. Stop for review before Phase 11. Real push delivery remains outside this simulation phase.

## Phase 11 · Control & Maintenance

Add simulation-only automatic/manual control through the existing device-scoped command repository. The compact view opens from Reactor or Profile, confirms user intent before submission, and renders reported mode, requested positions and independent confirmations. Manual control is limited to the mixer, shared fan, sprayer and heating pads. Maintenance shows active faults and reported actuator/sensor availability. History and the local inbox retain command outcomes. Preserve English/Arabic RTL and narrow layouts. Stop for review before Phase 12.

## Phase 12 · Final frontend review and simplification

Simplify Home, Process, Reactor, History, notifications, Control/Maintenance and Profile while preserving simulation, archive/checkpoints, device isolation and safety guards. Enlarge the expanded twin with narrow-screen exploration. Keep English/Arabic and large-text layouts in scope. Validate dependency resolution, generated localizations, formatting, analysis, all tests, responsive widget review, web release build and git diff --check. Stop for review after Phase 12; do not begin hardware integration. Hardware prerequisites are documented in HARDWARE_ARCHITECTURE.md.
