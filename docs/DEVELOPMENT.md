# Development & Contributing Guide

Panduan untuk membangun, menguji, mem-package, dan berkontribusi pada VoltGuard.

---

## 1. Prasyarat

- **macOS 13.0 (Ventura)** atau lebih baru (Apple Silicon atau Intel)
- **Xcode / Swift 6.0+** (`swift --version` dapat berjalan di terminal)
- Tidak membutuhkan dependency pihak ketiga (100% Apple frameworks)

---

## 2. Struktur Repository

```text
voltguard/
├── Package.swift                  # Konfigurasi SwiftPM (VoltGuardCore, VoltGuard, Tests)
├── README.md                      # Ringkasan proyek
├── LICENSE                        # Lisensi MIT
├── assets/
│   └── icon.svg                   # Ikon brand VoltGuard
├── docs/                          # Dokumentasi pengguna, arsitektur, dan developer
├── scripts/
│   └── build-app.sh               # Builder release VoltGuard.app + AppIcon.icns + codesign
├── Sources/
│   ├── VoltGuardCore/             # Core engine, models, protocols, services
│   └── VoltGuardApp/              # SwiftUI menu bar app & Settings window
└── Tests/
    └── VoltGuardCoreTests/        # Unit tests + read-only hardware probes
```

---

## 3. Perintah Pengembangan Harian

### Menjalankan Unit Test
```bash
swift test
```
Suite test mencakup:
- Transisi state machine (`GuardCoordinatorTests`): auto-arm, battery ignore, instant trigger, grace period cancel & expire, anti-tamper reconnect, arm-once, unlock saat grace period, dan shutdown cleanup.
- Validasi header PCM WAV (`SirenSynthesizerTests`) untuk seluruh profil suara & chime.
- Persistensi & pembatasan kapasitas log (`IncidentLogStoreTests`).
- Probe read-only IOKit & CoreAudio di Mac lokal tanpa mengubah volume atau membunyikan audio.

### Menjalankan Langsung dari Terminal (Debug)
```bash
swift run VoltGuard
```
> Catatan: Saat dijalankan via `swift run`, `SMAppService` (Launch at Login) akan otomatis menandai status sebagai *Unavailable* karena tidak berada di dalam `.app` bundle.

### Membuka di Xcode
```bash
open Package.swift
```
Pilih scheme **`VoltGuard`** lalu tekan `⌘R` untuk run atau `⌘U` untuk test.

---

## 4. Build & Packaging `VoltGuard.app`

Gunakan script [build-app.sh](../scripts/build-app.sh):

```bash
# Build ke dist/VoltGuard.app saja
./scripts/build-app.sh

# Build + install ke ~/Applications/VoltGuard.app
./scripts/build-app.sh --install

# Build + install + langsung jalankan
./scripts/build-app.sh --install --open
```

Script ini otomatis:
- Menjalankan `swift build -c release`
- Merender multi-resolusi PNG (`16x16` hingga `1024x1024`) via AppKit/CoreGraphics dan mengonversinya menjadi `AppIcon.icns` lewat `iconutil`
- Membuat `Contents/Info.plist` (`LSUIElement = true`, `CFBundleIdentifier = dev.voltguard.app`)
- Menandatangani bundle dengan `codesign --force --deep --sign -` dan memverifikasinya dengan `codesign --verify --deep --strict`

---

## 5. Panduan Kontribusi

1. **Zero Warning Policy:** Pastikan `swift test` dan `swift build -c release` bersih dari warning Swift 6 concurrency.
2. **Offline-First & Privacy:** Fitur inti tidak boleh menambah telemetri, analytics, atau izin jaringan/kamera tanpa opt-in eksplisit dari pengguna.
3. **Test Setiap Perubahan Core:** Semua perubahan pada state machine atau penyimpanan harus disertai unit test deterministik di `Tests/VoltGuardCoreTests/` (hindari `sleep` di test; gunakan `ControlledDelayScheduler`).
4. **Native macOS UX:** Pertahankan tampilan popover yang ringkas, responsif di Light & Dark Mode, dan ramah VoiceOver/Accessibility.
