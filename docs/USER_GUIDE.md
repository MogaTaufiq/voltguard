# VoltGuard User Guide

> **Lock your Mac. Guard your gear.**

Panduan ini menjelaskan cara instalasi, pemakaian harian, arti setiap indikator, pengaturan, dan solusi masalah umum di VoltGuard.

---

## 1. Instalasi

### Build & Install Otomatis

Dari root repository VoltGuard, jalankan:

```bash
./scripts/build-app.sh --install --open
```

Perintah tersebut akan:
1. Mengompilasi binary release Swift.
2. Membundel `dist/VoltGuard.app` lengkap dengan ikon (`AppIcon.icns`) dan konfigurasi menu bar (`LSUIElement = true`).
3. Melakukan *ad-hoc code signing*.
4. Menyalin aplikasi ke `~/Applications/VoltGuard.app` dan langsung menjalankannya.

> **Catatan:** VoltGuard adalah aplikasi **Menu Bar only** (tidak menampilkan ikon di Dock). Setelah dijalankan, cari ikon **perisai petir** di kanan atas Menu Bar macOS.

---

## 2. Alur Penggunaan Harian

### Mode Auto-Arm (Direkomendasikan)
1. Colokkan charger (MagSafe, USB-C, atau Dock/Hub yang menyuplai daya).
2. Pastikan **Auto-Arm on Lock** aktif di popover Menu Bar (status menunjukkan **`READY`**).
3. Kunci MacBook sebelum meninggalkan meja dengan **`⌃⌘Q`** (`Control + Command + Q`).
4. Jika *Confirmation Chime* aktif, Mac akan berbunyi singkat sebagai tanda proteksi aktif (**`ARMED`**).
5. Jika seseorang mencabut kabel charger saat Mac terkunci:
   - Setelah melewati *Trigger Delay* (default `1s`), alarm sirene langsung berbunyi di volume **100%** lewat **Built-in Speakers**.
   - Menekan tombol *Mute*, menurunkan volume, mencolok headphone, atau mencolok balik charger **tidak akan mematikan alarm**.
6. Buka kunci MacBook dengan **Touch ID** atau **password sistem** → alarm langsung berhenti, dan volume serta output audio sebelumnya otomatis dikembalikan.

### Mode Arm Next Lock Once (Khusus Sesi Sekali Pakai)
Cocok jika kamu mematikan *Auto-Arm on Lock* di rumah, tetapi ingin mengaktifkan proteksi hanya untuk satu sesi lock saat bekerja di kafe:
1. Matikan **Auto-Arm on Lock**.
2. Aktifkan **Arm Next Lock Once** (badge berubah menjadi **`ONCE`**).
3. Kunci Mac (`⌃⌘Q`) → proteksi aktif untuk sesi itu saja. Setelah dibuka kembali, mode *Arm Once* otomatis reset ke OFF.

---

## 3. Arti Status & Ikon Menu Bar

| Badge | Ikon | Arti |
| :--- | :--- | :--- |
| **`STANDBY`** | Perisai garis (`bolt.shield`) | Aplikasi berjalan pasif (charger belum tercolok atau Auto-Arm OFF). |
| **`READY`** | Perisai isi (`bolt.shield.fill`) | Charger terpasang & Auto-Arm aktif. Begitu layar dikunci, langsung masuk `ARMED`. |
| **`ONCE`** | Perisai kunci garis (`lock.shield`) | *Arm Next Lock Once* dijadwalkan untuk sesi kunci berikutnya. |
| **`ARMED`** | Perisai kunci isi (`lock.shield.fill`) | Layar terkunci & proteksi aktif. Anti-sleep watchdog sedang menjaga proses tetap siaga. |
| **`GRACE`** | Perisai peringatan | Charger baru tercabut; menunggu masa toleransi (*Trigger Delay*). Jika kabel dicolok kembali sebelum waktu habis, alarm batal. |
| **`ALARM`** | Perisai seru (`exclamationmark.shield.fill`) | Sirene aktif di volume maksimal sampai Mac dibuka dengan Touch ID / password. |

