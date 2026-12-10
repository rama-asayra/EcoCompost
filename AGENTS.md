# EcoCompost contributor instructions

Read PROJECT_SPEC.md, HARDWARE_ARCHITECTURE.md, STATE_MACHINE.md, DATA_PROTOCOL.md, UI_UX_DESIGN.md, and DEVELOPMENT_PLAN.md before changing their respective areas.

- Work in the approved phase and preserve behavior outside its scope.
- Keep Flutter widgets out of the domain. Put simulation rules in data adapters and render authoritative snapshots in the UI.
- Use deterministic simulation scenarios and stable batch IDs. Mark simulated, unavailable, commanded, and confirmed data explicitly.
- Treat engineering limits and safety behavior as provisional until confirmed. Arduino owns physical commands and interlocks.
- Keep English and Arabic strings and RTL layouts in scope for UI changes.
- Run dependency resolution, formatting, analysis, tests, and the web build. Report failures without suppressing diagnostics.
