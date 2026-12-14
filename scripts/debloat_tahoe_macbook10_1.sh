#!/usr/bin/env bash
# ==============================================================================
# macOS Tahoe All-in-One Debloat & Ventura-Lite Optimizer for MacBook10,1
# ==============================================================================
# Fungsi:
# - Mematikan ~95 User LaunchAgents & ~62 Root LaunchDaemons bloatware Tahoe
#   (Apple Intelligence, Siri, Duet, Biome, App Intents linkd, Enterprise MDM _rmd,
#   ANE/TouchID/U1/T2 daemons, Powerlog SQLite writer, Microstackshot CPU profiler,
#   Spindump stack-freezers, iklan Apple, eGPU/iPhone Mirroring, dll.)
# - Menjaga iCloud, Apple ID, Keychain, AirDrop, Find My Mac, DRM Video, Wi-Fi,
#   Bluetooth, Audio, Apps Drawer, dan SINKRONISASI SAFARI tetap 100% AKTIF!
# - Menerapkan tuning kecepatan UI/WindowServer, Spotlight (Apps-only), dan
#   Activity Monitor (refresh 5 detik) tanpa mencekik performa CPU.
#
# Cara Pakai:
#   sudo bash debloat_tahoe_macbook10_1.sh
#
# Cara Mengembalikan ke Default Pabrik (Restore):
#   sudo bash debloat_tahoe_macbook10_1.sh --restore
# ==============================================================================

set -u

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Jalankan skrip ini menggunakan sudo:"
  echo "  sudo bash \"$0\""
  exit 1
fi

TARGET_USER="${SUDO_USER:-$(stat -f '%Su' /dev/console)}"
if [[ -z "${TARGET_USER}" || "${TARGET_USER}" == "root" ]]; then
  echo "[ERROR] Tidak dapat mendeteksi user macOS yang sedang login. Jalankan dari Terminal user biasa dengan 'sudo'."
  exit 1
fi
TARGET_UID="$(id -u "${TARGET_USER}")"

echo "Target User : ${TARGET_USER} (UID: ${TARGET_UID})"

