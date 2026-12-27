# UI and UX design

Use deep forest green, sage, warm cream, white and earthy accents with consistent type, spacing, rounded surfaces and status cues that work independently of color. Design for narrow screens, larger text, readable charts, and Arabic RTL navigation. Localize statuses, timestamps, measurement formatting and chart labels.

Home centers the digital twin on the physical machine. Component interactions lead to stage details and indicate material movement and batch identity. Animation follows authoritative component state. Live process highlights simultaneous work. Reactor screens show timestamped sensor history, readings that triggered actions, actuator requests and confirmations, and freshness. Readiness lists each condition separately.

Clearly identify simulated authentication, connectivity, pairing, commands and values. Present unavailable data explicitly. Device, notification, batch history, analytics and maintenance screens should use the same device and batch identity.

Reactor views show optional oxygen as uninstalled in the default prototype and omit it from chart selection. An installed fault is shown as unavailable. Present the shared fan once with its active requests, and list final readiness criteria separately from composting controls.

## Phase 3 design system

EcoCompost uses the tagline “Turn waste into growth.” The brand mark combines a leaf with circular arrows. Shared tokens define forest `#174533`, leaf `#43875B`, sage `#B8D5A7`, cream `#F5F5EF`, earth `#A48359`, white `#FFFFFF`, primary text `#18372B`, and secondary text `#617665`. Statuses combine a distinct icon, localized text, and semantic foreground and surface colors. Layout uses the 4, 8, 12, 16, 20, 24 and 32 spacing scale, 18-pixel card corners, and a content-width limit on large displays. Grids reduce their column count for narrow screens or larger text.

Inter and Cairo are bundled with their SIL Open Font Licenses in `assets/fonts`. English uses Inter and Arabic uses Cairo. Flutter generates the localization classes from `lib/l10n/app_*.arb`. Run `flutter gen-l10n` after changing the catalogs. Use `intl` for displayed measurements and timestamps. Convert UTC timestamps to local device time only when formatting them for display. Supply localized labels to widgets and painters, and keep machine identifiers and values in the shared simulation snapshot.

`lib/core/design_system` contains the tokens, navigation and responsive shell, cards, feedback states, and modal components. The theme applies to the existing shell and representative cards in Home, Process and Reactor. The shared design system also hosts the interactive machine overview.

In a debug build, open **Profile → Design System Showcase** under the simulation settings. Use **العربية** or **English** in the showcase app bar to change its preview language independently. The showcase includes the palette, typography, component states, and interactive detail and confirmation previews.

## Phase 4 entry and device flows

Use the forest-green splash during initialization, then route through the three onboarding steps or restore the appropriate destination. Onboarding, authentication, and device screens use adaptive scrollable layouts, original vector artwork, rounded outlined fields, and the existing EcoCompost palette and Arabic RTL. Onboarding actions sit near the bottom when space permits. Each flow identifies its demo context. The QR preview fills a sample code without opening a camera.

My Devices shows an empty state for new accounts, device-scoped connection and telemetry details, and a clearly labeled demo composter. Pairing confirms the device and its display name before Wi-Fi setup. Retry and cancel remain available for simulated failures. The dashboard keeps its five destinations, shows the device name and ID, and provides a header device switcher and Profile logout. Device cards label simulation and held snapshots explicitly. Sensor warnings follow active controller demands and their reported thresholds.

## Phase 5 Home dashboard

Home prioritizes the selected device, telemetry provenance and freshness, a snapshot-derived machine summary, and separate buffer and reactor batch cards. Collection progress uses the configured organic preparation target. Reactor maturity is a separate verification status. Device shortcuts open the existing tabs and notification preview. Home hosts the compact machine overview.

The reactor grid shows two temperature probes, moisture, NH₃, and reactor load cells. Optional oxygen is listed beneath the grid when uninstalled and shown as a sensor card when fitted. Concurrent activity combines subsystem states with actuator requests and confirmations. Warnings and recent automatic actions use recorded alerts, control demands, and command outcomes. The shared fan appears once in the active actuator list.

## Phase 6 interactive Digital Twin

Home embeds a compact technical view. An expanded route pairs the same renderer with a keyboard-accessible component list. Numbered points and component hit regions use fixed physical coordinates in both locales. Localized labels and detail sheets follow text direction and text scaling. The selection outline identifies the inspected component.

Twin state comes from the selected controller snapshot. Motion follows reported conveyor direction, cutting and pressing phases, dosing state, and confirmed reactor actuator positions. Buffer fill uses the reported load-cell weight and capacity. Transfer and output pulses require new matching confirmation evidence. The twin freezes for held, stale, disconnected, or unavailable telemetry and respects reduced motion. Visual interpolation is illustrative and never advances machine state.

## Phase 7 live process tracking

Process shows separate buffer and reactor summaries above seven stage cards. Tap a card to expand its live detail sheet. Status labels distinguish active, waiting, blocked, faulted, completed, idle, and unavailable stages. Stage details show update and telemetry timestamps, reading quality, and separate actuator requests and confirmations. A recent event list retains the original batch identities.

## Phase 9 history details

History has one heading, search field, status filter, and aggregate analytics section. Each record expands directly into batch metadata, available readiness criteria, sensor trends and timestamped readings, complete stored event evidence, and alerts including resolution times. Unrecorded evidence stays unavailable. A batch detail must not embed another History screen.

Record widgets keep the same device/run/batch identity when a live fallback is archived, when another batch completes, and when records move or are filtered. Expansion and readings panels use distinct PageStorage keys scoped to that identity, separate from dashboard scroll offsets. This prevents boolean expansion state from colliding with numeric scroll state. English and Arabic details follow the same evidence and lifecycle behavior.

## Phase 11 · Control & Maintenance

Reactor and Profile open one compact, device-scoped simulation control view. Short mode choices and ON/OFF buttons require a confirmation dialog. Pending, rejected, failed and confirmed outcomes use localized text; requested positions never replace confirmed evidence. Held or unavailable telemetry disables submission. Maintenance lists essential active faults, actuator confirmation and installed sensor availability. Optional absent hardware, setpoints, calibration writes and unsupported mechanical controls are not added. Layouts wrap for large text and Arabic RTL.


The manual mode indicator reports the adapter mode, not reactor availability. When its batch finishes processing, show that reason, disable manual actuator buttons, and retain the return to Automatic action. Each outcome names its command and localized blocking condition. Opening a new confirmation dismisses previous feedback so a prior rejection cannot appear to describe the new command.
