#!/usr/bin/env bash
set -e

# Switcher Liquid Glass ("Solarium") macOS Tahoe untuk MacBook10,1
# Penggunaan:
#   sudo bash toggle_liquid_glass.sh on      -> Liquid Glass FULL aktif (jam, Dock, kaca normal 100% bawaan Tahoe)
#   sudo bash toggle_liquid_glass.sh light   -> Balanced: Liquid Glass tetap tampil & jam/Dock jernih, hanya matikan refraction berat + animasi cepat
#   sudo bash toggle_liquid_glass.sh off     -> Flat / Max Cooling: matikan seluruh glass & backdrop (jam/Dock jadi solid/abu-abu)
#   sudo bash toggle_liquid_glass.sh status  -> Cek status mode saat ini

MODE="${1:-status}"
TARGET_USER="${SUDO_USER:-$(stat -f '%Su' /dev/console 2>/dev/null || echo Rizki)}"
if [ "$TARGET_USER" = "root" ] || [ -z "$TARGET_USER" ]; then
  TARGET_USER="Rizki"
fi
USER_HOME="/Users/$TARGET_USER"

run_u() {
  if [ "$(id -u)" -eq 0 ]; then
    sudo -u "$TARGET_USER" "$@"
  else
    "$@"
  fi
}

clear_all_glass_overrides() {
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
    run_u defaults delete NSGlobalDomain "$key" 2>/dev/null || true
  done
  run_u defaults delete com.apple.finder com.apple.SwiftUI.DisableSolarium 2>/dev/null || true
}

refresh_ui() {
  run_u killall cfprefsd 2>/dev/null || true
  sleep 0.5
  run_u killall Dock SystemUIServer ControlCenter Finder 2>/dev/null || true
}

show_status() {
  echo "=== STATUS LIQUID GLASS (User: $TARGET_USER) ==="
  echo "--- .GlobalPreferences.plist ---"
  plutil -p "$USER_HOME/Library/Preferences/.GlobalPreferences.plist" 2>/dev/null | grep -iE "Solarium|Glass|CADisable|NSAutomaticWindowAnimationsEnabled" || echo "  (Default penuh macOS Tahoe — tidak ada override Glass/Solarium)"
  echo "--- com.apple.universalaccess.plist ---"
  plutil -p "$USER_HOME/Library/Preferences/com.apple.universalaccess.plist" 2>/dev/null | grep -iE "reduceMotion|reduceTransparency" || echo "  (Default)"
  echo "--- com.apple.finder.plist ---"
  plutil -p "$USER_HOME/Library/Preferences/com.apple.finder.plist" 2>/dev/null | grep -iE "DisableSolarium|DisableAllAnimations" || echo "  (Default)"
}

case "$MODE" in
  on|enable|full)
    echo "Mengaktifkan Liquid Glass FULL (tampilan jernih normal Tahoe, jam & Dock normal)..."
    clear_all_glass_overrides
    run_u defaults write com.apple.universalaccess reduceMotion -bool false
    run_u defaults write com.apple.universalaccess reduceTransparency -bool false
    run_u python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
    run_u defaults delete NSGlobalDomain NSAutomaticWindowAnimationsEnabled 2>/dev/null || true
    run_u defaults delete NSGlobalDomain NSWindowResizeTime 2>/dev/null || true
    run_u defaults delete NSGlobalDomain QLPanelAnimationDuration 2>/dev/null || true
    run_u defaults delete com.apple.finder DisableAllAnimations 2>/dev/null || true
    refresh_ui
    echo "SELESAI: Mode Liquid Glass = ON (FULL). Dock & Menu Bar sudah direfresh; Logout/Restart 1x bila Lock Screen/app lama masih memakai cache lama."
    ;;

  light|balanced)
    echo "Mengaktifkan Liquid Glass LIGHT (jam & Dock tetap jernih/terbaca, matikan refraction berat + animasi cepat)..."
    clear_all_glass_overrides
    run_u defaults write com.apple.universalaccess reduceMotion -bool true
    run_u defaults write com.apple.universalaccess reduceTransparency -bool false
    run_u python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
    # Biarkan NSGlassMaterialDisabled, CADisableBackdrops & SolariumForceFallback tetap OFF agar jam & Dock tetap jernih!
    run_u defaults write NSGlobalDomain SolariumDisableOuterRefraction -bool true
    run_u defaults write NSGlobalDomain SolariumEnableDockExteriorEffects -bool false
    run_u defaults write NSGlobalDomain SolariumEnableHomeScreenExteriorEffects -bool false
    run_u defaults write NSGlobalDomain SolariumDisableFocusForegroundEffects -bool true
    run_u defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
    run_u defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
    run_u defaults write NSGlobalDomain QLPanelAnimationDuration -float 0
    run_u defaults write com.apple.finder DisableAllAnimations -bool true
    refresh_ui
    echo "SELESAI: Mode Liquid Glass = LIGHT (Balanced). Logout/Restart 1x untuk hasil penuh."
    ;;

  off|disable|flat)
    echo "Mematikan Liquid Glass FULL (mode flat / pendinginan maksimal)..."
    run_u defaults write com.apple.universalaccess reduceMotion -bool true
    run_u defaults write com.apple.universalaccess reduceTransparency -bool false
    run_u python3 -c 'import ctypes; uac=ctypes.CDLL("/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Frameworks/UniversalAccessCore.framework/UniversalAccessCore"); uac.UAReduceTransparencySetEnabled(False)' 2>/dev/null || true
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
    run_u defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
    run_u defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
    run_u defaults write NSGlobalDomain QLPanelAnimationDuration -float 0
    run_u defaults write com.apple.finder DisableAllAnimations -bool true
    refresh_ui
    echo "SELESAI: Mode Liquid Glass = OFF (Flat/Max Cooling). Catatan: jam/Dock tampil solid. Logout/Restart 1x untuk hasil penuh."
    ;;

  status)
    show_status
    ;;

  *)
    echo "Penggunaan: sudo bash $0 [on|light|off|status]"
    exit 1
    ;;
esac