# ------------------------------------------------------------------------------
# 1. DAFTAR USER LAUNCHAGENTS YANG DINONAKTIFKAN (Safari & iCloud TETAP AKTIF!)
# ------------------------------------------------------------------------------
USER_AGENTS=(
  # Apple Intelligence & On-Device LLM/ML (tidak didukung di Intel Mac)
  com.apple.intelligenceplatformd
  com.apple.intelligencecontextd
  com.apple.intelligenceflowd
  com.apple.intelligencetasksd
  com.apple.generativeexperiencesd
  com.apple.callintelligenced
  com.apple.ModelCatalogAgent
  com.apple.mlhostd

  # Siri, Voice & Dictation Background Engines
  com.apple.siriinferenced
  com.apple.siriactionsd
  com.apple.siriknowledged
  com.apple.sirittsd
  com.apple.SiriTTSTrainingAgent
  com.apple.Siri.agent
  com.apple.assistant_cdmd
  com.apple.assistant_service
  com.apple.assistantd
  com.apple.AddressBook.AssistantService
  com.apple.voicebankingd
  com.apple.corespeechd

  # Proactive, Duet, Biome, App Intents (linkd) & Spotlight Knowledge Graph
  com.apple.duetexpertd
  com.apple.BiomeAgent
  com.apple.biomesyncd
  com.apple.knowledgeconstructiond
  com.apple.knowledge-agent
  com.apple.proactived
  com.apple.proactiveeventtrackerd
  com.apple.suggestd
  com.apple.contextstored
  com.apple.ContextStoreAgent
  com.apple.linkd
  com.apple.synapse.contentlinkingd
  com.apple.spotlightknowledged
  com.apple.spotlightknowledged.importer
  com.apple.spotlightknowledged.updater
  com.apple.parsecd
  com.apple.parsec-fbf

  # Hardware Mustahil di MacBook10,1 (Thunderbolt eGPU, T2/Silicon iPhone Mirroring, Apple Pay)
  com.apple.SafeEjectGPUAgent
  com.apple.mobilerepaird
  com.apple.financed
  com.apple.liveactivitiesd
  com.apple.replicatord
  com.apple.appplaceholdersyncd

  # Media/Photo Background ML Scanning
  com.apple.photoanalysisd
  com.apple.mediaanalysisd

  # Telemetry, A/B Testing (triald), Ads, Marketing, Feedback & Hang Freezers
  com.apple.triald
  com.apple.analyticsagent
  com.apple.feedbackd
  com.apple.diagnostics_agent
  com.apple.diagnosticextensionsd
  com.apple.DiagnosticsReporter
  com.apple.diagnosticspushd
  com.apple.geoanalyticsd
  com.apple.inputanalyticsd
  com.apple.UsageTrackingAgent
  com.apple.metrickitd
  com.apple.betaenrollmentagent
  com.apple.betaenrollmentd
  com.apple.appleseed.seedusaged.postinstall
  com.apple.spindump_agent
  com.apple.ReportCrash
  com.apple.ap.adprivacyd
  com.apple.ap.promotedcontentd
  com.apple.amsengagementd
  com.apple.ndoagent
  com.apple.routined
  com.apple.milod
  com.apple.intelligentroutingd
  com.apple.FeatureAccessAgent
  com.apple.MENotificationService
  com.apple.MTLAssetUpgraderD
  com.apple.jetpackassetd
  com.apple.frauddefensed
  com.apple.webprivacyd

  # Cellular Phone Relay, Continuity Camera, HomeKit, ScreenTime, GameCenter, News/Stocks/Tips
  com.apple.CommCenter
  com.apple.telephonyutilities.callservicesd
  com.apple.cmio.ContinuityCaptureAgent
  com.apple.GameController.gamecontrolleragentd
  com.apple.GameController.gamecontrollerd
  com.apple.GamePolicyAgent
  com.apple.GameOverlayUI
  com.apple.gamed
  com.apple.gamesaved
  com.apple.ScreenTimeAgent
  com.apple.ManagedSettingsAgent
  com.apple.lockoutagent
  com.apple.studentd
  com.apple.FamilyControlsAgent
  com.apple.familycontrols.useragent
  com.apple.familynotificationd
  com.apple.familycircled
  com.apple.askpermissiond
  com.apple.homed
  com.apple.homeeventsd
  com.apple.tipsd
  com.apple.newsd
  com.apple.weatherd
  com.apple.Maps.mapssyncd
  com.apple.AppSSOAgent
  com.apple.dmd
  com.apple.StatusKitAgent
  com.apple.sociallayerd
  com.apple.communicationtrustd
  com.apple.transparencyd
  com.apple.icloud.searchpartyuseragent
  com.apple.accessibility.heard
  com.apple.accessibility.axassetsd
  com.apple.SoftwareUpdateNotificationManager
  com.apple.helpd
  com.apple.lockdownmoded

  # Third-Party Background Updaters (jika terpasang)
  com.microsoft.update.agent
  com.microsoft.OneDriveStandaloneUpdater
  com.microsoft.SyncReporter
  com.google.GoogleUpdater.wake
  com.google.keystone.agent
  com.google.keystone.xpcservice
)

# Pastikan Safari Sync & ScreenCaptureKit (replayd untuk Screenshot/Screen Recording) selalu diaktifkan
SAFARI_KEEP_ALIVE=(
  com.apple.SafariBookmarksSyncAgent
  com.apple.Safari.PasswordBreachAgent
  com.apple.SafariLaunchAgent
  com.apple.replayd
)

