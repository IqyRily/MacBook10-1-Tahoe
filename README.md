<p align="center">
  <img src="assets/Thumbnail.jpeg" alt="MacBook Retina 12-inch 2017 — macOS Tahoe OpenCore EFI" width="100%" />
</p>

<h1 align="center">MacBook Retina 12-inch 2017 (<code>MacBook10,1</code>) — macOS Tahoe OpenCore EFI</h1>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-Tahoe%2026.7.3-0071e3?style=flat-square&logo=apple&logoColor=white" alt="macOS Tahoe 26.7.3" />
  <img src="https://img.shields.io/badge/OpenCore-1.0.7%20(REL)-333333?style=flat-square" alt="OpenCore 1.0.7" />
  <img src="https://img.shields.io/badge/Model-MacBook10%2C1-555555?style=flat-square" alt="MacBook10,1" />
  <img src="https://img.shields.io/badge/Thermal-XCPM%20%2B%20CPUFriend%20400MHz-2ea44f?style=flat-square" alt="Thermal Optimized" />
  <img src="https://img.shields.io/badge/Privacy-No%20Serial%20%2F%20UUID-success?style=flat-square" alt="No Serial or UUID" />
</p>

Paket **OpenCore EFI + Optimasi Thermal & Debloat macOS Tahoe** khusus untuk **MacBook Retina 12-inch (2017 · `MacBook10,1`)** berdesain *fanless*. Dirancang agar macOS Tahoe berjalan **dingin, responsif, bebas *thermal runaway***, dengan **Native XCPM**, **`CPUFriend` (`400 MHz` LFM · `500 MHz` Floor · `EPP 0xB4` · `io_epp_boost 0x70`)**, **Wi-Fi PCIe ASPM L1**, **`SkyLightBarFixup v2.0.1`**, serta skrip debloat *non-Accessibility* yang mematikan shader berat Liquid Glass ("Solarium") sambil mempertahankan Menu Bar tetap bersih & transparan.

> **Keamanan & Privasi Terverifikasi:** `config.plist` **tidak mengandung Serial Number, MLB, SystemUUID, maupun ROM** pribadi (`PlatformInfo` kosong, `UpdateSMBIOS=False`), sehingga MacBook asli tetap menggunakan identitas hardware bawaan pabrik masing-masing.

---

## Kompatibilitas Hardware

Kompatibel dengan seluruh varian **`MacBook10,1` (Retina, 12-inch, 2017)** karena memakai *board-id* yang sama (`Mac-EE2EBD4B90B839A8`):

| Komponen | Spesifikasi Teruji | Status |
|---|---|---|
| **CPU** | Intel Core m3-7Y32 / i5-7Y54 / i7-7Y75 (Kaby Lake-Y, Fanless) | Native XCPM + `CPUFriend` aktif (`400 MHz – 3.0 GHz`) |
| **GPU** | Intel HD Graphics 615 (1536 MB, Metal 3, 2304×1440 Retina) | Penuh via OCLP-Plus Post-Install Root Patch |
| **Wi-Fi & BT** | Broadcom BCM4350 (`pci14e4,43a3`) | Aktif + **PCIe ASPM L1** (`pci-aspm-default=02`, `brcmfx-aspm=2`) |
| **SSD NVMe** | Apple S3Xe NVMe (`IOS3XeFamily.kext`) | Aktif *(lihat catatan sleep di bawah)* |
| **Keyboard & Trackpad** | Apple HSSPI + Force Touch (`AppleTopCaseInjector`) | Penuh |
| **Kamera & Audio** | FaceTime HD (`AppleCameraInterface`) & Speaker Internal | Penuh |
| **Menu Bar & Bezel** | `SkyLightBarFixup v2.0.1` (`37 pt`) + `TahoeBezel.app` | Penuh (`0.0%` CPU idle, instan sejak Lock Screen) |

---

## Hasil Benchmark Thermal Terverifikasi (`Core m3-7Y32`, Fanless)

Pengukuran nyata menggunakan `powermetrics` & `sysctl machdep.xcpm` pada **macOS Tahoe 26.7.3 (Build 25G342)** dengan Google Chrome aktif:

| Metrik | Sebelum Optimasi | Sesudah Optimasi | Perubahan |
|---|---|---|---|
| **`machdep.xcpm.cpu_thermal_level`** | `112 – 118` (throttling) | **`0 – 12`** (sangat dingin) | **Turun -90% s/d -100%** |
| **`CPU_Speed_Limit`** | `83%` (mentok 2.5 GHz) | **`100%`** (full 3.0 GHz) | **Nol throttling** |
| **Package Power (`CPUs+GT+SA`)** | `1.86W` nonstop | **`0.99W – 1.08W`** | **Hemat ~45% daya** |
| **Package 0 C-State Residency** | `11% – 22%` | **`48.4% – 49.2%`** *(lebih tinggi saat idle penuh)* | **>2x – 4x lipat** |
| **GPU 0 C-State Residency** | `~80%` | **`96.18%`** | **GPU 96% idle** |
| **`WindowServer` CPU** | `391 – 510 ms/s` | **`172 – 208 ms/s`** | **Turun >50%** |
| **`kernel_task` Wakeups** | `992 wakeups/s` | **`496 wakeups/s`** | **Turun -50%** |

---

## Ringkasan Konfigurasi OpenCore & Kext

- **OpenCore:** `1.0.7` (`REL-107-2026-03-20`)
- **`boot-args`:** `keepsyms=1 debug=0x100 -amfipassbeta -nokcmismatchpanic -v dart=0 -cpufbeta brcmfx-aspm=2`
- **Wi-Fi Region:** `brcmfx-country = ID` *(pengguna di luar Indonesia dapat mengubahnya di `DeviceProperties -> PciRoot(0x0)/Pci(0x1d,0x0)/Pci(0x0,0x0)` menjadi `US` atau `#a` sesuai wilayah)*
- **Tuning Power Management Utama:**
  - `ASPP-Override.kext` = **OFF** *(agar `X86PlatformPlugin` native Kaby Lake berjalan penuh tanpa thermal runaway)*
  - `SimpleMSR.kext` = **OFF**
  - `FeatureUnlock.kext` = **OFF** *(opsional: bisa diubah ke `True` di `config.plist` jika membutuhkan AirPlay Receiver / Sidecar)*
  - `CPUFriendDataProvider.kext` = Custom profile **`400 MHz` LFM · `500 MHz` CPUFloor · `EPP 0xB4` · `io_epp_boost 0x70`**

<details>
<summary><strong>Daftar Lengkap Kext di <code>EFI/OC/Kexts</code></strong></summary>

| Kext | Versi | Status | Fungsi |
|---|---|---|---|
| `Lilu.kext` | `1.7.2` | **ON** | Kernel patcher utama |
| `CPUFriend.kext` | `1.3.0` | **ON** | Injeksi profil XCPM hemat daya |
| `CPUFriendDataProvider.kext` | `1.0.1` | **ON** | Profil kustom `Mac-EE2EBD4B90B839A8` (`400/500 MHz`, `EPP 0xB4`, `io_epp_boost 0x70`) |
| `SkyLightBarFixup.kext` | `2.0.1` | **ON** | Penyesuaian tinggi Menu Bar `37 pt` untuk `TahoeBezel` |
| `RestrictEvents.kext` | `1.1.7` | **ON** | Patch kompatibilitas macOS & update |
| `AMFIPass.kext` | `1.4.1` | **ON** | Kompatibilitas AMFI dengan root patch OCLP |
| `IOSkywalkFamily.kext` | `1.0` | **ON** | Stack Wi-Fi legacy macOS Tahoe |
| `IO80211FamilyLegacy.kext` + `AirPortBrcmNIC.kext` | `12.0` / `14.0` | **ON** | Driver Broadcom Wi-Fi |
| `AirportBrcmFixup.kext` | `2.2.0` | **ON** | Patch country code & ASPM L1 (`brcmfx-aspm=2`) |
| `IOS3XeFamily.kext` | `2.1.0` | **ON** | Driver SSD NVMe Apple S3Xe |
| `AppleTopCaseInjector.kext` + `AppleHSSPI*` | `2.0` | **ON** | Keyboard & Force Touch Trackpad |
| `AppleCameraInterface.kext` | `7.14.0` | **ON** | Kamera FaceTime HD |
| `CSLVFixup.kext` | `2.6.1` | **ON** | Patch stabilitas grafis/sistem |
| `AutoPkgInstaller.kext` | `1.0.4` | **ON** | Pendukung installer OCLP |
| `RSRHelper.kext` | `1.0.2` | **ON** | Pendukung Rapid Security Response |
| `CatalinaIntelI210Ethernet.kext` | `2.3.1` | **ON** | Pendukung adaptor Ethernet |
| `ECM-Override.kext` | `9.9.9` | **ON** | Override USB ECM |
| `FeatureUnlock.kext` | `1.1.8` | **OFF** | Dinonaktifkan demi efisiensi idle (opsional) |
| `SimpleMSR.kext` | `1.0` | **OFF** | Dinonaktifkan (tidak diperlukan) |
| `ASPP-Override.kext` | `9.9.9` | **OFF** | **Wajib OFF** agar native XCPM Kaby Lake berjalan |

