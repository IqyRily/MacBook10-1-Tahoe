#!/usr/bin/env bash
# ==============================================================================
# MacBook10,1 (Retina 12-inch 2017) — macOS Tahoe Modular Feature Manager
# ==============================================================================
# Kontrol ON / OFF / RESTORE secara individual untuk seluruh fitur debloat,
# TahoeBezel, Liquid Glass ("Solarium"), animasi UI, Spotlight, & sistem.
#
# Kompatibel penuh dengan Bash 3.2 bawaan macOS.
#
# Cara Pakai:
#   Interactive Menu : sudo bash tahoe_feature_manager.sh
#   Cek Status       : sudo bash tahoe_feature_manager.sh status
#   Daftar Fitur     : bash tahoe_feature_manager.sh list
#   Matikan Fitur    : sudo bash tahoe_feature_manager.sh disable <id_fitur>
#   Aktifkan/Restore : sudo bash tahoe_feature_manager.sh enable <id_fitur>
#   Liquid Glass     : sudo bash tahoe_feature_manager.sh liquid_glass on|light|off
#   TahoeBezel       : sudo bash tahoe_feature_manager.sh bezel on|off|notch-on|notch-off|corners-all|corners-top|install|uninstall|reset
#   Preset Cepat     : sudo bash tahoe_feature_manager.sh preset safe|balanced|aggressive
#   Restore Total    : sudo bash tahoe_feature_manager.sh restore-all
# ==============================================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_USER="${SUDO_USER:-$(stat -f '%Su' /dev/console 2>/dev/null || id -un)}"
if [[ -z "${TARGET_USER}" || "${TARGET_USER}" == "root" ]]; then
  TARGET_USER="$(stat -f '%Su' /dev/console 2>/dev/null || echo "")"
fi
if [[ -z "${TARGET_USER}" || "${TARGET_USER}" == "root" ]]; then
  echo "[ERROR] Tidak dapat mendeteksi user GUI macOS. Jalankan dari Terminal user biasa."
  exit 1
fi
TARGET_UID="$(id -u "${TARGET_USER}")"
USER_HOME="$(dscl . -read "/Users/${TARGET_USER}" NFSHomeDirectory 2>/dev/null | awk '{print $2}')"
[[ -z "${USER_HOME}" ]] && USER_HOME="/Users/${TARGET_USER}"

# Warna ANSI (otomatis nonaktif jika bukan terminal interaktif)
if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_RED=$'\033[31m'
  C_CYAN=$'\033[36m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_CYAN=""
fi

# Cache status launchctl print-disabled agar pembacaan status instan (<0.1s)
GUI_DISABLED_CACHE=""
SYS_DISABLED_CACHE=""
SPOTLIGHT_STATUS_CACHE=""

# ------------------------------------------------------------------------------
# HELPER UMUM
# ------------------------------------------------------------------------------
require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo "${C_RED}[ERROR] Perintah ini membutuhkan hak akses root (sudo):${C_RESET}"
    echo "  sudo bash \"$0\" $*"
    exit 1
  fi
}

run_u() {
  if [[ "${EUID}" -eq 0 ]]; then
    sudo -u "${TARGET_USER}" "$@"
  else
    "$@"
  fi
}

to_lower() {
  echo "$1" | tr '[:upper:]' '[:lower:]'
}

refresh_status_cache() {
  GUI_DISABLED_CACHE="$(launchctl print-disabled "gui/${TARGET_UID}" 2>/dev/null || true)"
  SYS_DISABLED_CACHE="$(launchctl print-disabled system 2>/dev/null || true)"
  SPOTLIGHT_STATUS_CACHE="$(mdutil -s / 2>/dev/null || true)"
}

is_gui_disabled() {
  local pat_d="\"$1\" => disabled"
  local pat_t="\"$1\" => true"
  case "${GUI_DISABLED_CACHE}" in
    *"${pat_d}"*|*"${pat_t}"*) return 0 ;;
    *) return 1 ;;
  esac
}

is_sys_disabled() {
  local pat_d="\"$1\" => disabled"
  local pat_t="\"$1\" => true"
  case "${SYS_DISABLED_CACHE}" in
    *"${pat_d}"*|*"${pat_t}"*) return 0 ;;
    *) return 1 ;;
  esac
}

disable_gui_list() {
  local svc
  for svc in "$@"; do
    launchctl disable "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
    launchctl bootout "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
  done
}

enable_gui_list() {
  local svc plist
  for svc in "$@"; do
    launchctl enable "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
    for plist in \
      "/System/Library/LaunchAgents/${svc}.plist" \
      "/Library/LaunchAgents/${svc}.plist" \
      "${USER_HOME}/Library/LaunchAgents/${svc}.plist"; do
      if [[ -f "${plist}" ]]; then
        launchctl bootstrap "gui/${TARGET_UID}" "${plist}" 2>/dev/null || true
        break
      fi
    done
  done
}

disable_sys_list() {
  local svc
  for svc in "$@"; do
    launchctl disable "system/${svc}" 2>/dev/null || true
    launchctl bootout "system/${svc}" 2>/dev/null || true
  done
}

enable_sys_list() {
  local svc plist
  for svc in "$@"; do
    launchctl enable "system/${svc}" 2>/dev/null || true
    for plist in \
      "/System/Library/LaunchDaemons/${svc}.plist" \
      "/Library/LaunchDaemons/${svc}.plist"; do
      if [[ -f "${plist}" ]]; then
        launchctl bootstrap system "${plist}" 2>/dev/null || true
        break
      fi
    done
  done
}

ensure_keep_alive() {
  local svc
  for svc in \
    com.apple.SafariBookmarksSyncAgent \
    com.apple.Safari.PasswordBreachAgent \
    com.apple.SafariLaunchAgent \
    com.apple.replayd; do
    launchctl enable "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
    if [[ -f "/System/Library/LaunchAgents/${svc}.plist" ]]; then
      launchctl bootstrap "gui/${TARGET_UID}" "/System/Library/LaunchAgents/${svc}.plist" 2>/dev/null || true
    fi
  done
}

check_daemons_state() {
  local total=0 disabled=0 mode="gui" item
  for item in "$@"; do
    if [[ "${item}" == "--sys" ]]; then
      mode="sys"
      continue
    elif [[ "${item}" == "--gui" ]]; then
      mode="gui"
      continue
    fi
    total=$((total + 1))
    if [[ "${mode}" == "gui" ]]; then
      is_gui_disabled "${item}" && disabled=$((disabled + 1))
    else
      is_sys_disabled "${item}" && disabled=$((disabled + 1))
    fi
  done
  if [[ "${disabled}" -eq 0 ]]; then
    echo "ON"
  elif [[ "${disabled}" -eq "${total}" ]]; then
    echo "OFF"
  else
    echo "PARTIAL:${disabled}/${total}"
  fi
}

