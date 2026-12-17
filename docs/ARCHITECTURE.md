# VoltGuard Architecture & Technical Reference

Dokumen ini menjelaskan arsitektur internal VoltGuard, alur *state machine*, integrasi framework macOS, serta pola desain untuk memperluas aplikasi dengan modul utilitas baru.

---

## 1. Gambaran Besar Modul

VoltGuard dibagi menjadi dua target SwiftPM di [Package.swift](../Package.swift):

```text
VoltGuard
├── VoltGuardCore (Library)     # Pure logic + macOS system bindings (tanpa SwiftUI)
│   ├── Models/                 # State, PowerStatus, GuardSettings, IncidentEvent
│   ├── Protocols/              # Abstraksi service agar 100% bisa di-mock & diuji
│   ├── Services/               # Implementasi IOKit, CoreAudio, AVFoundation, SMAppService
│   └── Coordinator/            # GuardCoordinator (ObservableObject @MainActor)
└── VoltGuardApp (Executable)   # SwiftUI MenuBarExtra + Settings NSWindow
    ├── VoltGuardApp.swift      # Entry point + NSApplicationDelegateAdaptor
    ├── Support/                # SettingsWindowController
    └── Views/                  # Popover, Hero Card, Telemetry, Settings, Activity Log
```

Pemisahan ini membuat seluruh perilaku kritis (arming, grace period, anti-tamper alarm, audio synthesis, persistence) dapat diuji di `VoltGuardCoreTests` secara deterministik tanpa harus mengunci Mac atau membunyikan sirene sungguhan.

---

## 2. State Machine (`GuardCoordinator`)

`GuardCoordinator` ([GuardCoordinator.swift](../Sources/VoltGuardCore/Coordinator/GuardCoordinator.swift)) adalah pusat kendali *event-driven* berbasis `@MainActor`.

```mermaid
stateDiagram-v2
    [*] --> idle

    idle --> armed : screenIsLocked && AC Power && (AutoArm || ArmOnce)
    idle --> armed : AC Power connected while already locked

    armed --> idle : screenIsUnlocked
    armed --> gracePeriod : Battery Power detected (delay > 0s)
    armed --> alarming : Battery Power detected (delay == 0s)

    gracePeriod --> armed : AC Power reconnected before delay expires
    gracePeriod --> idle : screenIsUnlocked
    gracePeriod --> alarming : Grace timer expires

    alarming --> alarming : AC Power reconnected (IGNORED - anti-tamper)
    alarming --> idle : screenIsUnlocked (stops siren + restores audio)
```

### Invariant Keamanan Utama
1. **Anti-Tamper Unlock Only:** Setelah masuk ke state `.alarming`, menyambungkan charger kembali **tidak** menghentikan alarm. Hanya event `com.apple.screenIsUnlocked` (autentikasi OS via Touch ID / password) yang dapat memutus alarm.
2. **Scoped Sleep Assertion:** `IOPMAssertion` hanya diambil pada state `.armed`, `.gracePeriod`, dan `.alarming`, dan langsung dilepas saat kembali ke `.idle` atau `shutdown()`.
3. **One-Shot Arm Once:** Flag `armOnceQueued` langsung dikonsumsi (`false`) begitu berhasil masuk `.armed`, sehingga sesi kunci berikutnya tidak ikut ter-arm jika `autoArmOnLock == false`.

---

## 3. Integrasi macOS Framework

