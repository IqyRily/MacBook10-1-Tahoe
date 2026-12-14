# Laporan Audit EFI & Optimasi macOS Tahoe — MacBook 12-inch 2017 (`MacBook10,1`)

**Tanggal Audit:** 14 Desember 2026  
**Perangkat:** MacBook10,1 · Intel Core m3-7Y32 (1.1 GHz, 2C/4T, Fanless) · 8 GB RAM · Intel HD Graphics 615 (1536 MB, Metal 3, 2304×1440 Retina)  
**Sistem:** macOS Tahoe 26.7.3 (Build 25G342 · Darwin 25.6.0) · OCLP-Plus · SIP Custom (`03080000`)

---

## Ringkasan Eksekutif (Skor Kesetaraan Ringan ala Catalina)
- **Skor EFI Aktif (`/Volumes/EFI`):** **9.0 / 10** — Jauh lebih baik dan jauh lebih dingin daripada EFI bawaan OCLP (`Archive/EFI`). XCPM + `CPUFriend` + Wi-Fi ASPM L1 semua terverifikasi aktif 100% di level kernel/`ioreg`.
- **Skor Konfigurasi OS & Debloat:** **6.5 / 10** — Pemangkasan daemon Apple sudah sangat bagus (122 User Agents + 67 System Daemons nonaktif), **TETAPI** mesin masih masuk *moderate thermal throttling* (`CPU_Speed_Limit = 83%`, `cpu_thermal_level = 118`, max clock turun 3.0 → 2.5 GHz) karena 4 penyebab utama di level OS/UI yang belum tuntas.

---

## Bagian 1: Audit EFI Aktif (`/Volumes/EFI`) vs EFI Bawaan (`Archive/EFI`)

### 1.1 Yang Sudah Sangat Tepat & Terverifikasi Berjalan
1. **Native XCPM Power Management Aktif Penuh (Kunci Utama Anti-Panas):**
   - Di `Archive/EFI` bawaan OCLP, `ASPP-Override.kext`, `SimpleMSR.kext`, dan `FeatureUnlock.kext` masih **Enabled**.
   - Di `/Volumes/EFI` aktif, ketiganya sudah **Disabled (`False`)**. Hasil verifikasi kernel:
     - `machdep.xcpm.mode = 1`
     - `machdep.xcpm.vectors_loaded_count = 1`
     - `machdep.xcpm.ratio_changes_total = 2,166,129`
   - Artinya `X86PlatformPlugin` native Kaby Lake berjalan penuh (bebas thermal runaway).

2. **`CPUFriend.kext` (1.3.0) + `CPUFriendDataProvider.kext` Terverifikasi Override Profil Apple:**
   Perbandingan byte-level antara `CPUFriendDataProvider.kext` aktif vs bawaan Apple (`Mac-EE2EBD4B90B839A8.plist`):
   - **Stock Apple:** LFM `1300 MHz` · CPUFloor `1000 MHz` · `EPP = 0x80` (128, balanced) · `io_epp_boost = 0x20` (32, sangat agresif boost saat I/O)
   - **EFI Aktif Kamu:** LFM **`400 MHz`** · CPUFloor **`500 MHz`** · `EPP = 0xB4` (**180**, sangat hemat daya/dingin) · `io_epp_boost = 0x70` (**112**, lonjakan boost I/O jauh lebih kalem)
   - *Catatan:* Profil aktual di EFI kamu bahkan lebih dingin daripada catatan di `CARA_PAKAI.md` (yang menulis 600 MHz / EPP 0x90).

3. **Wi-Fi PCIe ASPM L1 Aktif & Tepat Sasaran:**
   - `DeviceProperties` menyuntikkan `pci-aspm-default = 02000000` (ASPM L1) pada `Pci(0x1d,0x0)` dan `Pci(0x1d,0x0)/Pci(0x0,0x0)` + `brcmfx-country = ID`, disertai boot-arg `brcmfx-aspm=2`.
   - Terverifikasi di `ioreg` tepat menempel pada chip Wi-Fi Broadcom `ARPT` (`pcidebug 2:0:0`, `pci14e4,43a3`, `"pci-aspm-default" = 2`). Ini efektif mengurangi panas idle modul Wi-Fi.

4. **Kext Wajib & Kustomisasi Rapi:**
   - `SkyLightBarFixup.kext` v2.0.1 (`com.rizki.SkyLightBarFixup`), `Lilu`, `RestrictEvents`, `AMFIPass`, stack Wi-Fi legacy (`IOSkywalkFamily` + `IO80211FamilyLegacy` + `AirportBrcmFixup`), `AppleHSSPI*`, `AppleTopCaseInjector`, `AppleCameraInterface` ter-load normal.