# ------------------------------------------------------------------------------
# DEFINISI LAYANAN PER MODUL (100% LENGKAP: 116 USER + 66 ROOT = 182 DAEMON)
# ------------------------------------------------------------------------------
get_module_gui_services() {
  case "$1" in
    apple_ai)
      echo com.apple.intelligenceplatformd com.apple.intelligencecontextd com.apple.intelligenceflowd \
           com.apple.intelligencetasksd com.apple.generativeexperiencesd com.apple.callintelligenced \
           com.apple.ModelCatalogAgent com.apple.mlhostd ;;
    unsupported_hw)
      echo com.apple.SafeEjectGPUAgent com.apple.mobilerepaird com.apple.financed \
           com.apple.liveactivitiesd com.apple.replicatord com.apple.appplaceholdersyncd ;;
    telemetry)
      echo com.apple.triald com.apple.analyticsagent com.apple.feedbackd com.apple.diagnostics_agent \
           com.apple.diagnosticextensionsd com.apple.DiagnosticsReporter com.apple.diagnosticspushd \
           com.apple.geoanalyticsd com.apple.inputanalyticsd com.apple.UsageTrackingAgent \
           com.apple.metrickitd com.apple.betaenrollmentagent com.apple.betaenrollmentd \
           com.apple.appleseed.seedusaged.postinstall com.apple.spindump_agent com.apple.ReportCrash \
           com.apple.ap.adprivacyd com.apple.ap.promotedcontentd com.apple.amsengagementd \
           com.apple.ndoagent com.apple.milod com.apple.intelligentroutingd com.apple.FeatureAccessAgent \
           com.apple.MENotificationService com.apple.MTLAssetUpgraderD com.apple.jetpackassetd \
           com.apple.frauddefensed com.apple.webprivacyd ;;
    enterprise_mdm)
      echo com.apple.AppSSOAgent com.apple.dmd ;;
    proactive_duet)
      echo com.apple.duetexpertd com.apple.BiomeAgent com.apple.biomesyncd \
           com.apple.knowledgeconstructiond com.apple.knowledge-agent com.apple.proactived \
           com.apple.proactiveeventtrackerd com.apple.suggestd com.apple.contextstored \
           com.apple.ContextStoreAgent com.apple.spotlightknowledged \
           com.apple.spotlightknowledged.importer com.apple.spotlightknowledged.updater \
           com.apple.parsecd com.apple.parsec-fbf com.apple.routined ;;
    thirdparty_updaters)
      echo com.microsoft.update.agent com.microsoft.OneDriveStandaloneUpdater com.microsoft.SyncReporter \
           com.google.GoogleUpdater.wake com.google.keystone.agent com.google.keystone.xpcservice ;;
    siri_dictation)
      echo com.apple.siriinferenced com.apple.siriactionsd com.apple.siriknowledged com.apple.sirittsd \
           com.apple.SiriTTSTrainingAgent com.apple.Siri.agent com.apple.assistant_cdmd \
           com.apple.assistant_service com.apple.assistantd com.apple.AddressBook.AssistantService \
           com.apple.voicebankingd com.apple.corespeechd ;;
    home_widgets)
      echo com.apple.homed com.apple.homeeventsd com.apple.tipsd com.apple.newsd \
           com.apple.weatherd com.apple.Maps.mapssyncd ;;
    game_center)
      echo com.apple.GameController.gamecontrolleragentd com.apple.GameController.gamecontrollerd \
           com.apple.GamePolicyAgent com.apple.GameOverlayUI com.apple.gamed com.apple.gamesaved ;;
    screentime_family)
      echo com.apple.ScreenTimeAgent com.apple.ManagedSettingsAgent com.apple.lockoutagent \
           com.apple.studentd com.apple.FamilyControlsAgent com.apple.familycontrols.useragent \
           com.apple.familynotificationd com.apple.familycircled com.apple.askpermissiond ;;
    social_focus)
      echo com.apple.StatusKitAgent com.apple.sociallayerd com.apple.communicationtrustd \
           com.apple.transparencyd ;;
    accessory_fw)
      echo com.apple.accessibility.heard com.apple.accessibility.axassetsd com.apple.helpd \
           com.apple.lockdownmoded ;;
    phone_continuity)
      echo com.apple.CommCenter com.apple.telephonyutilities.callservicesd \
           com.apple.cmio.ContinuityCaptureAgent ;;
    photos_ml)
      echo com.apple.photoanalysisd com.apple.mediaanalysisd ;;
    findmy_network)
      echo com.apple.icloud.searchpartyuseragent ;;
    app_intents)
      echo com.apple.linkd com.apple.synapse.contentlinkingd ;;
    macos_autoupdate)
      echo com.apple.SoftwareUpdateNotificationManager ;;
    *)
      echo "" ;;
  esac
}

get_module_sys_services() {
  case "$1" in
    apple_ai)
      echo com.apple.modelcatalogd com.apple.modelmanagerd com.apple.eligibilityd ;;
    unsupported_hw)
      echo com.apple.aned com.apple.aneuserd com.apple.biometrickitd com.apple.nearbyd \
           com.apple.timesync.audioclocksyncd com.apple.DumpPanic.Accessory ;;
    telemetry)
      echo com.apple.triald.system com.apple.spindump com.apple.tailspind \
           com.apple.metadata.mds.spindump com.apple.sysdiagnose com.apple.sysdiagnose_helper \
           com.apple.sysdiagnose.darwinos com.apple.SubmitDiagInfo com.apple.CrashReporterSupportHelper \
           com.apple.ReportCrash.Root com.apple.osanalytics.osanalyticshelper com.apple.analyticsd \
           com.apple.awdd com.apple.audioanalyticsd com.apple.ecosystemanalyticsd \
           com.apple.wifianalyticsd com.apple.wifivelocityd com.apple.diagnosticd \
           com.apple.diagnosticservicesd com.apple.diagnosticextensions.osx.spotlight.helper \
           com.apple.diagnosticextensions.osx.timemachine.helper com.apple.symptomsd-diag \
           com.apple.InstallerDiagnostics.installerdiagd \
           com.apple.InstallerDiagnostics.installerdiagwatcher ;;
    enterprise_mdm)
      echo com.apple.remotemanagementd com.apple.mdmclient.daemon \
           com.apple.mdmclient.daemon.runatboot com.apple.AppSSODaemon com.apple.AppSSOAgent.login \
           com.apple.AssetCache.builtin com.apple.AssetCacheLocatorService \
           com.apple.AssetCacheManagerService com.apple.AssetCacheTetheratorService ;;
    proactive_duet)
      echo com.apple.biomed com.apple.contextstored com.apple.coreduetd com.apple.duetexpertd ;;
    thirdparty_updaters)
      echo com.dortania.opencore-legacy-patcher.os-caching \
           com.microsoft.OneDriveStandaloneUpdaterDaemon com.microsoft.OneDriveUpdaterDaemon \
           com.microsoft.autoupdate.helper com.microsoft.teams.TeamsUpdaterDaemon ;;
    game_center)
      echo com.apple.GameController.gamecontrollerd com.apple.gamepolicyd ;;
    accessory_fw)
      echo com.apple.uarpd com.apple.uarpassetmanagerd com.apple.uarphidd com.apple.accessoryupdaterd ;;
    timemachine)
      echo com.apple.backupd com.apple.backupd-helper ;;
    battery_history)
      echo com.apple.PerfPowerServices com.apple.PerfPowerServicesExtended com.apple.perfpowermetricd \
           com.apple.systemstats.microstackshot_periodic com.apple.systemstats.analysis \
           com.apple.systemstats.daily ;;
    findmy_network)
      echo com.apple.findmy.findmybeaconingd ;;
    *)
      echo "" ;;
  esac
}

# Daftar seluruh 25 fitur terurut per kategori risiko
ALL_FEATURES=(
  apple_ai
  unsupported_hw
  telemetry
  enterprise_mdm
  proactive_duet
  thirdparty_updaters
  siri_dictation
  home_widgets
  game_center
  screentime_family
  social_focus
  accessory_fw
  spotlight_index
  timemachine
  phone_continuity
  photos_ml
  battery_history
  findmy_network
  app_intents
  macos_autoupdate
  bezel
  liquid_glass
  ui_animations
  low_power_mode
  activity_monitor_fast
)

SAFE_DAEMON_FEATURES=(apple_ai unsupported_hw telemetry enterprise_mdm proactive_duet thirdparty_updaters)
MODERATE_DAEMON_FEATURES=(siri_dictation home_widgets game_center screentime_family social_focus accessory_fw)
RISKY_DAEMON_FEATURES=(spotlight_index timemachine phone_continuity photos_ml battery_history findmy_network app_intents macos_autoupdate)

get_feature_risk() {
  case "$1" in
    apple_ai|unsupported_hw|telemetry|enterprise_mdm|proactive_duet|thirdparty_updaters) echo "AMAN" ;;
    siri_dictation|home_widgets|game_center|screentime_family|social_focus|accessory_fw) echo "SEDANG" ;;
    spotlight_index|timemachine|phone_continuity|photos_ml|battery_history|findmy_network|app_intents|macos_autoupdate) echo "RISKY" ;;
    bezel|liquid_glass|ui_animations|low_power_mode|activity_monitor_fast) echo "UI/SYS" ;;
    *) echo "LAIN" ;;
  esac
}

