# EcoCompost contributor instructions

Read PROJECT_SPEC.md, HARDWARE_ARCHITECTURE.md, STATE_MACHINE.md, DATA_PROTOCOL.md, UI_UX_DESIGN.md, and DEVELOPMENT_PLAN.md before changing their respective areas.

- Work in the approved phase and preserve behavior outside its scope.
- Keep Flutter widgets out of the domain. Put simulation rules in data adapters and render authoritative snapshots in the UI.
- Use deterministic simulation scenarios and stable batch IDs. Mark simulated, unavailable, commanded, and confirmed data explicitly.
- Treat engineering limits and safety behavior as provisional until confirmed. Arduino owns physical commands and interlocks.
- Keep English and Arabic strings and RTL layouts in scope for UI changes.
- Run dependency resolution, formatting, analysis, tests, and the web build. Report failures without suppressing diagnostics.

## Mandatory Git workflow

1. Work only on the user-approved feature branch.
2. Never modify `main` or `develop` directly.
3. Never switch branches without explicit user approval.
4. Never commit, push, merge, rebase, reset, or force-push without explicit user approval.
5. Preserve existing user changes.
6. Do not delete unrelated files or functionality.
7. Run relevant tests after implementation.
8. Summarize modified files and include Git diff statistics.
9. Report all errors, failed tests, and unresolved assumptions.
10. Stop after each approved development phase and wait for review.
