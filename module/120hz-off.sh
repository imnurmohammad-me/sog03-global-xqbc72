#!/system/bin/sh
# Disable the fixed 120Hz lock and return to the stock adaptive refresh rate.
MODDIR="${0%/*}"
rm -f "$MODDIR/120hz_lock"
settings delete system peak_refresh_rate
settings delete system min_refresh_rate
settings delete system user_refresh_rate
echo "120Hz lock OFF (stock adaptive refresh rate restored)."