get_feature_title() {
  case "$1" in
    apple_ai)              echo "Apple Intelligence & On-Device ML" ;;
    unsupported_hw)        echo "Hardware Tak Ada (ANE/TouchID/T2/U1/eGPU)" ;;
    telemetry)             echo "Telemetry, Analytics, Ads & Spindump" ;;
    enterprise_mdm)        echo "Enterprise MDM, SSO & Content Caching" ;;
    proactive_duet)        echo "CoreDuet, Biome & Saran Proaktif" ;;
    thirdparty_updaters)   echo "Auto-Updater Chrome/Microsoft & OCLP Cache" ;;
    siri_dictation)        echo "Siri, Voice & Dictation" ;;
    home_widgets)          echo "HomeKit, Weather, News, Tips & Maps Sync" ;;
    game_center)           echo "Game Center, Game Mode & Controller" ;;
    screentime_family)     echo "Screen Time, Family Sharing & Classroom" ;;
    social_focus)          echo "Focus Status Sharing & Shared with You" ;;
    accessory_fw)          echo "Firmware Aksesori, Help, Hearing & Lockdown" ;;
    spotlight_index)       echo "Spotlight Disk Indexing (Cari File/PDF)" ;;
    timemachine)           echo "Time Machine Backup & Local Snapshots" ;;
    phone_continuity)      echo "Phone Calls Relay & Continuity Camera" ;;
    photos_ml)             echo "Photos ML (Wajah, Live Text, Memories)" ;;
    battery_history)       echo "Battery Usage History & Powerlog" ;;
    findmy_network)        echo "Find My Network (AirTag & Offline Track)" ;;
    app_intents)           echo "App Intents & Shortcuts Lintas Aplikasi" ;;
    macos_autoupdate)      echo "macOS Auto Software Update (OCLP: OFF!)" ;;
    bezel)                 echo "TahoeBezel (Sudut Membulat + Notch)" ;;
    liquid_glass)          echo "Liquid Glass / Solarium (on|light|off)" ;;
    ui_animations)         echo "Animasi UI & Reduce Motion" ;;
    low_power_mode)        echo "macOS Low Power Mode (CPUFriend: OFF!)" ;;
    activity_monitor_fast) echo "Activity Monitor Refresh Cepat (1-2s vs 5s)" ;;
    *) echo "$1" ;;
  esac
}

get_feature_impact() {
  case "$1" in
    apple_ai)              echo "AMAN: Intel MacBook10,1 tidak mendukung Apple Intelligence. Mematikannya hemat CPU/RAM tanpa dampak harian." ;;
    unsupported_hw)        echo "AMAN: ANE, Touch ID, T2, U1, Thunderbolt eGPU, iPhone Mirroring tidak ada di MacBook 12\" 2017." ;;
    telemetry)             echo "AMAN: Mematikan diagnostik Apple, iklan, A/B testing, & spindump (sering bikin lag). Pop-up crash dialog juga dimatikan." ;;
    enterprise_mdm)        echo "AMAN: Khusus perangkat kantor/sekolah (MDM/Kerberos/Content Caching). Tidak berdampak pada Mac pribadi." ;;
    proactive_duet)        echo "AMAN: Mematikan saran proaktif Spotlight/Siri, Biome sync, & Significant Locations. Penghematan CPU idle sangat besar." ;;
    thirdparty_updaters)   echo "AMAN: Mematikan updater background Chrome/Microsoft/OneDrive/Teams & OCLP cache. Update tetap bisa dilakukan manual." ;;
    siri_dictation)        echo "SEDANG: Jika OFF -> Siri, Dictation (dikte suara), dan Voice Banking tidak aktif." ;;
    home_widgets)          echo "SEDANG: Jika OFF -> Kontrol HomeKit, daemon Weather/News/Tips, & sync bookmark Apple Maps tidak aktif." ;;
    game_center)           echo "SEDANG: Jika OFF -> Login Game Center, cloud save Game Center, Game Mode overlay, & daemon controller mati." ;;
    screentime_family)     echo "SEDANG: Jika OFF -> Durasi Layar (Screen Time), Parental Controls, Ask to Buy, & Apple Classroom mati." ;;
    social_focus)          echo "SEDANG: Jika OFF -> Berbagi status Focus di Messages & seksi 'Shared with You' di Safari/Photos/Music mati." ;;
    accessory_fw)          echo "SEDANG: Jika OFF -> Update firmware otomatis AirPods/aksesori Apple, Help Viewer, Hearing MFi, & Lockdown Mode mati." ;;
    spotlight_index)       echo "RISKY: Jika OFF -> Spotlight HANYA mencari NAMA APLIKASI. Pencarian file/PDF/dokumen di Spotlight & index Finder berhenti." ;;
    timemachine)           echo "RISKY: Jika OFF -> Backup otomatis Time Machine & local snapshots mati total." ;;
    phone_continuity)      echo "RISKY: Jika OFF -> Tidak bisa angkat/buat panggilan telepon iPhone di Mac & Continuity Camera (webcam iPhone) mati." ;;
    photos_ml)             echo "RISKY: Jika OFF -> Scan wajah otomatis (People/Pets), Live Text/objek, & Memories di Photos berhenti (iCloud Photos tetap jalan)." ;;
    battery_history)       echo "RISKY: Jika OFF -> Grafik Battery Usage History di System Settings -> Battery bisa kosong (hemat write SSD & CPU besar)." ;;
    findmy_network)        echo "RISKY: Jika OFF -> Pelacakan AirTag / Find My Items & sinyal lokasi offline (Find My Network) tidak aktif." ;;
    app_intents)           echo "RISKY: Jika OFF -> Beberapa automasi Shortcuts lintas aplikasi modern (App Intents) tidak berjalan." ;;
    macos_autoupdate)      echo "RISKY/OCLP: Jika OFF -> Update macOS tidak auto-download/auto-install (SANGAT DISARANKAN OFF di Mac OCLP; cek manual tetap bisa)." ;;
    bezel)                 echo "UI/BEZEL: Kontrol TahoeBezel (on/off/notch-on/notch-off/corners-all/corners-top/install/uninstall/reset). 0.0% CPU idle." ;;
    liquid_glass)          echo "UI/SOLARIUM: on = Full Tahoe | light = Balanced (jam & Dock tetap jernih, hemat GPU) | off = Flat max-cooling (jam/Dock solid)." ;;
    ui_animations)         echo "UI: Jika OFF -> Reduce Motion aktif & animasi Window/Resize/Dock/Finder menjadi instan (jauh lebih responsif & dingin)." ;;
    low_power_mode)        echo "SISTEM: Disarankan OFF karena CPUFriend sudah mengatur 400MHz-3.0GHz tanpa mencekik performa CPU." ;;
    activity_monitor_fast) echo "SISTEM: ON = refresh default cepat | OFF = refresh tiap 5 detik (hemat CPU saat memantau Activity Monitor)." ;;
    *) echo "-" ;;
  esac
}

