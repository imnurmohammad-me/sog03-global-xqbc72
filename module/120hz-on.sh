#!/system/bin/sh
# Opt in to a fixed 120Hz refresh rate (min = peak = 120Hz).
# Persists across reboots through service.sh while 120hz_lock exists.
MODDIR="${0%/*}"
touch "$MODDIR/120hz_lock"
settings put system peak_refresh_rate 120.0
settings put system min_refresh_rate 120.0
settings put system user_refresh_rate 120
echo "120Hz lock ON (fixed 120Hz). Run 120hz-off.sh to restore stock adaptive refresh rate."
