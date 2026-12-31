#!/system/bin/sh
# Restore default 1096x2560 @ 120Hz on Xperia 1 III
wm size reset
wm density reset
settings put system min_refresh_rate 120.0
settings put system peak_refresh_rate 120.0
echo "Restored default 1096x2560 @ 120Hz."