# ------------------------------------------------------------------------------
# DETEKSI STATUS REAL-TIME PER FITUR
# ------------------------------------------------------------------------------
get_feature_status_raw() {
  local feat="$1"
  case "${feat}" in
    spotlight_index)
      local sp_items=""
      sp_items="$(run_u defaults read com.apple.Spotlight orderedItems 2>/dev/null || true)"
      if echo "${SPOTLIGHT_STATUS_CACHE}" | grep -qi "Indexing disabled"; then
        echo "OFF (Apps-Only)"
      elif echo "${sp_items}" | grep -Fq "DOCUMENTS" && echo "${sp_items}" | grep -Eq "enabled[[:space:]]*=[[:space:]]*0"; then
        echo "PARTIAL (Apps)"
      else
        echo "ON (Full)"
      fi
      ;;
    bezel)
      local app_exists=0 plist_exists=0 running=0 enabled_pref="1" notch_pref="1"
      [[ -d "/Applications/TahoeBezel.app" ]] && app_exists=1
      [[ -f "/Library/LaunchAgents/com.rizki.TahoeBezel.plist" ]] && plist_exists=1
      pgrep -x TahoeBezel >/dev/null 2>&1 && running=1
      enabled_pref="$(run_u defaults read com.rizki.TahoeBezel enabled 2>/dev/null || echo "1")"
      notch_pref="$(run_u defaults read com.rizki.TahoeBezel showNotch 2>/dev/null || echo "1")"
      if [[ "${app_exists}" -eq 0 && "${plist_exists}" -eq 0 ]]; then
        echo "UNINSTALLED"
      elif [[ "${running}" -eq 1 && "${enabled_pref}" != "0" ]]; then
        if [[ "${notch_pref}" == "0" ]]; then
          echo "ON (No-Notch)"
        else
          echo "ON (Notch)"
        fi
      else
        echo "OFF"
      fi
      ;;
    liquid_glass)
      local fallback backdrop outer
      fallback="$(run_u defaults read NSGlobalDomain SolariumForceFallback 2>/dev/null || echo "")"
      backdrop="$(run_u defaults read NSGlobalDomain CADisableBackdrops 2>/dev/null || echo "")"
      outer="$(run_u defaults read NSGlobalDomain SolariumDisableOuterRefraction 2>/dev/null || echo "")"
      if [[ "${fallback}" == "1" || "${backdrop}" == "1" ]]; then
        echo "OFF (Flat)"
      elif [[ "${outer}" == "1" ]]; then
        echo "LIGHT"
      else
        echo "ON (Full)"
      fi
      ;;
    ui_animations)
      local rm win
      rm="$(run_u defaults read com.apple.universalaccess reduceMotion 2>/dev/null || echo "0")"
      win="$(run_u defaults read NSGlobalDomain NSAutomaticWindowAnimationsEnabled 2>/dev/null || echo "1")"
      if [[ "${rm}" == "1" || "${win}" == "0" ]]; then
        echo "OFF (Instan)"
      else
        echo "ON (Normal)"
      fi
      ;;
    low_power_mode)
      local lpm
      lpm="$(pmset -g 2>/dev/null | awk '/lowpowermode/{print $2; exit}')"
      if [[ "${lpm}" == "1" ]]; then
        echo "ON"
      else
        echo "OFF"
      fi
      ;;
    activity_monitor_fast)
      local period
      period="$(run_u defaults read com.apple.ActivityMonitor UpdatePeriod 2>/dev/null || echo "")"
      if [[ "${period}" == "5" ]]; then
        echo "OFF (5 detik)"
      else
        echo "ON (Default)"
      fi
      ;;
    macos_autoupdate)
      local dl inst notif_off=0
      dl="$(run_u defaults read com.apple.SoftwareUpdate AutomaticDownload 2>/dev/null || echo "1")"
      inst="$(run_u defaults read com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates 2>/dev/null || echo "1")"
      is_gui_disabled "com.apple.SoftwareUpdateNotificationManager" && notif_off=1
      if [[ "${dl}" == "0" && "${inst}" == "0" && "${notif_off}" -eq 1 ]]; then
        echo "OFF"
      elif [[ "${dl}" == "0" || "${inst}" == "0" || "${notif_off}" -eq 1 ]]; then
        echo "PARTIAL"
      else
        echo "ON"
      fi
      ;;
    *)
      local gui_svcs sys_svcs
      gui_svcs="$(get_module_gui_services "${feat}")"
      sys_svcs="$(get_module_sys_services "${feat}")"
      if [[ -n "${gui_svcs}" && -n "${sys_svcs}" ]]; then
        check_daemons_state --gui ${gui_svcs} --sys ${sys_svcs}
      elif [[ -n "${gui_svcs}" ]]; then
        check_daemons_state --gui ${gui_svcs}
      elif [[ -n "${sys_svcs}" ]]; then
        check_daemons_state --sys ${sys_svcs}
      else
        echo "UNKNOWN"
      fi
      ;;
  esac
}

format_status_badge() {
  local st="$1"
  case "${st}" in
    ON*)          printf "%s[%-15s]%s" "${C_GREEN}" "${st}" "${C_RESET}" ;;
    LIGHT*)       printf "%s[%-15s]%s" "${C_CYAN}" "${st}" "${C_RESET}" ;;
    PARTIAL*)     printf "%s[%-15s]%s" "${C_YELLOW}" "${st}" "${C_RESET}" ;;
    UNINSTALLED)  printf "%s[%-15s]%s" "${C_DIM}" "BELUM TERPASANG" "${C_RESET}" ;;
    OFF*)         printf "%s[%-15s]%s" "${C_RED}" "${st}" "${C_RESET}" ;;
    *)            printf "[%-15s]" "${st}" ;;
  esac
}

format_risk_badge() {
  local rk="$1"
  case "${rk}" in
    AMAN)   printf "%s[AMAN  ]%s" "${C_GREEN}" "${C_RESET}" ;;
    SEDANG) printf "%s[SEDANG]%s" "${C_YELLOW}" "${C_RESET}" ;;
    RISKY)  printf "%s[RISKY ]%s" "${C_RED}" "${C_RESET}" ;;
    UI/SYS) printf "%s[UI/SYS]%s" "${C_CYAN}" "${C_RESET}" ;;
    *)      printf "[%-6s]" "${rk}" ;;
  esac
}

# ------------------------------------------------------------------------------
# AKSI KHUSUS: LIQUID GLASS, UI ANIMATIONS, SPOTLIGHT, BEZEL
# ------------------------------------------------------------------------------
clear_all_glass_overrides() {
  local key
  for key in \
    NSGlassMaterialDisabled \
    NSGlassDiffusionSetting \
    com.apple.SwiftUI.DisableSolarium \
    SolariumForceFallback \
    SolariumDisableOuterRefraction \
    SolariumEnableDockExteriorEffects \
    SolariumEnableHomeScreenExteriorEffects \
    SolariumDisableFocusForegroundEffects \
    SolariumNoBlurReducedFrost \
    CADisableBackdrops; do
    run_u defaults delete NSGlobalDomain "${key}" 2>/dev/null || true
  done
  run_u defaults delete com.apple.finder com.apple.SwiftUI.DisableSolarium 2>/dev/null || true
}

ensure_no_black_menubar() {
  run_u defaults write com.apple.universalaccess reduceTransparency -bool false
  run_u python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
}

refresh_ui_shell() {
  run_u killall cfprefsd 2>/dev/null || true
  sleep 0.4
  run_u killall Dock SystemUIServer ControlCenter Finder 2>/dev/null || true
}