### 1.2 Celah Minor EFI yang Bisa Dirapikan
- **File sampah di `/Volumes/EFI/EFI/OC/Kexts/`:** Terdapat `._CPUFriend.kext` (macOS AppleDouble resource fork) dan `RestrictEvents.kext.dSYM`, serta 3 folder kext yang sudah `Enabled=False` (`FeatureUnlock.kext`, `SimpleMSR.kext`, `ASPP-Override.kext`). Tidak di-load kernel, namun sebaiknya `._CPUFriend.kext` dan `.dSYM` dihapus agar EFI bersih.
- **`boot-args` debug masih aktif:** `keepsyms=1 debug=0x100 -amfipassbeta -nokcmismatchpanic -v dart=0 -cpufbeta brcmfx-aspm=2`. Tidak menambah panas runtime, tetapi `-v` (verbose) sedikit memperlambat boot dan `debug=0x100` menahan mesin saat panic. Jika sistem sudah stabil harian, `-v` opsional bisa dilepas.
- **Metadata NVRAM:** `OCLP-Version` di EFI aktif tercatat `3.2.1` (di `Archive/EFI` `3.2.2`). Sekadar catatan agar tidak salah klik *Build and Install OpenCore* di OCLP-Plus karena akan menimpa EFI kustom kamu.

---

## Bagian 2: Audit Pengaturan OS & Debloat (Penyebab Utama Panas Saat Ini)

Meskipun EFI sudah sangat dingin, saat inspeksi (uptime 1 jam) terukur:
- `CPU_Speed_Limit = 83%` (`hard_plimit_max_100mhz_ratio = 25` → 2.5 GHz dari 3.0 GHz)
- `machdep.xcpm.cpu_thermal_level = 118` (sudah masuk batas Moderate Thermal Pressure)
- `machdep.xcpm.io_thermal_level = 68`
- Load average: `4.73 / 6.30 / 6.82` (tinggi untuk CPU 2-core)

### Temuan #1 (PALING KRITIS): `WindowServer` Membakar 26%–38% CPU Terus-Menerus & Konfigurasi Liquid Glass ("Solarium") Tidak Sinkron
- **`WindowServer` mencatat 18 menit 30 detik CPU time** hanya dalam ~1 jam uptime — penyumbang beban GPU/CPU nomor 1!
- Audit `defaults` user `Rizki` (UID 503) mengungkap **ketidaksinkronan** dengan skrip `debloat_tahoe_macbook10_1.sh`:
  - **Belum aktif / hilang di `NSGlobalDomain`:**
    - `SolariumForceFallback` *(tidak ada — seharusnya `true`)*
    - `SolariumNoBlurReducedFrost` *(tidak ada — seharusnya `true`)*
    - `CADisableBackdrops` *(tidak ada — seharusnya `true`)*
    - `com.apple.SwiftUI.DisableSolarium` *(tidak ada di global; malah di `com.apple.finder` eksplisit bernilai `0`!)*
  - **`com.apple.universalaccess` terbalik dari skrip:**
    - `reduceMotion = 0` *(OFF — seharusnya `1` agar animasi/transisi ringan ala Catalina)*
    - `reduceTransparency = 1` *(ON — padahal skrip menyarankan OFF jika sudah mematikan Solarium/CADisableBackdrops, atau biarkan ON jika memang tidak masalah dengan menu bar solid)*
  - Yang saat ini aktif baru sebagian: `NSGlassMaterialDisabled = 1`, `NSGlassDiffusionSetting = 1`, `SolariumDisableOuterRefraction = 1`, `SolariumDisableFocusForegroundEffects = 1`, `SolariumEnableDockExteriorEffects = 0`.
- **Kesimpulan:** Shader backdrop/compositing Tahoe belum sepenuhnya mati di QuartzCore/SwiftUI, sehingga Intel HD 615 & `WindowServer` bekerja keras terus-menerus.

### Temuan #2: `Google Chrome` + Renderer = Penyumbang Panas Terbesar Kedua (~22 Menit CPU Time / 1 Jam)
- Kumulatif CPU dalam 1 jam:
  - `Google Chrome Helper (Aperitif)`: `11m 49s`
  - `Google Chrome Helper (Aperitif Renderer)` (2 proses teratas): `5m 49s` + `0m 30s`
  - `Google Chrome`: `3m 45s`
  - Total RAM Chrome > 1.3 GB dari 8 GB RAM, dan memicu `WindowServer` ikut tinggi.
- Di Core m3-7Y32 fanless (4.5W TDP), Chrome sangat mudah mendorong thermal ke throttling, terutama jika memutar video YouTube dengan codec VP9/AV1 (software decode) atau banyak tab aktif.
- **Rekomendasi:** Gunakan Safari untuk browsing harian; jika wajib Chrome, aktifkan **Memory Saver** + **Energy Saver**, dan gunakan ekstensi pembatas codec ke **H.264** (`enhanced-h264ify`) agar Intel HD 615 memakai *hardware decoder*.