</details>

---

## Struktur Repositori

```text
.
├── assets/
│   └── Thumbnail.jpeg                     # Banner README
├── EFI/                                   # OpenCore 1.0.7 EFI siap salin ke partisi EFI
├── System/                                # CoreServices boot.efi untuk Apple Boot Picker
├── apps/
│   └── TahoeBezel.app                     # Overlay sudut layar squircle + notch (0.0% CPU)
├── scripts/
│   ├── tahoe_feature_manager.sh           # Kontrol ON/OFF/Restore modular 25 fitur (AMAN/SEDANG/RISKY, Bezel & Liquid Glass)
│   ├── debloat_tahoe_macbook10_1.sh       # Debloat 180+ daemon sekaligus + Solarium disabler (punya --restore)
│   ├── toggle_liquid_glass.sh             # Switch Liquid Glass: on (Full) | light (Balanced) | off (Flat) | status
│   ├── fix_windowserver_solarium.sh       # Khusus mode flat/max-cooling WindowServer tanpa debloat daemon
│   ├── install_display_bezel.sh           # Installer TahoeBezel.app (XPC Event Interactive)
│   └── benchmark_thermal.sh               # Cek thermal, XCPM, Package Power, C-State & Chrome GPU
└── docs/                                  # Catatan audit EFI, analisis thermal & hasil benchmark
```

---

## Panduan Instalasi

### Langkah 1 — Pasang EFI ke Partisi EFI Internal (`disk0s1`)
1. Mount partisi EFI SSD internal:
   ```bash
   sudo diskutil mount disk0s1
   ```
2. Backup folder EFI lama (jika ada), lalu salin **`EFI`** dan **`System`** dari repositori ini ke `/Volumes/EFI/`:
   ```bash
   rm -rf /Volumes/EFI/EFI /Volumes/EFI/System
   cp -R ./EFI ./System /Volumes/EFI/
   diskutil unmount disk0s1
   ```

### Langkah 2 — Boot via OpenCore & Root Patch OCLP-Plus
1. Restart MacBook sambil menahan tombol **Option (`Alt`)**.
2. Pilih **EFI Boot** (tekan **`Ctrl + Enter`** untuk menjadikannya *default boot*).
3. Setelah masuk macOS Tahoe (khusus instalasi baru / pasca-update macOS), buka **OCLP-Plus** dan jalankan **HANYA `Post-Install Root Patch`** untuk driver Metal Intel HD 615, Wi-Fi, dan Audio.
   > **PERINGATAN:** **JANGAN** klik `Build and Install OpenCore` di OCLP-Plus, karena akan menimpa EFI kustom ini dan mengaktifkan kembali `ASPP-Override.kext` penyebab panas!

