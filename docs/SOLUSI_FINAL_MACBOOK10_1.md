# Diagnosis Final & Panduan Solusi Panas — MacBook 12-inch 2017 (`MacBook10,1`)

## 1. Akar Masalah Terbukti 100% (Bukan EFI, Bukan `MTLCompilerService`, Bukan `TahoeBezel`)
- **EFI aktif (`/Volumes/EFI`) sudah optimal:** XCPM aktif penuh, `CPUFriend` (`400 MHz` LFM · `500 MHz` Floor · `EPP 0xB4` · `io_epp_boost 0x70`) aktif, Wi-Fi ASPM L1 aktif, `ASPP-Override` / `FeatureUnlock` / `SimpleMSR` sudah OFF.
- **`MTLCompilerService` sudah diam (`0.0%` CPU)** setelah selesai rebuild shader cache pasca-boot (~41 detik total).
- **`TahoeBezel.app` ringan** (`6 ms/s`, `0.00 pkg idle wakeups/s`).
- **Biang Panas Sebenarnya (1:1 Berpasangan):**
  - `Google Chrome` `--type=gpu-process` + Tab Renderer berat + `WindowServer` sebelum flag Solarium/QuartzCore & Chrome Energy Saver aktif.

---

## 2. Hasil Verifikasi Benchmark (Sebelum vs Sesudah Optimasi — 14 Des 2026)

| Metrik (Saat Chrome Aktif) | Sebelum (Audit Awal) | Sesudah (Terverifikasi) | Status |
|---|---|---|---|
| `machdep.xcpm.cpu_thermal_level` | `112 – 118` (panas) | **`0 – 12`** (dingin penuh) | **Turun -90% s/d -100%** |
| `CPU_Speed_Limit` | `83%` (throttling 2.5 GHz) | **`100%`** (full 3.0 GHz) | **Nol throttling** |
| `Package Power` | `1.86W` nonstop | **`0.99W – 1.08W`** | **Hemat ~45%** |
| `Package 0 C-State Residency` | `11% – 22%` | **`48.4% – 49.2%`** | **>2x–4x lipat** |
| `GPU 0 C-State Residency` | `~80%` | **`96.18%`** | **Hampir full idle** |
| `WindowServer` CPU | `391 – 510 ms/s` | **`172 – 208 ms/s`** | **Turun >50%** |
| `Chrome GPU (Aperitif)` | `322 ms/s` | **`101 – 181 ms/s`** | **Turun ~45%** |
| `kernel_task` Wakeups | `992 wakeups/s` | **`496 wakeups/s`** | **Turun -50%** |

---

## 3. Status Setiap Langkah Perbaikan

### Langkah 1 — Google Chrome GPU & Energy Saver (**SELESAI & TERVERIFIKASI**)
- **Chrome GPU Backend:** Kembali **Hardware Accelerated** (`skia-graphite@1`, bebas `--use-gl=disabled`), `GPU 0 C-State = 96.2%`.
- **Chrome Energy Saver & Memory Saver:** Terverifikasi **ON** (`battery_saver_mode.state = 2`, `high_efficiency_mode.state = 2`).
- *(Opsional untuk YouTube)*: Pasang ekstensi **enhanced-h264ify** dan blokir **AV1** (serta VP9 jika masih hangat) agar Intel HD 615 memakai hardware decode H.264.

### Langkah 2 — Mode Tampilan Tahoe (`fix_windowserver_solarium.sh`) (**TERAPKAN 100% — SARAN 1x FULL RESTART**)
- Seluruh 13 flag di `/Users/Rizki/Library/Preferences/.GlobalPreferences.plist` (`CADisableBackdrops`, `SolariumForceFallback`, `SolariumNoBlurReducedFrost`, `com.apple.SwiftUI.DisableSolarium`, dll.) serta `reduceMotion=true` dan `reduceTransparency=false` **terverifikasi aktif 100%**.
- **Catatan Penting:** Logout saja tidak me-restart proses `WindowServer` (PID 168 masih sesi sejak awal boot). Lakukan **1x Full Restart (Reboot)** kapan saja sempat agar `WindowServer` memuat ulang `CADisableBackdrops` & `SolariumForceFallback` sejak awal boot — setelah itu `WindowServer` dan `Package C-State` akan makin optimal.

### Langkah 3 — Evaluasi `DontDoze.app` & SSD S3Xe (**AMAN**)
- Tetap pertahankan `sleep 0` + `disksleep 0` + `DontDoze` agar SSD S3Xe MacBook10,1 tidak hilang.
- `DontDoze` sudah memakai `AdvancedMode=true`, `FreezeAppsOnLidClose=true`, dan `TurboBoostMode=disableWhenLidClose` (bisa ubah ke `alwaysDisabled` jika ingin ekstra dingin saat browsing ringan).
- Jika nanti *update/rebuild* `DontDoze.app`, pertimbangkan:
  1. Lepas flag `-d` (`PreventUserIdleDisplaySleep`) dari `caffeinate` — cukup `caffeinate -ims` agar layar Retina 2304×1440 tetap bisa padam otomatis saat idle.
  2. Pastikan `FreezeAppsOnLidClose` mengirim `SIGSTOP` ke seluruh *child process* (`Google Chrome Helper`), bukan hanya PID induk.

### Langkah 4 — Bersih-Bersih EFI & Audit Daemon 3rd-Party (**SELESAI**)
- ~~Hapus `._CPUFriend.kext`, `RestrictEvents.kext.dSYM`, dan 4 sisa AppleDouble `._*` di dalam `/Volumes/EFI/EFI/OC/Kexts/CPUFriend.kext/`.~~ **(SELESAI)**
- **Hasil Audit 3rd-Party Launchd:** `OneDrive*`, `TeamsUpdaterDaemon`, `GoogleUpdater`, dan `OCLP` auto-updater **tidak aktif berjalan** di memori; hanya `com.docker.vmnetd` (`0.0%` CPU, 11 MB RAM) dan `com.tuxera.ntfs.agent` yang residen.
- *(Opsional bila diminta nanti)*: Sinkronkan EFI aktif (`/Volumes/EFI`) ke `Archive/MacBook10,1-Tahoe-Kit/EFI-Folder-Siap-Copy/` agar paket portabel ikut mendapatkan profil `CPUFriend` (`400/500 MHz`, `EPP 0xB4`, `io_epp_boost 0x70`) dan Wi-Fi ASPM L1 terbaru.
