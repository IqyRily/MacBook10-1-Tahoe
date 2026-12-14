# Perbandingan 3 Versi EFI & Analisis Penyebab Panas Pasca-Restart (`MacBook10,1`)

**Tanggal:** 14 Desember 2026  
**Sumber Data:** Diff penuh `config.plist` + dekode byte-level `CPUFriendDataProvider.kext` + `powermetrics` (Watt, C-State, Frekuensi, Wakeups, Top Energy Tasks) + inspeksi `DontDoze.app`.

---

## 1. Perbandingan Lengkap 3 EFI: `CURRENT` vs `ARCHIVE_OLD` vs `TAHOE_KIT`

| Komponen / Parameter | `ARCHIVE_OLD` (`Archive/EFI` Lama) | `TAHOE_KIT` (`EFI-Folder-Siap-Copy`) | `CURRENT` (`/Volumes/EFI` Sekarang) | Kesimpulan |
|---|---|---|---|---|
| **`ASPP-Override.kext`** | `True` (ON) | `False` (OFF) | **`False` (OFF)** | **CURRENT jauh lebih baik.** Di `ARCHIVE_OLD`, `ASPP-Override` ON mengganggu native XCPM Kaby Lake. |
| **`SimpleMSR.kext`** | `True` (ON) | `False` (OFF) | **`False` (OFF)** | **Aman OFF.** `DontDoze.app` pakai `DisableTurboBoost.64bits.kext`, bukan `SimpleMSR`. |
| **`FeatureUnlock.kext`** | `True` (ON) | `True` (ON) | **`False` (OFF)** | **CURRENT paling ringan** (mengurangi overhead fitur kontinuitas). |
| **`SkyLightBarFixup.kext`** | Tidak ada | `True` (ON) | **`True` (ON)** | Aktif v2.0.1 untuk tinggi menu bar 37 pt. |
| **`CPUFriend` LFM / CPUFloor** | `600 MHz` / `1000 MHz` | `600 MHz` / `1000 MHz` | **`400 MHz` / `500 MHz`** | **CURRENT paling dingin saat idle** (clock bisa turun sampai 400 MHz). |
| **`CPUFriend` EPP** | `0xFF` (255, max hemat) | `0x90` (144) | **`0xB4` (180, hemat-seimbang)** | Di `ARCHIVE_OLD`, meski EPP `0xFF`, boot-arg `-cpufbeta` **TIDAK ADA** sehingga di Tahoe `CPUFriend` berisiko tidak load. Di `CURRENT`, `-cpufbeta` ada & terverifikasi aktif 100%! |
| **`CPUFriend` `io_epp_boost`** | `0x20` (32, agresif) | `0x20` (32, agresif) | **`0x70` (112, kalem)** | **CURRENT jauh lebih dingin** saat banyak aktivitas I/O (disk/Wi-Fi). |
| **Wi-Fi ASPM L1 (`DeviceProperties` + `boot-args`)** | Tidak ada (`brcmfx-country` saja) | Tidak ada (`brcmfx-country` saja) | **`pci-aspm-default=02` + `brcmfx-aspm=2`** | **CURRENT lebih bagus** dan terverifikasi menempel di `ARPT` (`pci14e4,43a3`). |
| **`Kernel Quirks`** | `SetApfsTrimTimeout=True` | `SetApfsTrimTimeout=False` | **`SetApfsTrimTimeout=False`** | Aman (SSD internal Apple tidak butuh timeout quirk tambahan). |
| **`OCLP-Version` NVRAM** | `3.2.2` | `3.2.1` | `3.2.1` | Hanya metadata versi; jangan klik *Build & Install OpenCore* di OCLP-Plus agar EFI kustom tidak tertimpa. |

**Kesimpulan EFI:** **EFI `CURRENT` kamu TIDAK bermasalah** — malah merupakan versi paling matang dan paling dingin dari ketiga EFI yang ada. Masalah panas pasca-restart **bukan** berasal dari modifikasi EFI baru kamu.

---

## 2. Jawaban Pasti: Kenapa Kemarin Adem (Liquid Glass + Animasi ON), Tapi Setelah Restart Panas Lagi & Ubah `reduceTransparency` Tidak Mempan?

### 2.1 Bukan `MTLCompilerService` Lagi Biang Utamanya Sekarang
- Hasil `ps` membuktikan keempat proses `MTLCompilerService` saat ini sudah **0.0% CPU** (total kumulatif hanya 41 detik saat awal boot untuk rebuild shader cache Metal, lalu diam).
- Jadi mematikan Spotlight kemarin memang berhasil meredam `MTLCompilerService` dari beban ML.