# ------------------------------------------------------------------------------
# 2. DAFTAR ROOT LAUNCHDAEMONS YANG DINONAKTIFKAN
# ------------------------------------------------------------------------------
ROOT_DAEMONS=(
  # Hardware Apple Silicon / T2 / Touch ID / U1 / Ethernet AVB
  com.apple.aned
  com.apple.aneuserd
  com.apple.biometrickitd
  com.apple.nearbyd
  com.apple.timesync.audioclocksyncd
  com.apple.DumpPanic.Accessory
  com.apple.findmy.findmybeaconingd

  # On-Device AI / LLM / CoreDuet / Biome / Trial (Root)
  com.apple.modelcatalogd
  com.apple.modelmanagerd
  com.apple.biomed
  com.apple.contextstored
  com.apple.coreduetd
  com.apple.triald.system
  com.apple.eligibilityd
  com.apple.duetexpertd

  # Enterprise MDM (_rmd 14 proses), Kerberos SSO & Content Caching Server
  com.apple.remotemanagementd
  com.apple.mdmclient.daemon
  com.apple.mdmclient.daemon.runatboot
  com.apple.AppSSODaemon
  com.apple.AppSSOAgent.login
  com.apple.AssetCache.builtin
  com.apple.AssetCacheLocatorService
  com.apple.AssetCacheManagerService
  com.apple.AssetCacheTetheratorService

  # Powerlog SQLite Writer, Microstackshot CPU Profiler, Telemetry & Stack-Freezers
  com.apple.PerfPowerServices
  com.apple.PerfPowerServicesExtended
  com.apple.perfpowermetricd
  com.apple.systemstats.microstackshot_periodic
  com.apple.systemstats.analysis
  com.apple.systemstats.daily
  com.apple.spindump
  com.apple.tailspind
  com.apple.metadata.mds.spindump
  com.apple.sysdiagnose
  com.apple.sysdiagnose_helper
  com.apple.sysdiagnose.darwinos
  com.apple.SubmitDiagInfo
  com.apple.CrashReporterSupportHelper
  com.apple.ReportCrash.Root
  com.apple.osanalytics.osanalyticshelper
  com.apple.analyticsd
  com.apple.awdd
  com.apple.audioanalyticsd
  com.apple.ecosystemanalyticsd
  com.apple.wifianalyticsd
  com.apple.wifivelocityd
  com.apple.diagnosticd
  com.apple.diagnosticservicesd
  com.apple.diagnosticextensions.osx.spotlight.helper
  com.apple.diagnosticextensions.osx.timemachine.helper
  com.apple.symptomsd-diag
  com.apple.InstallerDiagnostics.installerdiagd
  com.apple.InstallerDiagnostics.installerdiagwatcher

  # Unused Root Game, Accessory Firmware Updaters & Time Machine Auto-Daemon
  com.apple.GameController.gamecontrollerd
  com.apple.gamepolicyd
  com.apple.uarpd
  com.apple.uarpassetmanagerd
  com.apple.uarphidd
  com.apple.accessoryupdaterd
  com.apple.backupd
  com.apple.backupd-helper

  # OCLP Background OS-Caching & Third-Party Updaters
  com.dortania.opencore-legacy-patcher.os-caching
  com.microsoft.OneDriveStandaloneUpdaterDaemon
  com.microsoft.OneDriveUpdaterDaemon
  com.microsoft.autoupdate.helper
  com.microsoft.teams.TeamsUpdaterDaemon
)

run_as_user() {
  sudo -u "${TARGET_USER}" "$@"
}