---

## 4. Pengaturan (`Settings`)

Klik ikon roda gigi (`⚙`) di kanan atas popover Menu Bar untuk membuka jendela Settings:

### Tab General
- **Auto-Arm on Lock:** Otomatis mengaktifkan proteksi setiap kali Mac dikunci dalam kondisi tercolok daya AC.
- **Trigger Delay (0s – 5s):** Masa tunggu sebelum sirene berbunyi setelah kabel tercabut.
  - `0s (Instant)` → keamanan paling agresif, langsung berbunyi seketika.
  - `1s – 2s` → memberi toleransi kabel USB-C longgar atau kedipan arus listrik.
- **Confirmation Chime:** Memutar bunyi konfirmasi halus saat proteksi berhasil aktif.
- **Launch at Login:** Menjalankan VoltGuard otomatis saat macOS booting (menggunakan `SMAppService.mainApp`, hanya tersedia jika dijalankan dari bundle `VoltGuard.app`).

### Tab Audio & Guard
- **Alarm Sound Profile:** Pilih dan uji coba (*preview*) 3 profil suara bawaan:
  - *Emergency Siren* — sirene dual-tone menyapu, dioptimalkan untuk speaker MacBook.
  - *Tactical Pulse* — klakson 3-pulsa cepat berkontras tinggi.
  - *Piercing Alert* — nada tinggi bergantian yang tajam.
- **Force Built-in Speakers:** Mengalihkan output audio ke speaker internal MacBook saat alarm penuh agar headphone/earbud tidak bisa membungkam sirene.
- **Lock System Volume at 100%:** Mengunci volume 100% dan memaksa unmute tiap 200ms selama alarm berbunyi, lalu memulihkan pengaturan awal setelah unlock.

### Tab Activity
- Menampilkan riwayat lokal hingga 50 kejadian terakhir (`Protection Armed`, `Charger Unplugged`, `Charger Reconnected`, `Alarm Triggered`, `Alarm Dismissed`, `Alarm Tested`).
- Disimpan secara lokal di `~/Library/Application Support/VoltGuard/incidents.json`. Tidak ada pengiriman data ke internet.

---

## 5. Tombol Test Alarm

Tombol **Test Alarm** di popover Menu Bar memutar profil suara terpilih selama **3 detik pada volume aman (~28%)** tanpa membajak volume sistem atau memindahkan output device. Gunakan ini untuk memastikan audio berfungsi dengan aman di tempat umum.

---

## 6. Batasan Hardware & Troubleshooting

### Ikon VoltGuard tidak terlihat di Menu Bar
- Jika aplikasi lain sedang dalam mode **Fullscreen**, macOS otomatis menyembunyikan Menu Bar. Arahkan kursor ke tepi paling atas layar untuk memunculkannya.
- Pada MacBook dengan **notch**, jika ikon Menu Bar kamu sangat banyak, macOS bisa menyembunyikan ikon di balik area notch. Coba tutup beberapa utility menu bar lain atau tahan `Command` lalu geser ikon untuk merapikan posisi.

### Launch at Login tidak bisa diaktifkan
- Pastikan kamu menjalankan **`VoltGuard.app`** (hasil dari `./scripts/build-app.sh --install`), bukan via `swift run VoltGuard`.
- Jika muncul status *Requires Approval*, buka **System Settings → General → Login Items & Extensions** lalu izinkan VoltGuard.

### Bagaimana jika tutup laptop (lid) ditutup paksa?
- Saat `ARMED`, VoltGuard mengaktifkan `IOPMAssertion` (`PreventUserIdleSystemSleep`) sehingga layar boleh mati/gelap tanpa menidurkan CPU.
- Namun secara hardware di macOS, menutup *lid* (clamshell) saat menggunakan daya baterai tetap dapat memicu *clamshell sleep* tergantung pengaturan power macOS. Untuk perlindungan terbaik di tempat umum, biarkan layar MacBook tetap terbuka dalam kondisi terkunci (`⌃⌘Q`).
