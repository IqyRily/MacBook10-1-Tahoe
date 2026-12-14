#!/usr/bin/env bash
set -e
if [[ "${EUID}" -ne 0 ]]; then
  echo "Jalankan dengan sudo: sudo bash \"$0\""
  exit 1
fi

DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_USER="${SUDO_USER:-$(stat -f '%Su' /dev/console)}"
TARGET_UID="$(id -u "${TARGET_USER}")"

# 1. Hentikan & hapus LaunchDaemon / plist lama agar bersih total (hanya 1 entri)
launchctl disable system/com.rizki.TahoeBezel 2>/dev/null || true
launchctl bootout system/com.rizki.TahoeBezel 2>/dev/null || true
rm -f /Library/LaunchDaemons/com.rizki.TahoeBezel.plist

launchctl bootout "gui/${TARGET_UID}/com.rizki.TahoeBezel.user" 2>/dev/null || true
rm -f "/Users/${TARGET_USER}/Library/LaunchAgents/com.rizki.TahoeBezel.user.plist"
rm -f "/Users/${TARGET_USER}/Library/LaunchAgents/com.rizki.TahoeBezel.plist"

launchctl bootout "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
rm -f /Library/LaunchAgents/com.rizki.TahoeBezel.loginwindow.plist
rm -f /Library/LaunchAgents/com.rizki.TahoeBezel.plist
killall TahoeBezel 2>/dev/null || true

# 2. Pasang TahoeBezel.app ke /Applications
rm -rf /Applications/TahoeBezel.app
if [ -d "$DIR/../apps/TahoeBezel.app" ]; then
  BEZEL_SRC="$DIR/../apps/TahoeBezel.app"
elif [ -d "$DIR/TahoeBezel.app" ]; then
  BEZEL_SRC="$DIR/TahoeBezel.app"
else
  echo "ERROR: TahoeBezel.app tidak ditemukan di $DIR/../apps maupun $DIR"
  exit 1
fi
cp -R "$BEZEL_SRC" /Applications/
chown -R root:wheel /Applications/TahoeBezel.app

# 3. Pasang 1 LaunchAgent dengan PathState + ProcessType=Interactive (tanpa RunAtLoad)
# Ini mengubah launchd trigger dari 'speculative' (delay 23-30s) menjadi 'xpc event' + 'interactive (4)' (0.0s!)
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

launchctl enable "gui/${TARGET_UID}/com.rizki.TahoeBezel" 2>/dev/null || true
launchctl bootstrap "gui/${TARGET_UID}" /Library/LaunchAgents/com.rizki.TahoeBezel.plist
echo "TahoeBezel berhasil dipasang (mode XPC Event Interactive - 0.0% CPU, tanpa delay 30 detik)!"