### 2.2 Biang Panas Sebenarnya (Terbukti di `powermetrics` Hardware X-Ray)
Data `powermetrics` 2 detik saat mesin berjalan mengungkap kondisi nyata di level silikon Core m3-7Y32:
- **Package Power:** `1.86W` terus-menerus (padahal idle sehat m3-7Y32 fanless seharusnya `0.4W–0.8W`).
- **Package 0 C-State Residency:** **HANYA `22.12%`** (`C8: 0.18%`, `C9: 0.00%`, `C10: 0.00%`) — padahal idle sehat seharusnya **`75%–90%`**. CPU tidak pernah sempat istirahat panjang sehingga panas terus menumpuk sampai `cpu_thermal_level = 118` (`CPU_Speed_Limit = 83%`).
- **3 Proses Pembakar Utama yang Terekam Langsung:**
  1. **`WindowServer` (PID 168):** **`391.77 ms/s` (~39% CPU nonstop)** · **`47.17 deadlines/detik (<2 ms)`** · `96.78 wakeups/s` · total sudah **23 menit 19 detik** CPU time!
  2. **`Google Chrome Helper (Aperitif)` + Renderer + Chrome:**
     - `Google Chrome Helper (Aperitif)` (GPU/Utility): **`322.43 ms/s` (~32% CPU)** + **`124.01 wakeups/s`** (`78.30 pkg idle wakeups/s`!)
     - `Google Chrome Helper (Aperitif Renderer)`: **`136.57 ms/s` (~14% CPU)** + `75.86 wakeups/s`
     - `Google Chrome` + helper lain: **`76.25 ms/s`**
     - **Total Chrome saja = ~535 ms/s (>53% dari 1 core terus-menerus!)**
  3. **`kernel_task`:** **`760.59 wakeups/s`** (`196.96 pkg idle wakeups/s`) + **`75.38 deadlines/s`** — dipicu langsung oleh loop rendering/VSync ~50–60 FPS dari Chrome + `WindowServer`.
- *(Info tambahan: `TahoeBezel` hanya `6.01 ms/s` dan `0.00 pkg idle wakeups/s` — **sangat ringan & bukan biang panas**; `WhatsApp` memakai `45.11 ms/s`; `com.apple.amp.devicesui` `9.60 ms/s`; `UniversalControl` `4.84 ms/s`.)*

### 2.3 Kenapa Efeknya Baru Panas Tepat SETELAH RESTART & Kenapa Ubah `reduceTransparency` Tidak Bikin Adem?
Ada **3 alasan teknis yang terjadi bersamaan saat restart**:
1. **Pengaturan Liquid Glass (`NSGlobalDomain`) Baru Berubah Total Setelah Restart:**
   - Di macOS Tahoe, perubahan flag QuartzCore/DesignLibrary (`SolariumForceFallback`, `SolariumNoBlurReducedFrost`, `CADisableBackdrops`, `NSGlass*`) baru diterapkan penuh saat `WindowServer` dan aplikasi di-restart (reboot).
   - Saat ini di user `Rizki`, 3 flag penahan beban GPU paling penting dari skrip debloat kamu **HILANG / tidak aktif**: `SolariumForceFallback`, `SolariumNoBlurReducedFrost`, dan `CADisableBackdrops`, ditambah `reduceMotion = 0` dan Finder `com.apple.SwiftUI.DisableSolarium = 0`.
   - Karena kemarin kamu sempat menyalakan kembali Liquid Glass + animasi lalu restart, sesi baru `WindowServer` kini aktif dengan compositor berat tersebut — dan **sekadar mengubah `reduceTransparency` di Accessibility tidak mematikan loop redraw 47–60 FPS dari Chrome + `WindowServer` maupun flag `CADisableBackdrops` tanpa logout/restart.**
2. **Chrome GPU/Renderer (`Aperitif`) Sedang Menarik `WindowServer` Redraw ~50 FPS Nonstop:**
   - Selama Chrome (`Aperitif` 322 ms/s + Renderer 136 ms/s) terus meminta frame ke `WindowServer` (47.17 deadlines/s), Intel HD 615 dan `WindowServer` tidak akan pernah turun — walaupun `reduceTransparency` dinyalakan atau dimatikan!
   - Ini sangat khas terjadi pada tab web berat (halaman chat AI streaming/animasi CSS, dashboard, YouTube VP9/AV1, atau ekstensi Chrome) yang memicu hardware compositor terus bekerja.