set_liquid_glass() {
  local mode
  mode="$(to_lower "$1")"
  case "${mode}" in
    on|enable|full|restore)
      clear_all_glass_overrides
      ensure_no_black_menubar
      refresh_ui_shell
      echo "${C_GREEN}[OK] Liquid Glass = ON (FULL bawaan Tahoe).${C_RESET}"
      ;;
    light|balanced)
      clear_all_glass_overrides
      ensure_no_black_menubar
      run_u defaults write NSGlobalDomain SolariumDisableOuterRefraction -bool true
      run_u defaults write NSGlobalDomain SolariumEnableDockExteriorEffects -bool false
      run_u defaults write NSGlobalDomain SolariumEnableHomeScreenExteriorEffects -bool false
      run_u defaults write NSGlobalDomain SolariumDisableFocusForegroundEffects -bool true
      refresh_ui_shell
      echo "${C_CYAN}[OK] Liquid Glass = LIGHT (Balanced: jam & Dock tetap jernih, refraction berat mati).${C_RESET}"
      ;;
    off|disable|flat)
      ensure_no_black_menubar
      run_u defaults write NSGlobalDomain NSGlassMaterialDisabled -bool true
      run_u defaults write NSGlobalDomain NSGlassDiffusionSetting -int 1
      run_u defaults write NSGlobalDomain SolariumForceFallback -bool true
      run_u defaults write NSGlobalDomain SolariumDisableOuterRefraction -bool true
      run_u defaults write NSGlobalDomain SolariumEnableDockExteriorEffects -bool false
      run_u defaults write NSGlobalDomain SolariumEnableHomeScreenExteriorEffects -bool false
      run_u defaults write NSGlobalDomain SolariumDisableFocusForegroundEffects -bool true
      run_u defaults write NSGlobalDomain SolariumNoBlurReducedFrost -bool true
      run_u defaults write NSGlobalDomain CADisableBackdrops -bool true
      run_u defaults write NSGlobalDomain com.apple.SwiftUI.DisableSolarium -bool true
      run_u defaults write com.apple.finder com.apple.SwiftUI.DisableSolarium -bool true
      refresh_ui_shell
      echo "${C_YELLOW}[OK] Liquid Glass = OFF (Flat / Max Cooling). Restart 1x agar penuh.${C_RESET}"
      ;;
    *)
      echo "[ERROR] Mode liquid_glass harus: on | light | off"
      return 1
      ;;
  esac
}

set_ui_animations() {
  local mode
  mode="$(to_lower "$1")"
  case "${mode}" in
    on|enable|restore)
      run_u defaults write com.apple.universalaccess reduceMotion -bool false
      run_u defaults delete NSGlobalDomain NSAutomaticWindowAnimationsEnabled 2>/dev/null || true
      run_u defaults delete NSGlobalDomain NSWindowResizeTime 2>/dev/null || true
      run_u defaults delete NSGlobalDomain QLPanelAnimationDuration 2>/dev/null || true
      run_u defaults delete com.apple.dock launchanim 2>/dev/null || true
      run_u defaults delete com.apple.dock expose-animation-duration 2>/dev/null || true
      run_u defaults delete com.apple.dock autohide-time-modifier 2>/dev/null || true
      run_u defaults delete com.apple.dock autohide-delay 2>/dev/null || true
      run_u defaults delete com.apple.finder DisableAllAnimations 2>/dev/null || true
      refresh_ui_shell
      echo "${C_GREEN}[OK] Animasi UI = ON (Normal bawaan macOS).${C_RESET}"
      ;;
    off|disable)
      run_u defaults write com.apple.universalaccess reduceMotion -bool true
      run_u defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
      run_u defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
      run_u defaults write NSGlobalDomain QLPanelAnimationDuration -float 0
      run_u defaults write com.apple.dock launchanim -bool false
      run_u defaults write com.apple.dock expose-animation-duration -float 0.1
      run_u defaults write com.apple.dock autohide-time-modifier -float 0.12
      run_u defaults write com.apple.dock autohide-delay -float 0
      run_u defaults write com.apple.finder DisableAllAnimations -bool true
      refresh_ui_shell
      echo "${C_YELLOW}[OK] Animasi UI = OFF (Reduce Motion + animasi instan).${C_RESET}"
      ;;
    *)
      echo "[ERROR] Mode ui_animations harus: on | off"
      return 1
      ;;
  esac
}

set_spotlight_index() {
  local mode
  mode="$(to_lower "$1")"
  case "${mode}" in
    on|enable|restore)
      mdutil -a -i on >/dev/null 2>&1 || true
      run_u defaults delete com.apple.Spotlight orderedItems 2>/dev/null || true
      run_u killall Spotlight 2>/dev/null || true
      echo "${C_GREEN}[OK] Spotlight Disk Indexing = ON (Full file/dokumen/PDF + Aplikasi).${C_RESET}"
      ;;
    off|disable)
      mdutil -a -i off >/dev/null 2>&1 || true
      run_u defaults write com.apple.Spotlight orderedItems -array \
        '{"enabled" = 1; "name" = "APPLICATIONS";}' \
        '{"enabled" = 0; "name" = "MENU_SPOTLIGHT_SUGGESTIONS";}' \
        '{"enabled" = 0; "name" = "SYSTEM_PREFS";}' \
        '{"enabled" = 0; "name" = "DOCUMENTS";}' \
        '{"enabled" = 0; "name" = "DIRECTORIES";}' \
        '{"enabled" = 0; "name" = "MESSAGES";}' \
        '{"enabled" = 0; "name" = "IMAGES";}' \
        '{"enabled" = 0; "name" = "PDF";}' \
        '{"enabled" = 0; "name" = "MENU_OTHER";}'
      run_u killall Spotlight 2>/dev/null || true
      echo "${C_YELLOW}[OK] Spotlight Disk Indexing = OFF (Apps-Only).${C_RESET}"
      ;;
    *)
      echo "[ERROR] Mode spotlight_index harus: on | off"
      return 1
      ;;
  esac
}

find_bezel_app_source() {
  local cand
  for cand in \
    "${SCRIPT_DIR}/../apps/TahoeBezel.app" \
    "${SCRIPT_DIR}/../GitHub-Release/apps/TahoeBezel.app" \
    "${SCRIPT_DIR}/../Archive/MacBook10,1-Tahoe-Kit/TahoeBezel.app" \
    "${SCRIPT_DIR}/GitHub-Release/apps/TahoeBezel.app" \
    "${SCRIPT_DIR}/apps/TahoeBezel.app" \
    "${SCRIPT_DIR}/Archive/MacBook10,1-Tahoe-Kit/TahoeBezel.app"; do
    if [[ -d "${cand}" ]]; then
      echo "${cand}"
      return 0
    fi
  done
  return 1
}

write_bezel_launchagent() {
  cat << 'PLIST' > /Library/LaunchAgents/com.rizki.TahoeBezel.plist
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.rizki.TahoeBezel</string>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>LimitLoadToSessionType</key>
    <array>
        <string>Aqua</string>
        <string>LoginWindow</string>
    </array>
    <key>ProgramArguments</key>
    <array>
        <string>/Applications/TahoeBezel.app/Contents/MacOS/TahoeBezel</string>
    </array>
    <key>KeepAlive</key>
    <dict>
        <key>PathState</key>
        <dict>
            <key>/Applications/TahoeBezel.app</key>
            <true/>
        </dict>
    </dict>
    <key>ThrottleInterval</key>
    <integer>1</integer>
</dict>
</plist>
PLIST
  chown root:wheel /Library/LaunchAgents/com.rizki.TahoeBezel.plist
  chmod 644 /Library/LaunchAgents/com.rizki.TahoeBezel.plist
}

reload_bezel_live() {
  killall -USR1 TahoeBezel 2>/dev/null || true
}

