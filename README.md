# EcoCompost — Flutter frontend prototype

With Flutter installed, run the prototype from this directory:

```
flutter pub get
flutter run -d chrome --web-port 8081
```

The Android and iOS projects already exist. Android runs require the Android SDK and an emulator or connected phone. iOS builds require macOS and Xcode.

## Review Phase 7 Live Process Tracking in Chrome

1. Run `flutter run -d chrome --web-port 8081`, sign in, and select a demo composter. Open **Live process** from Home and check all seven stages, including the independent buffer and reactor batches.
2. Tap a stage to open its details. Compare **Blocked transfer** and **Dosing timeout**. Check the reported intake interlock, its related stages, and the retained buffer batch. Run **Verified readiness and discharge** and find the output weight and discharge event.
3. In **High ammonia**, check the single shared fan, its requests and confirmations, and the actuator timestamps. Compare **Sensor unavailable**, **Stale telemetry**, and **Device disconnected**. Pause and resume to check the held snapshot.
4. From the Digital Twin, open the intake or transfer details and choose **Open Process**. Switch to Arabic in Profile and repeat at a narrow width with enlarged text.

## Review the Phase 6 Digital Twin in Chrome

1. Run `flutter pub get` and `flutter run -d chrome --web-port 8081`. Sign in, select a demo composter, and open **Machine overview** on Home. Tap the numbered points or the illustrated components. Open **Expand digital twin** for the full component list and verify the **Open Process** and **Open Reactor** links.
2. In **Normal concurrent operation**, compare the buffer and reactor batch IDs. Watch the conveyor direction, cutting and pressing phases, and the buffer level as its load-cell sample changes. Inspect the reactor to confirm two temperature probes and oxygen marked **Not installed**.
3. Try **Sawdust dosing** and **Blocked transfer**. The screw animation ends on dose verification. An occupied reactor keeps the transfer path static. In **Successful transfer**, watch the short material pulse after confirmation and check that the batch IDs update.
4. Try **High temperature**, **High ammonia**, and **Low moisture**. Compare requested and confirmed states in the detail sheets. High ammonia can show two reasons on the same fan. Rotation, heating, and spraying follow reported confirmation.
5. Compare **Completion without verified maturity** with **Verified readiness and discharge**. The output stays locked in the unverified case. The verified scenario draws a short output pulse on confirmed discharge and shows the recorded output weight.
6. Pause the simulator, switch to **Stale telemetry** or **Device disconnected**, or reopen a stored paused device. Check that motion stops and the details identify the reported state. Switch devices and check independent batch IDs, states, and selection. Repeat in Arabic at a narrow width with enlarged text. The physical flow stays in the same orientation.

Mechanism motion is illustrative. The diagram has no actuator controls.

## Review the Phase 5 Home dashboard in Chrome

1. Run `flutter pub get` and `flutter run -d chrome --web-port 8081`. Use the same origin to retain demo state. A different port has separate storage.
2. Sign in with **Fill demo credentials**, add **Demo composter** if needed, and open its dashboard. Check device identity, the simulation badge, the empty buffer, and the occupied reactor. Let the simulation run and confirm that the two batches can coexist.
3. Use **Profile** to try **Sawdust dosing**, **Blocked transfer**, **High temperature**, **Low moisture**, **High ammonia**, and **Sensor unavailable**. Check the batch cards, Home activity and warnings, and recent actuator confirmations. The shared ventilation fan can list both ammonia ventilation and periodic aeration.
4. In the default scenario, Home shows oxygen as uninstalled under the sensor cards. Compare **Low oxygen (optional sensor fitted)** and **Oxygen sensor fault (optional sensor fitted)**. Compare **Stale telemetry** and **Device disconnected**. Pause a running simulation and compare its recorded timestamp and label before and after reloading the same tab and reopening the device.
5. Compare **Completion without verified maturity** with **Verified readiness and discharge**. Use **Batch history** to check the recorded outcome. The buffer progress bar compares organic weight with the configured preparation target.
6. Use the Home shortcuts to open Process, Reactor, History, and the existing notifications preview. Tap a component in Machine overview to open its details. Use the header switcher to compare two devices with different scenarios.
7. Switch to Arabic in **Profile**. In Chrome mobile mode, check English and Arabic at narrow and wide widths with enlarged text.

## Try the simulation in Chrome

Sign in and open a composter dashboard from My Devices before starting this walkthrough.

1. On Home, confirm reactor batch `001` and buffer batch `002`. Open Process or tap a machine component to inspect live subsystem status.
2. In Profile, choose a scenario. Use the run switch to pause or resume, select 1×, 2× or 4× speed, or reset the selected scenario.
3. For **Unconfirmed transfer and retry** or **Dosing timeout**, let the fault appear in Process. In Profile, select **Retry preparation** while running. Watch the command progress and check batch ownership in Home or History.
4. In Reactor, verify that O₂ is marked **Not installed** and is absent from chart selection. Compare **Low oxygen (optional sensor fitted)** with **Oxygen sensor fault (optional sensor fitted)**. In **High ammonia**, watch the shared ventilation fan list both the ammonia request and periodic aeration at startup. Compare **Stale telemetry** and **Device disconnected** while watching the last reading time.
5. Compare **Completion without verified maturity** with **Verified readiness and discharge**. Check the readiness criteria, then expand batch `001` in History for its output weight and events.

