#!/system/bin/sh
# Force native 4K @ 120Hz (mode 4: 1644x3840) on Xperia 1 III
wm size 1644x3840
wm density 630
settings put system min_refresh_rate 120.0
settings put system peak_refresh_rate 120.0
echo "4K @ 120Hz enabled (1644x3840, 630 dpi). Run 4k-off.sh to restore default 1096x2560."