set_bezel() {
  local action
  action="$(to_lower "${1:-on}")"
  local plist="/Library/LaunchAgents/com.rizki.TahoeBezel.plist"

  case "${action}" in
    install)
      local src
      if ! src="$(find_bezel_app_source)"; then
        echo "${C_RED}[ERROR] TahoeBezel.app tidak ditemukan di folder proyek.${C_RESET}"
        return 1
      fi
      launchctl bootout "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      killall TahoeBezel 2>/dev/null || true
      rm -rf /Applications/TahoeBezel.app
      cp -R "${src}" /Applications/
      chown -R root:wheel /Applications/TahoeBezel.app
      write_bezel_launchagent
      run_u defaults write com.rizki.TahoeBezel enabled -bool true
      launchctl enable "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      launchctl bootstrap "gui/${TARGET_UID}" "${plist}" 2>/dev/null || true
      echo "${C_GREEN}[OK] TahoeBezel berhasil dipasang & diaktifkan (XPC Event Interactive).${C_RESET}"
      ;;
    on|enable|restore)
      if [[ ! -d "/Applications/TahoeBezel.app" ]]; then
        echo "${C_YELLOW}[INFO] /Applications/TahoeBezel.app belum terpasang, mencoba pasang otomatis...${C_RESET}"
        set_bezel install
        return $?
      fi
      [[ ! -f "${plist}" ]] && write_bezel_launchagent
      run_u defaults write com.rizki.TahoeBezel enabled -bool true
      launchctl enable "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      launchctl bootstrap "gui/${TARGET_UID}" "${plist}" 2>/dev/null || true
      sleep 0.2
      reload_bezel_live
      echo "${C_GREEN}[OK] TahoeBezel = ON (Aktif).${C_RESET}"
      ;;
    off|disable)
      run_u defaults write com.rizki.TahoeBezel enabled -bool false
      reload_bezel_live
      launchctl disable "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      launchctl bootout "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      killall TahoeBezel 2>/dev/null || true
      echo "${C_YELLOW}[OK] TahoeBezel = OFF (Nonaktif & LaunchAgent dimatikan; app tetap tersimpan untuk dinyalakan kapan saja).${C_RESET}"
      ;;
    uninstall)
      launchctl disable "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      launchctl bootout "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
      launchctl disable system/com.rizki.TahoeBezel 2>/dev/null || true
      launchctl bootout system/com.rizki.TahoeBezel 2>/dev/null || true
      killall TahoeBezel 2>/dev/null || true
      rm -f /Library/LaunchAgents/com.rizki.TahoeBezel.plist \
            /Library/LaunchAgents/com.rizki.TahoeBezel.loginwindow.plist \
            /Library/LaunchDaemons/com.rizki.TahoeBezel.plist \
            "${USER_HOME}/Library/LaunchAgents/com.rizki.TahoeBezel.plist" \
            "${USER_HOME}/Library/LaunchAgents/com.rizki.TahoeBezel.user.plist"
      rm -rf /Applications/TahoeBezel.app
      echo "${C_YELLOW}[OK] TahoeBezel berhasil di-uninstall total.${C_RESET}"
      ;;
    notch-on)
      run_u defaults write com.rizki.TahoeBezel showNotch -bool true
      reload_bezel_live
      echo "${C_GREEN}[OK] TahoeBezel Notch = ON.${C_RESET}"
      ;;
    notch-off)
      run_u defaults write com.rizki.TahoeBezel showNotch -bool false
      reload_bezel_live
      echo "${C_YELLOW}[OK] TahoeBezel Notch = OFF (hanya sudut membulat).${C_RESET}"
      ;;
    corners-all)
      run_u defaults write com.rizki.TahoeBezel bottomCorners -bool true
      reload_bezel_live
      echo "${C_GREEN}[OK] TahoeBezel Corners = 4 Sudut Layar.${C_RESET}"
      ;;
    corners-top)
      run_u defaults write com.rizki.TahoeBezel bottomCorners -bool false
      reload_bezel_live
      echo "${C_YELLOW}[OK] TahoeBezel Corners = Hanya 2 Sudut Atas.${C_RESET}"
      ;;
    reset)
      run_u defaults delete com.rizki.TahoeBezel 2>/dev/null || true
      reload_bezel_live
      echo "${C_GREEN}[OK] TahoeBezel direset ke profil standar (Radius 16pt, 4 Sudut, Notch 118x26pt).${C_RESET}"
      ;;
    *)
      echo "[ERROR] Sub-perintah bezel: on | off | notch-on | notch-off | corners-all | corners-top | install | uninstall | reset"
      return 1
      ;;
  esac
}

# ------------------------------------------------------------------------------
# ENGINE ENABLE / DISABLE PER FITUR
# ------------------------------------------------------------------------------
apply_feature() {
  local feat="$1"
  local action
  action="$(to_lower "$2")"

  case "${feat}" in
    spotlight_index)
      set_spotlight_index "${action}"
      return $?
      ;;
    liquid_glass)
      set_liquid_glass "${action}"
      return $?
      ;;
    ui_animations)
      set_ui_animations "${action}"
      return $?
      ;;
    bezel)
      set_bezel "${action}"
      return $?
      ;;
    low_power_mode)
      if [[ "${action}" == "on" || "${action}" == "enable" ]]; then
        pmset -a lowpowermode 1 2>/dev/null || true
        echo "${C_YELLOW}[OK] Low Power Mode = ON.${C_RESET}"
      else
        pmset -a lowpowermode 0 2>/dev/null || true
        echo "${C_GREEN}[OK] Low Power Mode = OFF (Disarankan dengan CPUFriend).${C_RESET}"
      fi
      return 0
      ;;
    activity_monitor_fast)
      if [[ "${action}" == "on" || "${action}" == "enable" || "${action}" == "restore" ]]; then
        run_u defaults delete com.apple.ActivityMonitor UpdatePeriod 2>/dev/null || true
        echo "${C_GREEN}[OK] Activity Monitor Refresh = ON (Default macOS).${C_RESET}"
      else
        run_u defaults write com.apple.ActivityMonitor UpdatePeriod -int 5
        echo "${C_YELLOW}[OK] Activity Monitor Refresh = OFF (Hemat CPU: 5 detik).${C_RESET}"
      fi
      return 0
      ;;
  esac

  local gui_svcs sys_svcs
  gui_svcs="$(get_module_gui_services "${feat}")"
  sys_svcs="$(get_module_sys_services "${feat}")"
  if [[ -z "${gui_svcs}" && -z "${sys_svcs}" ]]; then
    echo "${C_RED}[ERROR] Fitur tidak dikenal: ${feat}${C_RESET}"
    return 1
  fi

  if [[ "${action}" == "off" || "${action}" == "disable" ]]; then
    [[ -n "${gui_svcs}" ]] && disable_gui_list ${gui_svcs}
    [[ -n "${sys_svcs}" ]] && disable_sys_list ${sys_svcs}
    case "${feat}" in
      apple_ai)
        run_u defaults write com.apple.CloudSubscriptionFeatures.optIn "545129924" -bool false ;;
      siri_dictation)
        run_u defaults write com.apple.assistant.support "Assistant Enabled" -bool false
        run_u defaults write com.apple.Siri StatusMenuVisible -bool false
        run_u defaults write com.apple.Siri UserHasDeclinedEnable -bool true ;;
      proactive_duet)
        run_u defaults write com.apple.lookup.shared LookupSuggestionsDisabled -bool true
        run_u defaults write com.apple.suggestions SuggestionsAppEnabled -bool false ;;
      telemetry)
        run_u defaults write com.apple.CrashReporter DialogType none
        killall CloudTelemetryService betaenrollmentagent metrickitd 2>/dev/null || true ;;
      app_intents)
        killall CalendarIntentsExtension MessagesActionExtension ShortcutsViewService 2>/dev/null || true ;;
      home_widgets)
        killall StocksKitService WallpaperAerialsExtension 2>/dev/null || true ;;
      macos_autoupdate)
        run_u defaults write com.apple.SoftwareUpdate AutomaticDownload -bool false
        run_u defaults write com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates -bool false ;;
    esac
    ensure_keep_alive
    echo "${C_YELLOW}[OFF] $(get_feature_title "${feat}") dinonaktifkan.${C_RESET}"

  elif [[ "${action}" == "on" || "${action}" == "enable" || "${action}" == "restore" ]]; then
    [[ -n "${gui_svcs}" ]] && enable_gui_list ${gui_svcs}
    [[ -n "${sys_svcs}" ]] && enable_sys_list ${sys_svcs}
    case "${feat}" in
      apple_ai)
        run_u defaults delete com.apple.CloudSubscriptionFeatures.optIn "545129924" 2>/dev/null || true ;;
      siri_dictation)
        run_u defaults delete com.apple.assistant.support "Assistant Enabled" 2>/dev/null || true
        run_u defaults delete com.apple.Siri StatusMenuVisible 2>/dev/null || true
        run_u defaults delete com.apple.Siri UserHasDeclinedEnable 2>/dev/null || true ;;
      proactive_duet)
        run_u defaults delete com.apple.lookup.shared LookupSuggestionsDisabled 2>/dev/null || true
        run_u defaults delete com.apple.suggestions SuggestionsAppEnabled 2>/dev/null || true ;;
      telemetry)
        run_u defaults delete com.apple.CrashReporter DialogType 2>/dev/null || true ;;
      macos_autoupdate)
        run_u defaults delete com.apple.SoftwareUpdate AutomaticDownload 2>/dev/null || true
        run_u defaults delete com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates 2>/dev/null || true ;;
    esac
    ensure_keep_alive
    echo "${C_GREEN}[ON ] $(get_feature_title "${feat}") diaktifkan/direstore.${C_RESET}"
  else
    echo "${C_RED}[ERROR] Aksi tidak dikenal: ${action} (gunakan on/enable/restore atau off/disable)${C_RESET}"
    return 1
  fi
}

