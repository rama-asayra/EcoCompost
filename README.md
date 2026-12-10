# EcoCompost — Flutter frontend prototype

With Flutter installed, run the prototype from this directory:

```
flutter pub get
flutter run -d chrome
```

The Android and iOS projects already exist. Android runs require the Android SDK and an emulator or connected phone. iOS builds require macOS and Xcode.

## Try the simulation in Chrome

1. On Home, confirm reactor batch `001` and buffer batch `002`. Open Process or tap a machine component to inspect live subsystem status.
2. In Profile, choose a scenario. Use the run switch to pause or resume, select 1×, 2× or 4× speed, or reset the selected scenario.
3. For **Unconfirmed transfer and retry** or **Dosing timeout**, let the fault appear in Process. In Profile, select **Retry preparation** while running. Watch the command progress and check batch ownership in Home or History.
4. In Reactor, verify that O₂ is marked **Not installed** and is absent from chart selection. Compare **Low oxygen (optional sensor fitted)** with **Oxygen sensor fault (optional sensor fitted)**. In **High ammonia**, watch the shared ventilation fan list both the ammonia request and periodic aeration at startup. Compare **Stale telemetry** and **Device disconnected** while watching the last reading time.
5. Compare **Completion without verified maturity** with **Verified readiness and discharge**. Check the readiness criteria, then expand batch `001` in History for its output weight and events.

The simulation starts from a fixed UTC clock. At 1× it advances one simulated second per wall-clock second. Durations, capacities, dose ratios, temperature patterns and setpoints are accelerated fixtures. See [the project specification](PROJECT_SPEC.md) and [state-machine requirements](STATE_MACHINE.md).