3. **Turbo Boost Aktif Kembali Pasca-Restart (`DisableTurboBoost.64bits.kext` Tidak Ter-Load):**
   - Saat lid terbuka, `DontDoze` tidak me-load `DisableTurboBoost.64bits.kext`. Setiap kali Chrome + `WindowServer` memicu spike, CPU bebas loncat sampai 2.5–3.0 GHz lalu cepat menyentuh thermal limit pada bodi fanless.

---

## 3. Evaluasi `DontDoze.app` & Kendala Disk SSD (`IOS3Xe`) Tidak Boleh Sleep

Pendekatan kamu membuat `DontDoze.app` + `sleep 0` + `disksleep 0` untuk mengatasi bug SSD NVMe/S3Xe MacBook10,1 yang hilang jika tertidur adalah **solusi yang tepat dan wajib dipertahankan**.

Hasil inspeksi `DontDoze.app`:
- Menggunakan `pmset -a disablesleep 1`, `caffeinate`, `DisableTurboBoost.64bits.kext` (`kextload`/`kextunload`), dan `SIGSTOP` (`FreezeAppsOnLidClose`) saat lid ditutup — arsitekturnya sudah benar.
- **2 hal penting agar benar-benar dingin saat lid ditutup (dan saat idle):**
  1. **Cek flag `caffeinate` pada `DontDoze`:** Saat ini `caffeinate` (PID 1216) menahan **`PreventUserIdleDisplaySleep` (`-d`)** bersamaan dengan `PreventSystemSleep` (`-s`) dan `PreventDiskIdle` (`-m`).
     - Untuk menjaga SSD tidak tidur, **cukup tahan `SystemSleep` + `DiskIdle` (`caffeinate -im` atau `-ims`) — JANGAN pakai `-d` (`PreventUserIdleDisplaySleep`)** supaya layar Retina 2304×1440 tetap bisa padam otomatis saat idle/ditinggal (hemat 3–5W panas!).
  2. **Pastikan saat lid ditutup `FreezeAppsOnLidClose` juga membekukan `Google Chrome Helper` (child processes), bukan hanya proses induk `Google Chrome`:** Jika hanya PID induk Chrome yang di-`SIGSTOP` sementara `Google Chrome Helper (Aperitif)` (322 ms/s) tetap berjalan, laptop akan tetap hangat meski lid tertutup!

---

## 4. Rekomendasi Langkah Cepat & Terukur (Pilih yang Ingin Dijalankan)

1. **Tes Isolasi 10 Detik (Tanpa Ubah Apa Pun):** Cek tab/proses `Google Chrome Helper (Aperitif)` mana yang memicu 322 ms/s & ukur `powermetrics` saat Chrome di-Quit sejenak — untuk memastikan langsung apakah `WindowServer` turun dari 39% ke <5% dan Package C-State naik dari 22% ke >75%.
2. **Pulihkan Flag Solarium/Liquid Glass & Reduce Motion Penuh + Logout/Restart:** Jika kamu ingin tetap menikmati tampilan bersih tanpa panas, kita terapkan kembali `SolariumForceFallback`, `SolariumNoBlurReducedFrost`, `CADisableBackdrops`, `reduceMotion=1` (dengan `reduceTransparency=0` agar menu bar tetap cantik transparan seperti rancangan skrip debloat kamu) — atau jika ingin **Liquid Glass tetap ON**, kita bisa fokus menekan penyebab sebenarnya (Chrome GPU/codec + `EPP 0xD0–0xE0` + opsi Disable Turbo Boost saat baterai/ringan).
3. **Opsional Tuning EFI Ringan:**
   - Bersihkan file sampah `._CPUFriend.kext` dan `RestrictEvents.kext.dSYM`.
   - Opsional: jika kamu ingin **Liquid Glass & animasi tetap ON** tapi mesin lebih adem tanpa mematikan Turbo Boost total, kita bisa tes menaikkan `CPUFriendDataProvider` `EPP` dari `0xB4` (180) ke **`0xD8` (216)** atau **`0xE8` (232)** (tetap di bawah `0xFF` agar tidak lemot, tapi jauh menahan lonjakan turbo).
4. **Cek & Optimasi `DontDoze`:** Pastikan `caffeinate` tidak menahan `-d` (display sleep) dan `FreezeAppsOnLidClose` membekukan seluruh *process tree* Chrome/WhatsApp saat lid ditutup.