# ------------------------------------------------------------------------------
# PRESET & RESTORE TOTAL
# ------------------------------------------------------------------------------
apply_preset() {
  local preset f
  preset="$(to_lower "$1")"
  case "${preset}" in
    safe)
      echo "${C_BOLD}=== Menerapkan Preset: SAFE (Hanya modul AMAN; semua fitur RISKY tetap ON) ===${C_RESET}"
      for f in "${SAFE_DAEMON_FEATURES[@]}"; do
        apply_feature "${f}" off
      done
      apply_feature macos_autoupdate off
      apply_feature liquid_glass light
      apply_feature ui_animations off
      apply_feature low_power_mode off
      apply_feature activity_monitor_fast off
      echo "${C_GREEN}Preset SAFE selesai! Fitur RISKY (Spotlight file, Time Machine, Phone/Continuity, Photos ML, Find My, Battery History) tetap AKTIF.${C_RESET}"
      ;;
    balanced)
      echo "${C_BOLD}=== Menerapkan Preset: BALANCED (AMAN + SEDANG; semua fitur RISKY tetap ON) ===${C_RESET}"
      for f in "${SAFE_DAEMON_FEATURES[@]}" "${MODERATE_DAEMON_FEATURES[@]}"; do
        apply_feature "${f}" off
      done
      apply_feature macos_autoupdate off
      apply_feature liquid_glass light
      apply_feature ui_animations off
      apply_feature low_power_mode off
      apply_feature activity_monitor_fast off
      echo "${C_GREEN}Preset BALANCED selesai! Fitur RISKY (Spotlight file, Time Machine, Phone/Continuity, Photos ML, Find My, Battery History) tetap AKTIF.${C_RESET}"
      ;;
    aggressive)
      echo "${C_BOLD}=== Menerapkan Preset: AGGRESSIVE (AMAN + SEDANG + RISKY — setara debloat penuh) ===${C_RESET}"
      for f in "${SAFE_DAEMON_FEATURES[@]}" "${MODERATE_DAEMON_FEATURES[@]}" "${RISKY_DAEMON_FEATURES[@]}"; do
        apply_feature "${f}" off
      done
      apply_feature liquid_glass light
      apply_feature ui_animations off
      apply_feature low_power_mode off
      apply_feature activity_monitor_fast off
      echo "${C_YELLOW}Preset AGGRESSIVE selesai! Silakan Restart 1x agar seluruh perubahan berlaku penuh.${C_RESET}"
      ;;
    *)
      echo "${C_RED}[ERROR] Preset tidak dikenal: ${preset} (pilih: safe | balanced | aggressive)${C_RESET}"
      return 1
      ;;
  esac
}

restore_all() {
  local f
  echo "${C_BOLD}=== RESTORE TOTAL: Mengembalikan seluruh layanan & pengaturan macOS ke default ===${C_RESET}"
  for f in "${SAFE_DAEMON_FEATURES[@]}" "${MODERATE_DAEMON_FEATURES[@]}" "${RISKY_DAEMON_FEATURES[@]}"; do
    apply_feature "${f}" on
  done
  apply_feature liquid_glass on
  apply_feature ui_animations on
  apply_feature activity_monitor_fast on
  apply_feature low_power_mode off
  echo ""
  echo "${C_GREEN}RESTORE TOTAL selesai! Seluruh 182 layanan, Spotlight, Liquid Glass, dan animasi telah kembali ke default macOS.${C_RESET}"
  echo "${C_DIM}Catatan: TahoeBezel tidak diubah otomatis. Gunakan 'bezel off' atau 'bezel uninstall' bila ingin menonaktifkannya.${C_RESET}"
  echo "Silakan Restart MacBook Anda 1x agar seluruh daemon berjalan segar."
}

# ------------------------------------------------------------------------------
# TAMPILAN STATUS & MENU INTERAKTIF
# ------------------------------------------------------------------------------
print_status_table() {
  refresh_status_cache
  echo ""
  echo "${C_BOLD}==========================================================================================${C_RESET}"
  echo "${C_BOLD} MacBook10,1 macOS Tahoe — Modular Feature Manager (User: ${TARGET_USER}, UID: ${TARGET_UID})${C_RESET}"
  echo "${C_BOLD}==========================================================================================${C_RESET}"
  printf " %-3s %-8s %-17s %-22s %s\n" "No" "Level" "Status" "ID Fitur" "Nama Fitur"
  echo "------------------------------------------------------------------------------------------"

  local idx=1 feat risk st last_group=""
  for feat in "${ALL_FEATURES[@]}"; do
    risk="$(get_feature_risk "${feat}")"
    if [[ "${risk}" != "${last_group}" ]]; then
      case "${risk}" in
        AMAN)   echo "${C_GREEN}--- [1] KATEGORI AMAN (Direkomendasikan OFF; hampir 0 dampak harian) ---${C_RESET}" ;;
        SEDANG) echo "${C_YELLOW}--- [2] KATEGORI SEDANG (Opsional sesuai kebiasaan pemakaian) ---${C_RESET}" ;;
        RISKY)  echo "${C_RED}--- [3] KATEGORI RISKY (Dampak besar pada fitur harian; hati-hati!) ---${C_RESET}" ;;
        UI/SYS) echo "${C_CYAN}--- [4] TAMPILAN, TAHOEBEZEL & TUNING SISTEM ---${C_RESET}" ;;
      esac
      last_group="${risk}"
    fi
    st="$(get_feature_status_raw "${feat}")"
    printf " %2d. %s %s %-22s %s\n" \
      "${idx}" \
      "$(format_risk_badge "${risk}")" \
      "$(format_status_badge "${st}")" \
      "${feat}" \
      "$(get_feature_title "${feat}")"
    idx=$((idx + 1))
  done
  echo "------------------------------------------------------------------------------------------"
  echo "${C_DIM}Terjaga Selalu Aktif: iCloud, Apple ID, Keychain, Safari Sync, AirDrop, Wi-Fi/BT, Audio, Screenshot (replayd).${C_RESET}"
}

print_list_with_impact() {
  local idx=1 feat
  for feat in "${ALL_FEATURES[@]}"; do
    printf "%2d. [%-6s] %-22s — %s\n" "${idx}" "$(get_feature_risk "${feat}")" "${feat}" "$(get_feature_title "${feat}")"
    printf "    Dampak: %s\n" "$(get_feature_impact "${feat}")"
    idx=$((idx + 1))
  done
}

interactive_bezel_menu() {
  echo ""
  echo "${C_CYAN}--- Kontrol TahoeBezel ---${C_RESET}"
  echo "  1) ON  (Aktifkan Bezel)          5) Corners: 4 Sudut (all)"
  echo "  2) OFF (Matikan Bezel)           6) Corners: 2 Sudut Atas (top)"
  echo "  3) Notch ON                      7) Install / Pasang Ulang"
  echo "  4) Notch OFF (Hanya sudut)       8) Uninstall Total"
  echo "  9) Reset profil standar          0) Kembali"
  printf "Pilih aksi bezel [0-9]: "
  read -r bchoice
  case "${bchoice}" in
    1) set_bezel on ;;
    2) set_bezel off ;;
    3) set_bezel notch-on ;;
    4) set_bezel notch-off ;;
    5) set_bezel corners-all ;;
    6) set_bezel corners-top ;;
    7) set_bezel install ;;
    8) set_bezel uninstall ;;
    9) set_bezel reset ;;
    0|"") ;;
    *) echo "Pilihan tidak valid." ;;
  esac
}