The simulation starts from a fixed UTC clock. At 1× it advances one simulated second per wall-clock second. Durations, capacities, dose ratios, temperature patterns and setpoints are accelerated fixtures. See [the project specification](PROJECT_SPEC.md) and [state-machine requirements](STATE_MACHINE.md).

## Try the Phase 4 journey in Chrome

1. Run `flutter pub get` and `flutter run -d chrome --web-port 8081`. On a fresh browser profile, review the three onboarding pages, use Back or Skip, and switch between English and Arabic using the language button.
2. Select **Fill demo credentials**, then **Sign in**, or create a demo account with a sample address and an eight-character password. To try the built-in account manually, use `demo@example.test` and `EcoDemo123`. Try an incorrect password or preview **Forgot password?**. The preview sends no email and changes no password.
3. **My Devices** starts empty. Select **Add demo composter**, open its details, and select **Open dashboard** to use the existing simulation walkthrough. In **Profile**, use **Switch device** to return to the device list.
4. Select **Add device**. Use **QR pairing preview → Use sample code**, or enter `ECO-001`, `ECO-002`, or `ECO-003`. Try an unfamiliar code for invalid input, a paired code for duplicate pairing, or `ECO-TIMEOUT` for a timeout.
5. Name the discovered device and confirm to open Wi-Fi setup. Select **Demo network** and enter `compost123`. Try another password, **Unavailable network example**, or **Timeout example** to see failures and retry. For manual entry, use `EcoCompost Demo`. On the success screen, choose **Open dashboard** or **Back to My Devices**.
6. Open device details to rename or remove a device. Open two dashboards and choose different scenarios in **Profile**. On **Farm Composter**, choose **High temperature**, check the warnings in Home and Reactor, set speed to 4×, and pause. Open another dashboard with a different scenario, then switch back. Confirm that the device name and ID stay visible when moving between tabs.
7. Reload the same Chrome tab and verify your profile, language, and both devices. Check that My Devices shows the last recorded batches and labels the snapshot as recorded. Open Farm Composter, confirm the scenario, speed, History, and paused timestamp, then resume. Log out and sign back into the same registered account. Remove one device and refresh again to confirm it stays removed.

### Local persistence

Storage is scoped to the browser origin or native app installation. For a stable Chrome origin across development runs, use `flutter run -d chrome --web-port 8081`. Separate browser profiles and ports have separate storage.

`DemoPreferences` abstracts the local key-value store. `DemoStore` encodes version-1 JSON envelopes for accounts, the active session, the device registry, and per-account/per-device checkpoints. Onboarding and language use simple preference keys. Invalid sessions, including earlier demo sessions without a stored profile, return to sign-in. Malformed or unsupported records are ignored. A failed device-registry write rolls the in-process mutation back.

Up to eight registered demo accounts and one built-in account are supported. Registered account verifiers use PBKDF2-HMAC-SHA-256 with 120,000 iterations and a unique random 16-byte salt. The built-in demo credentials are public. Local storage is user-controlled and the demo session and ownership checks provide no production security. Passwords and Wi-Fi credentials are never stored in plaintext.

Each device checkpoint preserves the simulated clock, scenario, run and speed preferences, control latches, pending automatic actions, and bounded history. Retention covers 40 batch records, 512 process events, 80 alerts, and 630 individual sensor samples per device. Active batches remain available. A suspended simulator does not catch up while closed. Restored values are labeled as last recorded until a new tick. Unfinished mock retry command submissions can be issued again after reload.

Storage holds the latest successfully written checkpoints in one browser profile. Clearing browser storage, private browsing, another origin, or storage quota limits can affect retention. Concurrent editing from multiple tabs is outside the demo scope.

### Integration boundaries

- `AuthRepository` abstracts login, registration, reset preview, restoration, and logout. `AuthenticationController` tracks session state and expiry. Firebase Authentication can replace the mock repository while the app keeps the same typed session states.
- `DeviceRepository` and `DeviceManagementController` scope device lookup and mutation to the demo account. Local device relationships and checkpoints are scoped by account and device. A production backend must authenticate the caller and authorize ownership independently of these frontend checks.
- `ProvisioningService` is the future ESP32 provisioning seam. The mock never accesses networks or persists or logs Wi-Fi passwords. Production pairing needs proof of device control and backend authorization before claiming ownership.
- Firebase, real email delivery, physical device discovery, and cloud batch storage are outside this phase.


## Review Phase 11 manual control feedback

The default demonstration reactor processes for 36 simulated seconds (9 wall-clock seconds at 4x). Manual mode remains selected after completion; this does not permit operating a completed batch. If controls report processing complete, return to Profile and reset the simulation to test with a fresh processing batch. The cycle is not paused or extended by entering Manual.

Open Reactor or Profile > Control & maintenance. Enter Manual and wait for confirmation. Test each actuator On, wait for confirmed On, then Off and wait for confirmed Off; reset between test sequences if the accelerated batch finishes. Stop the sprayer before testing heating and stop heating before testing the sprayer. In the high-temperature scenario, verify the heater reports its temperature limit and the fan cannot stop while cooling is required. Check that a new confirmation clears prior rejection feedback, and return to Automatic. Repeat in Arabic. These remain provisional simulation interlocks; Arduino owns physical safety.
