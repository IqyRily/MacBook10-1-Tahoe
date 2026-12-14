#!/bin/bash
set -e

# Skrip pemulihan flag Liquid Glass / Solarium (Non-Accessibility) + Reduce Motion
# Aman: TIDAK menyentuh EFI, TIDAK menyentuh DontDoze / sleep 0 / disksleep 0 (SSD tetap aman).
# Bisa dikembalikan kapan saja lewat: sudo bash Archive/MacBook10,1-Tahoe-Kit/debloat_tahoe_macbook10_1.sh --restore

TARGET_USER="${SUDO_USER:-$USER}"
if [ "$TARGET_USER" = "root" ]; then
  TARGET_USER="Rizki"
fi

run_u() {
  sudo -u "$TARGET_USER" "$@"
}

echo "Menerapkan optimasi WindowServer / Solarium untuk user: $TARGET_USER"

# 1. Non-Accessibility Liquid Glass / QuartzCore Backdrop Disabler (Menu Bar tetap transparan bersih)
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

# 2. Animasi UI ringan ala Catalina
run_u defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
run_u defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
run_u defaults write NSGlobalDomain QLPanelAnimationDuration -float 0
run_u defaults write com.apple.finder DisableAllAnimations -bool true

echo "Selesai! Silakan LOGOUT atau RESTART 1x agar WindowServer memuat konfigurasi baru."