interactive_liquid_glass_menu() {
  echo ""
  echo "${C_CYAN}--- Kontrol Liquid Glass / Solarium ---${C_RESET}"
  echo "  1) ON    — Full Liquid Glass bawaan Tahoe"
  echo "  2) LIGHT — Balanced (Jam & Dock tetap jernih, matikan refraction berat)"
  echo "  3) OFF   — Flat / Pendinginan maksimal (Jam & Dock solid)"
  echo "  0) Kembali"
  printf "Pilih mode Liquid Glass [0-3]: "
  read -r gchoice
  case "${gchoice}" in
    1) set_liquid_glass on ;;
    2) set_liquid_glass light ;;
    3) set_liquid_glass off ;;
    0|"") ;;
    *) echo "Pilihan tidak valid." ;;
  esac
}

interactive_loop() {
  require_root
  while true; do
    print_status_table
    echo ""
    echo "Perintah:"
    echo "  [1-25]   Toggle ON/OFF atau atur fitur nomor tersebut | i <no> : Lihat dampak detail"
    echo "  s        Preset SAFE (matikan AMAN saja)              | b      : Preset BALANCED (AMAN+SEDANG)"
    echo "  a        Preset AGGRESSIVE (semua debloat)            | r      : RESTORE ALL ke default macOS"
    echo "  q        Keluar"
    printf "\nPilihan Anda: "
    read -r input arg2 || break

    case "${input}" in
      q|Q|exit)
        echo "Keluar dari Modular Feature Manager."
        break
        ;;
      s|S) apply_preset safe ;;
      b|B) apply_preset balanced ;;
      a|A)
        printf "Preset AGGRESSIVE akan mematikan fitur RISKY (Spotlight file, Time Machine, Continuity, dll). Lanjut? [y/N]: "
        read -r ans
        [[ "${ans}" == "y" || "${ans}" == "Y" ]] && apply_preset aggressive
        ;;
      r|R)
        printf "Kembalikan seluruh 182 layanan, Spotlight, Liquid Glass, & animasi ke default macOS? [y/N]: "
        read -r ans
        [[ "${ans}" == "y" || "${ans}" == "Y" ]] && restore_all
        ;;
      i|I)
        if [[ "${arg2:-}" =~ ^[0-9]+$ ]] && [[ "${arg2}" -ge 1 && "${arg2}" -le "${#ALL_FEATURES[@]}" ]]; then
          local ifeat="${ALL_FEATURES[$((arg2 - 1))]}"
          echo ""
          echo "${C_BOLD}${ifeat} ($(get_feature_risk "${ifeat}"))${C_RESET} — $(get_feature_title "${ifeat}")"
          echo "  $(get_feature_impact "${ifeat}")"
        else
          echo "Gunakan: i <nomor 1-${#ALL_FEATURES[@]}>"
        fi
        ;;
      *)
        if [[ "${input}" =~ ^[0-9]+$ ]] && [[ "${input}" -ge 1 && "${input}" -le "${#ALL_FEATURES[@]}" ]]; then
          local sel_feat="${ALL_FEATURES[$((input - 1))]}"
          echo ""
          echo "Info: $(get_feature_impact "${sel_feat}")"
          if [[ "${sel_feat}" == "bezel" ]]; then
            interactive_bezel_menu
          elif [[ "${sel_feat}" == "liquid_glass" ]]; then
            interactive_liquid_glass_menu
          else
            local cur_st
            cur_st="$(get_feature_status_raw "${sel_feat}")"
            if [[ "${cur_st}" == OFF* ]]; then
              apply_feature "${sel_feat}" on
            else
              if [[ "$(get_feature_risk "${sel_feat}")" == "RISKY" ]]; then
                printf "${C_RED}[PERINGATAN RISKY]${C_RESET} Yakin mematikan '%s'? [y/N]: " "${sel_feat}"
                read -r confirm
                if [[ "${confirm}" != "y" && "${confirm}" != "Y" ]]; then
                  echo "Dibatalkan."
                  continue
                fi
              fi
              apply_feature "${sel_feat}" off
            fi
          fi
        else
          echo "Perintah tidak dikenal: ${input}"
        fi
        ;;
    esac
    echo ""
    printf "Tekan Enter untuk kembali ke menu..."
    read -r _ || break
  done
}

print_help() {
  cat << 'HELP'
MacBook10,1 macOS Tahoe — Modular Feature Manager

Penggunaan:
  sudo bash tahoe_feature_manager.sh                        # Buka menu interaktif
  sudo bash tahoe_feature_manager.sh status                 # Lihat status real-time seluruh 25 fitur
  bash tahoe_feature_manager.sh list                        # Daftar 25 fitur + level risiko + dampak
  sudo bash tahoe_feature_manager.sh disable <id_fitur>     # Matikan 1 fitur (alias: off)
  sudo bash tahoe_feature_manager.sh enable <id_fitur>      # Aktifkan/restore 1 fitur (alias: on, restore)
  sudo bash tahoe_feature_manager.sh liquid_glass on|light|off
  sudo bash tahoe_feature_manager.sh bezel on|off|notch-on|notch-off|corners-all|corners-top|install|uninstall|reset
  sudo bash tahoe_feature_manager.sh preset safe|balanced|aggressive
  sudo bash tahoe_feature_manager.sh restore-all            # Kembalikan seluruh fitur ke default macOS

Contoh cepat:
  sudo bash tahoe_feature_manager.sh preset safe            # Hanya matikan fitur AMAN
  sudo bash tahoe_feature_manager.sh enable spotlight_index # Nyalakan kembali pencarian file Spotlight
  sudo bash tahoe_feature_manager.sh enable timemachine     # Nyalakan kembali Time Machine
  sudo bash tahoe_feature_manager.sh bezel off              # Matikan TahoeBezel
  sudo bash tahoe_feature_manager.sh bezel notch-off        # Bezel tetap ON tapi sembunyikan Notch
  sudo bash tahoe_feature_manager.sh liquid_glass on        # Kembalikan Liquid Glass FULL
HELP
}

# ------------------------------------------------------------------------------
# CLI ROUTER
# ------------------------------------------------------------------------------
CMD="$(to_lower "${1:-menu}")"
case "${CMD}" in
  menu)
    interactive_loop
    ;;
  status)
    print_status_table
    ;;
  list)
    print_list_with_impact
    ;;
  help|-h|--help)
    print_help
    ;;
  enable|on|restore)
    require_root "$@"
    [[ -z "${2:-}" ]] && { echo "[ERROR] Sertakan ID fitur. Jalankan 'list' untuk melihat ID."; exit 1; }
    apply_feature "$2" on
    ;;
  disable|off)
    require_root "$@"
    [[ -z "${2:-}" ]] && { echo "[ERROR] Sertakan ID fitur. Jalankan 'list' untuk melihat ID."; exit 1; }
    apply_feature "$2" off
    ;;
  bezel)
    require_root "$@"
    set_bezel "${2:-on}"
    ;;
  liquid_glass)
    require_root "$@"
    set_liquid_glass "${2:-light}"
    ;;
  preset)
    require_root "$@"
    [[ -z "${2:-}" ]] && { echo "[ERROR] Pilih preset: safe | balanced | aggressive"; exit 1; }
    apply_preset "$2"
    ;;
  restore-all|--restore|restore_all)
    require_root "$@"
    restore_all
    ;;
  *)
    if [[ -n "${2:-}" ]]; then
      require_root "$@"
      apply_feature "${CMD}" "$2"
    else
      echo "[ERROR] Perintah tidak dikenal: ${1:-}"
      print_help
      exit 1
    fi
    ;;
esac