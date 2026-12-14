#!/bin/bash
set -e

echo "=== BENCHMARK THERMAL & C-STATE MACBOOK10,1 ==="
date
pmset -g therm 2>&1 | grep -E "CPU_Speed_Limit|Thermal Warning" || true
sysctl machdep.xcpm.cpu_thermal_level machdep.xcpm.io_thermal_level machdep.xcpm.gpu_thermal_level machdep.xcpm.hard_plimit_max_100mhz_ratio 2>&1 || true

WS_PID=$(pgrep -x WindowServer || true)
if [ -n "$WS_PID" ]; then
  echo "-- WindowServer Session --"
  ps -o pid,lstart,etime,%cpu,time,comm -p "$WS_PID" || true
fi

if [ "$(id -u)" -eq 0 ]; then
  PM_OUT=$(powermetrics -n 2 -i 2000 --samplers cpu_power,gpu_power,tasks 2>&1 || true)
else
  PM_OUT=$(sudo powermetrics -n 2 -i 2000 --samplers cpu_power,gpu_power,tasks 2>&1 || true)
fi

echo "-- Power & C-State (2 Sample x 2s) --"
echo "$PM_OUT" | grep -iE "Sampled system activity|package power|Package 0 C-state|GPU 0 C-state|CPU Average frequency" || true

echo "-- Chrome GPU Backend & Flags --"
GPU_ARGS=$(ps -axo pid,args | grep -E "type=gpu-process" | grep -v grep | head -n 1 || true)
if [ -z "$GPU_ARGS" ]; then
  echo "INFO: Chrome gpu-process tidak aktif"
else
  if echo "$GPU_ARGS" | grep -q -- "--use-gl=disabled"; then
    echo "PERINGATAN: Chrome menggunakan SOFTWARE RENDERING (--use-gl=disabled)!"
  else
    EXTRA_FLAGS=$(echo "$GPU_ARGS" | grep -oE "(--use-gl=[^ ]+|--use-angle=[^ ]+|--(en|dis)able-features=[^ ]*SkiaGraphite[^ ]*)" | tr '\n' ' ' || true)
    echo "OK: Hardware Accelerated (${EXTRA_FLAGS:-default ANGLE/Metal})"
  fi
fi

CHROME_LS="/Users/${SUDO_USER:-Rizki}/Library/Application Support/Google/Chrome/Local State"
if [ ! -f "$CHROME_LS" ]; then
  CHROME_LS="$HOME/Library/Application Support/Google/Chrome/Local State"
fi
if [ -f "$CHROME_LS" ]; then
  python3 - "$CHROME_LS" << 'PYEOF' || true
import json, sys
with open(sys.argv[1], "r", encoding="utf-8", errors="replace") as f:
    d = json.load(f)
labs = d.get("browser", {}).get("enabled_labs_experiments", [])
pt = d.get("performance_tuning", {})
print("Chrome Flags:", labs)
print("Energy Saver:", pt.get("battery_saver_mode", {}), "| Memory Saver:", pt.get("high_efficiency_mode", {}))
PYEOF
fi

echo "-- Top 10 Tasks (Sample Terakhir) --"
echo "$PM_OUT" | awk '/^\*\*\* Running tasks \*\*\*/{buf=""; f=1; next} /^\*\*\*/{f=0} f{buf=buf $0 "\n"} END{printf "%s", buf}' | head -n 13 || true