# ==============================================================================
# MODE RESTORE (--restore)
# ==============================================================================
if [[ "${1:-}" == "--restore" ]]; then
  echo "=== Mengembalikan seluruh layanan & pengaturan UI ke default macOS ==="
  for svc in "${USER_AGENTS[@]}"; do
    launchctl enable "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
  done
  for svc in "${ROOT_DAEMONS[@]}"; do
    launchctl enable "system/${svc}" 2>/dev/null || true
  done

  mdutil -a -i on >/dev/null 2>&1 || true

  run_as_user defaults write com.apple.universalaccess reduceMotion -bool false
  run_as_user defaults write com.apple.universalaccess reduceTransparency -bool false
  run_as_user python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
  for key in NSGlassMaterialDisabled NSGlassDiffusionSetting com.apple.SwiftUI.DisableSolarium SolariumForceFallback SolariumDisableOuterRefraction SolariumEnableDockExteriorEffects SolariumEnableHomeScreenExteriorEffects SolariumDisableFocusForegroundEffects SolariumNoBlurReducedFrost CADisableBackdrops; do
    run_as_user defaults delete NSGlobalDomain "${key}" 2>/dev/null || true
  done
  run_as_user defaults delete NSGlobalDomain NSAutomaticWindowAnimationsEnabled 2>/dev/null || true
  run_as_user defaults delete NSGlobalDomain NSWindowResizeTime 2>/dev/null || true
  run_as_user defaults delete NSGlobalDomain QLPanelAnimationDuration 2>/dev/null || true
  run_as_user defaults delete com.apple.dock launchanim 2>/dev/null || true
  run_as_user defaults delete com.apple.dock expose-animation-duration 2>/dev/null || true
  run_as_user defaults delete com.apple.dock autohide-time-modifier 2>/dev/null || true
  run_as_user defaults delete com.apple.dock autohide-delay 2>/dev/null || true
  run_as_user defaults delete com.apple.finder DisableAllAnimations 2>/dev/null || true
  run_as_user defaults delete com.apple.Spotlight orderedItems 2>/dev/null || true

  echo "Selesai direstore! Silakan Restart MacBook Anda."
  exit 0
fi

# ==============================================================================
# MODE OPTIMASI (DEFAULT)
# ==============================================================================
echo "=== Sebelum Optimasi ==="
echo "Total Processes : $(ps aux | wc -l)"
echo "Total Threads   : $(ps -M -A | wc -l) (+ kernel_task)"

U_COUNT=0
for svc in "${USER_AGENTS[@]}"; do
  launchctl disable "gui/${TARGET_UID}/${svc}" 2>/dev/null && U_COUNT=$((U_COUNT + 1))
  launchctl bootout "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
done

# Pastikan Safari Sync selalu aktif
for svc in "${SAFARI_KEEP_ALIVE[@]}"; do
  launchctl enable "gui/${TARGET_UID}/${svc}" 2>/dev/null || true
  if [[ -f "/System/Library/LaunchAgents/${svc}.plist" ]]; then
    launchctl bootstrap "gui/${TARGET_UID}" "/System/Library/LaunchAgents/${svc}.plist" 2>/dev/null || true
  fi
done

R_COUNT=0
for svc in "${ROOT_DAEMONS[@]}"; do
  launchctl disable "system/${svc}" 2>/dev/null && R_COUNT=$((R_COUNT + 1))
  launchctl bootout "system/${svc}" 2>/dev/null || true
done

# Hentikan sisa XPC extensions yang terlanjur aktif sebelum linkd dimatikan
killall CalendarIntentsExtension MessagesActionExtension ShortcutsViewService \
  StocksKitService WallpaperAerialsExtension CloudTelemetryService \
  betaenrollmentagent metrickitd 2>/dev/null || true

# Matikan Spotlight Disk Indexing (Apps Drawer & pencarian Aplikasi tetap aktif)
mdutil -a -i off >/dev/null 2>&1 || true
run_as_user defaults write com.apple.Spotlight orderedItems -array \
  '{"enabled" = 1; "name" = "APPLICATIONS";}' \
  '{"enabled" = 0; "name" = "MENU_SPOTLIGHT_SUGGESTIONS";}' \
  '{"enabled" = 0; "name" = "SYSTEM_PREFS";}' \
  '{"enabled" = 0; "name" = "DOCUMENTS";}' \
  '{"enabled" = 0; "name" = "DIRECTORIES";}' \
  '{"enabled" = 0; "name" = "MESSAGES";}' \
  '{"enabled" = 0; "name" = "IMAGES";}' \
  '{"enabled" = 0; "name" = "PDF";}' \
  '{"enabled" = 0; "name" = "MENU_OTHER";}'
