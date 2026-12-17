<p align="center">
  <img src="assets/icon.svg" width="84" height="84" alt="VoltGuard icon">
</p>

<h1 align="center">VoltGuard</h1>

<p align="center">
  <strong>Lock your Mac. Guard your gear.</strong><br>
  A lightweight, open-source macOS menu bar utility that sounds a tamper-resistant alarm if someone unplugs your charger while your MacBook is locked.
</p>

---

## Features (MVP)

- **Instant Power Monitoring (`IOKit`)** — Event-driven AC/battery detection via `IOPSNotificationCreateRunLoopSource` (near-zero CPU usage, supports MagSafe, USB-C, and docks).
- **Auto-Arm on Lock & Arm Next Lock Once** — Automatically arms when you lock your Mac (`⌃⌘Q`) on AC power, or queue a one-shot guard session for cafes and coworking spaces.
- **Anti-Sleep Watchdog (`IOPMAssertion`)** — Acquires `PreventUserIdleSystemSleep` only while armed so macOS doesn't freeze monitoring when the screen turns off.
- **Tamper-Resistant Audio Engine (`CoreAudio` + `AVFoundation`)** —
  - Synthesizes 3 built-in alarm profiles (*Emergency Siren*, *Tactical Pulse*, *Piercing Alert*) with zero external audio assets.
  - Forces output to **Built-in Speakers** so plugging in headphones cannot silence the alarm.
  - Overrides mute & volume-down keys every 200ms at 100% until you authenticate with Touch ID or password, then restores your previous output device and volume.
- **Smart Trigger Delay (Grace Period)** — Configurable 0–5s tolerance for loose cables; reconnecting within the grace period cancels the alarm.
- **Confirmation Chime & Local Incident History** — Subtle arming chime and local JSON activity log (`~/Library/Application Support/VoltGuard/incidents.json`).
- **100% Offline & Zero Telemetry** — No network requests, no accounts, pure Apple frameworks.

## Quick Start

### Build & Install `VoltGuard.app`

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh --install --open
```

This compiles a release build, bundles `dist/VoltGuard.app` with `LSUIElement = true` (menu bar only, no Dock icon), generates `AppIcon.icns`, ad-hoc signs it, installs it to `~/Applications/VoltGuard.app`, and launches it.

### Development & Testing

```bash
# Run unit tests (state machine, WAV synthesis, persistence, read-only IOKit/CoreAudio probes)
swift test

# Run directly from SwiftPM
swift run VoltGuard

# Or open in Xcode
open Package.swift
```

## Architecture

VoltGuard is split into two SwiftPM targets so contributors can easily add new Mac security/utility modules:

- **`VoltGuardCore`** — Protocol-driven state machine (`GuardCoordinator`), `IOKitPowerMonitor`, `DistributedLockObserver`, `IOPMSleepPreventer`, `CoreAudioDeviceController`, `TamperResistantAudioEngine`, `SirenSynthesizer`, `SMAppServiceManager`, and `IncidentLogStore`.
- **`VoltGuardApp`** — Native SwiftUI `MenuBarExtra` popover and multi-tab Settings window.

## Documentation

- **[Documentation Index](docs/README.md)**
- **[User Guide](docs/USER_GUIDE.md)** — Installation, daily usage, status badges, settings, and troubleshooting.
- **[Architecture & Technical Reference](docs/ARCHITECTURE.md)** — State machine diagram, IOKit/CoreAudio integration, and extending VoltGuard with new utility modules.
- **[Development & Contributing](docs/DEVELOPMENT.md)** — Local setup, testing, Xcode workflow, and `.app` bundle packaging.

## Hardware Note

VoltGuard prevents idle system sleep while armed (`kIOPMAssertPreventUserIdleSystemSleep`), keeping power-disconnect detection active when your screen is locked and dark. However, closing the MacBook lid while on battery may still trigger macOS hardware clamshell sleep depending on system power settings.

## Roadmap

- Open-source landing page & notarized `.dmg` releases
- Additional native macOS guard & utility modules
- Custom audio import (`.wav` / `.aiff` / `.mp3`)
- Optional opt-in local intruder snapshot & webhook alerts

## License

MIT — see [LICENSE](LICENSE).