| Komponen | File | API macOS | Peran |
| :--- | :--- | :--- | :--- |
| **Power Monitor** | [IOKitPowerMonitor.swift](../Sources/VoltGuardCore/Services/IOKitPowerMonitor.swift) | `IOPSNotificationCreateRunLoopSource`, `IOPSCopyPowerSourcesInfo`, `IOPSCopyExternalPowerAdapterDetails` | Mendeteksi perpindahan AC ↔ Battery secara event-driven di main `CFRunLoop` + membaca kapasitas baterai, status charging, dan Watt adaptor. |
| **Lock Observer** | [DistributedLockObserver.swift](../Sources/VoltGuardCore/Services/DistributedLockObserver.swift) | `DistributedNotificationCenter` (`com.apple.screenIsLocked`, `com.apple.screenIsUnlocked`), `CGSessionCopyCurrentDictionary` | Mendeteksi lock/unlock layar serta mengecek status kunci sesi awal saat startup. |
| **Sleep Preventer** | [IOPMSleepPreventer.swift](../Sources/VoltGuardCore/Services/IOPMSleepPreventer.swift) | `IOPMAssertionCreateWithName` (`kIOPMAssertPreventUserIdleSystemSleep`) | Menjaga proses tetap hidup saat layar terkunci/padam agar event pencabutan IOKit tetap langsung diproses. |
| **Audio HAL Controller** | [CoreAudioDeviceController.swift](../Sources/VoltGuardCore/Services/CoreAudioDeviceController.swift) | `CoreAudio`, `AudioToolbox` (`kAudioHardwarePropertyDefaultOutputDevice`, `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`, `kAudioDevicePropertyMute`, `kAudioDeviceTransportTypeBuiltIn`) | Mengambil snapshot perangkat/volume/mute awal, mencari Built-in Speakers, memaksa unmute & volume `1.0`, dan memulihkan kondisi awal setelah unlock. |
| **Alarm Engine** | [TamperResistantAudioEngine.swift](../Sources/VoltGuardCore/Services/TamperResistantAudioEngine.swift) | `AVAudioPlayer`, `Timer` (200ms) | Memutar WAV secara looping tanpa jeda, menjalankan watchdog CoreAudio setiap 200ms, dan menyediakan mode *Test Alarm* pada volume aman (`0.28`). |
| **Audio Synthesizer** | [SirenSynthesizer.swift](../Sources/VoltGuardCore/Services/SirenSynthesizer.swift) | Pure Swift PCM 16-bit 44.1kHz WAV | Menghasilkan buffer audio 3 profil alarm + *confirmation chime* langsung di RAM tanpa file audio eksternal. |
| **Login Item** | [SMAppServiceManager.swift](../Sources/VoltGuardCore/Services/SMAppServiceManager.swift) | `SMAppService.mainApp` | Registrasi *Launch at Login* modern macOS 13+, dengan deteksi aman ketika dijalankan di luar `.app` bundle. |
| **Storage** | [IncidentLogStore.swift](../Sources/VoltGuardCore/Services/IncidentLogStore.swift), [SettingsStore.swift](../Sources/VoltGuardCore/Services/SettingsStore.swift) | `FileManager` (JSON), `UserDefaults` | Menyimpan max 50 insiden di `~/Library/Application Support/VoltGuard/incidents.json` dan preferensi di `UserDefaults`. |

---

## 4. Menambah Modul Utilitas Baru (Extensibility)

Karena VoltGuard direncanakan berkembang menjadi suite utility macOS yang tetap ringan, ikuti pola berikut saat menambahkan fitur baru (mis. *Lid-Close Guard*, *Caffeine / Keep Awake*, *USB Device Disconnect Alert*, atau *Stealth Snapshot*):

1. **Definisikan protocol baru** di `Sources/VoltGuardCore/Protocols/` agar implementasi OS terpisah dari logika bisnis.
2. **Tambahkan implementasi macOS** di `Sources/VoltGuardCore/Services/` dan pastikan mematuhi Swift 6 concurrency safety.
3. **Orkestrasi melalui coordinator** (tambahkan di `GuardCoordinator` atau buat sub-coordinator baru jika fitur bersifat independen).
4. **Tampilkan di UI** secara ringkas di popover (`MenuBarPopoverView`) hanya untuk kontrol aksi cepat; taruh konfigurasi detail di tab `SettingsView`.
5. **Tulis unit test** menggunakan mock di `Tests/VoltGuardCoreTests/` sebelum menguji di hardware asli.