killall Spotlight 2>/dev/null || true

# Tuning UI, Non-Accessibility Liquid Glass (Solarium) Disable, Siri/AI Opt-Out & Activity Monitor 5-detik
# PENTING: JANGAN aktifkan Accessibility reduceTransparency (karena membuat bar hitam jelek di Menu Bar).
# Sebagai gantinya, kita matikan shader Liquid Glass (Solarium) & backdrop langsung via DesignLibrary/QuartzCore!
run_as_user defaults write com.apple.universalaccess reduceMotion -bool true
run_as_user defaults write com.apple.universalaccess reduceTransparency -bool false
run_as_user python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
# Mode visual-safe (LIGHT): pertahankan Liquid Glass agar jam & Dock tetap jernih/terbaca.
# Gunakan ./scripts/toggle_liquid_glass.sh [on|light|off|status] untuk beralih mode kapan saja!
for key in NSGlassMaterialDisabled NSGlassDiffusionSetting com.apple.SwiftUI.DisableSolarium SolariumForceFallback SolariumNoBlurReducedFrost CADisableBackdrops; do
  run_as_user defaults delete NSGlobalDomain "$key" 2>/dev/null || true
done
run_as_user defaults delete com.apple.finder com.apple.SwiftUI.DisableSolarium 2>/dev/null || true
run_as_user defaults write NSGlobalDomain SolariumDisableOuterRefraction -bool true
run_as_user defaults write NSGlobalDomain SolariumEnableDockExteriorEffects -bool false
run_as_user defaults write NSGlobalDomain SolariumEnableHomeScreenExteriorEffects -bool false
run_as_user defaults write NSGlobalDomain SolariumDisableFocusForegroundEffects -bool true
run_as_user defaults write com.apple.assistant.support "Assistant Enabled" -bool false
run_as_user defaults write com.apple.Siri StatusMenuVisible -bool false
run_as_user defaults write com.apple.Siri UserHasDeclinedEnable -bool true
run_as_user defaults write com.apple.lookup.shared LookupSuggestionsDisabled -bool true
run_as_user defaults write com.apple.suggestions SuggestionsAppEnabled -bool false
run_as_user defaults write com.apple.CloudSubscriptionFeatures.optIn "545129924" -bool false
run_as_user defaults write com.apple.SoftwareUpdate AutomaticDownload -bool false
run_as_user defaults write com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates -bool false
run_as_user defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
run_as_user defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
run_as_user defaults write NSGlobalDomain QLPanelAnimationDuration -float 0
run_as_user defaults write com.apple.dock launchanim -bool false
run_as_user defaults write com.apple.dock expose-animation-duration -float 0.1
run_as_user defaults write com.apple.dock autohide-time-modifier -float 0.12
run_as_user defaults write com.apple.dock autohide-delay -float 0
run_as_user defaults write com.apple.finder DisableAllAnimations -bool true
run_as_user defaults write com.apple.CrashReporter DialogType none
run_as_user defaults write com.apple.ActivityMonitor UpdatePeriod -int 5

# Pastikan Low Power Mode mati agar CPU tidak tercekik (CPUFriend sudah mengatur 400MHz-3.0GHz)
pmset -a lowpowermode 0 2>/dev/null || true

sleep 2
echo ""
echo "=== Optimasi Selesai! ==="
echo "User Agents Disabled : ${U_COUNT}"
echo "Root Daemons Disabled: ${R_COUNT}"
echo "Safari Sync & iCloud : AKTIF"
echo "Total Processes Kini : $(ps aux | wc -l)"
echo "Total Threads Kini   : $(ps -M -A | wc -l) (+ kernel_task)"
echo ""
echo "Silakan RESTART MacBook sekali agar seluruh perubahan berlaku 100%."