### Temuan #3: `pmset sleep 0` + `DontDoze.app` (`caffeinate`) Mencegah Deep Idle & Display Sleep
- `pmset -g custom` menonaktifkan sleep penuh di Battery maupun AC (`sleep 0`, `standby 0`, `autopoweroff 0`, `hibernatemode 0`).
- `DontDoze.app` menjalankan `caffeinate` (PID 1216) yang menahan 4 assertion sekaligus:
  - `PreventUserIdleSystemSleep`
  - `PreventUserIdleDisplaySleep`
  - `PreventSystemSleep`
  - `PreventDiskIdle`
- Akibatnya `machdep.xcpm.deep_idle_count = 0` dan layar Retina 2304×1440 pun dicegah tidur!
- **Rekomendasi:** Jika `sleep 0` memang disengaja untuk menghindari bug sleep/wake Tahoe pada `MacBook10,1`, cukup tahan `SystemSleep` saja—**jangan tahan `PreventUserIdleDisplaySleep`** agar layar tetap bisa padam otomatis (hemat 3–5 Watt & jauh lebih adem saat ditinggal).

### Temuan #4: Debloat Daemon Apple Sudah Sangat Bersih (95%), Tapi Daemon Pihak Ketiga Masih Banyak
- **Bagian yang sudah sangat bagus:**
  - **122 User LaunchAgents** & **67 System LaunchDaemons** Apple nonaktif (Siri, Apple Intelligence, Analytics, Trial, Tips, ScreenTime, Backup, Spotlight Knowledge, GameController, dll.).
  - Spotlight indexing pada `/System/Volumes/Data`, `/Volumes/Personal`, `/Volumes/Pekerjaan` sudah OFF (`mds` & `mds_stores` hanya ~9 detik total dalam 1 jam).
  - `com.apple.dynamic_pager` (swap) tetap sehat (*on-demand*, tidak di-disable sehingga aman dari freeze OOM di RAM 8 GB).
  - `TahoeBezel.app` ringan (25 detik CPU / 1 jam, 0.0% idle, 38 MB RAM), namun tetap layak diuji singkat A/B apakah overlay transparan layar penuhnya ikut memicu `WindowServer` saat dipakai bersama Chrome.
- **Daemon pihak ketiga yang masih aktif/terdaftar dan layak ditinjau/dimatikan jika tidak dipakai rutin:**
  - `com.google.GoogleUpdater.wake.plist` (auto-updater Chrome)
  - 5 daemon Microsoft: `OneDriveStandaloneUpdater`, `OneDriveStandaloneUpdaterDaemon`, `OneDriveUpdaterDaemon`, `SyncReporter`, `TeamsUpdaterDaemon` (dan `office.licensingV2.helper` bila perlu saja)
  - `com.docker.socket` & `com.docker.vmnetd` (Docker di Core m3 8 GB sangat berat bila dibiarkan aktif di background)
  - `com.rogueamoeba.loopbackd`, `aceagent`, `acetool` (audio virtual)
  - `com.tuxera.ntfs.agent`
  - 3 daemon background OCLP: `auto-patch`, `macos-update`, `os-caching` (jika tidak rutin update OS/root patch, `os-caching` & `macos-update` bisa dimatikan)
- **Catatan minor:** `com.apple.PerfPowerServices` & `PerfPowerServicesExtended` berstatus disabled — aman untuk hemat background write, efek sampingnya hanya grafik riwayat penggunaan baterai di System Settings tidak tercatat.

---

## Bagian 3: Rekomendasi Paket Aksi Lanjutan (Pilih Sesuai Kebutuhan)

Belum ada file EFI atau pengaturan OS yang diubah pada tahap audit ini. Jika kamu ingin melanjutkan ke tahap eksekusi, beri tahu paket mana yang ingin dijalankan:

1. **Paket A — Tuntaskan Liquid Glass / Solarium & Reduce Motion (Dampak Terbesar ke `WindowServer` & Panas):**
   Menerapkan penuh `SolariumForceFallback`, `SolariumNoBlurReducedFrost`, `CADisableBackdrops`, `com.apple.SwiftUI.DisableSolarium` (global & Finder), `reduceMotion = true`, serta menentukan pilihan `reduceTransparency` (`false` untuk menu bar transparan bersih vs `true` untuk solid maksimal).
2. **Paket B — Pangkas Daemon Pihak Ketiga (`GoogleUpdater`, `Microsoft/OneDrive/Teams`, `Docker`, `OCLP background`, dll.):**
   Menonaktifkan *updater* dan *helper* pihak ketiga yang tidak dipakai harian agar idle CPU & RAM lebih mendekati Catalina.
3. **Paket C — Bersih-Bersih EFI (`/Volumes/EFI`):**
   Menghapus file sampah `._CPUFriend.kext` dan `RestrictEvents.kext.dSYM` (serta opsional menghapus `-v` dari `boot-args` setelah backup `config.plist`).
4. **Paket D — Uji A/B `WindowServer` (Chrome vs Safari & `TahoeBezel`) + Tuning `DontDoze`:**
   Mengukur langsung penurunan `%CPU WindowServer` dan `cpu_thermal_level` setelah optimasi diterapkan.