### Langkah 3 — Pilih Optimasi Modular (Direkomendasikan) atau Debloat Penuh
- **Mode Modular Interaktif / Per-Fitur (pilih sendiri mana yang AMAN vs RISKY, plus ON/OFF TahoeBezel & Liquid Glass):**
  ```bash
  sudo bash ./scripts/tahoe_feature_manager.sh                  # Menu interaktif (25 fitur + status real-time)
  sudo bash ./scripts/tahoe_feature_manager.sh preset safe      # Hanya matikan fitur AMAN (Spotlight/Time Machine/Continuity tetap ON)
  sudo bash ./scripts/tahoe_feature_manager.sh preset balanced  # Matikan AMAN + SEDANG (fitur RISKY tetap ON)
  sudo bash ./scripts/tahoe_feature_manager.sh enable spotlight_index  # Contoh aktifkan kembali 1 fitur
  sudo bash ./scripts/tahoe_feature_manager.sh bezel off        # Contoh matikan TahoeBezel (on|off|notch-on|notch-off|uninstall)
  sudo bash ./scripts/tahoe_feature_manager.sh restore-all      # Kembalikan seluruh 182 layanan & UI ke default macOS
  ```
- **Atau Debloat Penuh 1x Jalan (setara preset `aggressive`):**
  ```bash
  sudo bash ./scripts/debloat_tahoe_macbook10_1.sh
  ```
- **Switch Tampilan Liquid Glass kapan saja (`on` / `light` / `off` / `status`):**
  ```bash
  sudo bash ./scripts/toggle_liquid_glass.sh on      # Liquid Glass FULL (jam & Dock normal 100% Tahoe)
  sudo bash ./scripts/toggle_liquid_glass.sh light   # Balanced: jam & Dock tetap jernih, matikan refraction berat
  sudo bash ./scripts/toggle_liquid_glass.sh off     # Mode flat (pendinginan maksimal; jam/Dock jadi solid)
  sudo bash ./scripts/toggle_liquid_glass.sh status  # Cek mode aktif
  ```
- *(Opsional — pasang sudut membulat + notch instan sejak Lock Screen)*:
  ```bash
  sudo bash ./scripts/install_display_bezel.sh
  ```
- **Wajib Restart 1x penuh** *(bukan sekadar Logout)* agar proses `WindowServer` memuat konfigurasi `CADisableBackdrops` & `SolariumForceFallback` sejak boot.

---

## Tips Tambahan Agar Tetap Dingin Harian

1. **Google Chrome (Sangat Berpengaruh pada Intel HD 615):**
   - Aktifkan **Settings → Performance → Memory Saver = ON** dan **Energy Saver = ON** *(membatasi animasi background sehingga beban `gpu-process` & `WindowServer` turun drastis)*.
   - Pastikan akselerasi GPU hardware tetap aktif (jangan sampai fallback ke `--use-gl=disabled` software rendering).
   - *(Opsional untuk YouTube)*: Gunakan ekstensi **enhanced-h264ify** dan blokir codec **AV1** (serta VP9 bila perlu) agar pemutaran video memakai *hardware decoder* H.264.
2. **Catatan Sleep & SSD Apple S3Xe (`MacBook10,1`):**
   - Pada beberapa instalasi Tahoe di `MacBook10,1`, *deep sleep* dapat menyebabkan SSD NVMe S3Xe hilang saat bangun. Jika Anda menggunakan utilitas *anti-sleep* (seperti `DontDoze` + `pmset sleep 0`), hindari menahan *display sleep* (`caffeinate -d`) agar layar Retina 2304×1440 tetap bisa padam otomatis saat idle.

---

## Verifikasi & Restore

- **Verifikasi XCPM, Thermal, C-State & Chrome GPU:**
  ```bash
  sudo bash ./scripts/benchmark_thermal.sh
  ```
- **Cek cepat XCPM aktif (nilai harus `>= 1`):**
  ```bash
  sysctl machdep.xcpm.vectors_loaded_count
  ```
- **Kembalikan seluruh daemon & tampilan ke standar pabrik Apple kapan saja:**
  ```bash
  sudo bash ./scripts/debloat_tahoe_macbook10_1.sh --restore
  ```

---

## Kredit & Referensi

- **Acidanthera** — OpenCore, Lilu, CPUFriend, RestrictEvents, AirportBrcmFixup, FeatureUnlock
- **Dortania / OCLP-Plus** — Legacy hardware patching & macOS Tahoe support
- **Rizki Irfan Anshori** — Tuning EFI `MacBook10,1`, profil `CPUFriendDataProvider`, `SkyLightBarFixup v2.0.1`, `TahoeBezel.app`, dan skrip optimasi Tahoe
