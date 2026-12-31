#!/system/bin/sh
MODDIR="${0%/*}"
RESETPROP="/data/adb/ksu/bin/resetprop"
[ -x "$RESETPROP" ] || RESETPROP="/data/adb/ksud resetprop"

# 1. Apply all system.prop overrides via resetprop (handles normal boot & DFRoot late-load)
if [ -f "$MODDIR/system.prop" ]; then
    $RESETPROP -f "$MODDIR/system.prop" 2>/dev/null || {
        while IFS='=' read -r k v; do
            case "$k" in ""|\#*) continue ;; esac
            $RESETPROP "$k" "$v" 2>/dev/null
        done < "$MODDIR/system.prop"
    }
fi

# 2. Persistent Android Global/System settings (VoLTE/WFC/5G, shutter silence, snappy animations, no phantom kills)
settings put global preferred_network_mode 26,26
settings put global volte_vt_enabled 1
settings put global enhanced_4g_mode_enabled 1
settings put global wfc_ims_enabled 1
settings put global vt_ims_enabled 1
settings put system csc_pref_camera_forced_shuttersound_key 0
settings put global ntp_server time.google.com
settings put global captive_portal_https_url https://www.google.com/generate_204
settings put global device_name "Xperia 1 III (XQ-BC72)"
settings put secure bluetooth_name "Xperia 1 III"
settings put global settings_enable_monitor_phantom_procs false
device_config set_sync_disabled_for_tests persistent 2>/dev/null
device_config put activity_manager max_phantom_processes 2147483647 2>/dev/null
settings put global window_animation_scale 0.5
settings put global transition_animation_scale 0.5
settings put global animator_duration_scale 0.5

# 2b. Optional fixed 120Hz lock. Off by default (stock adaptive 60/120Hz).
#     Enable with: su -c sh /data/adb/modules/sog03-global-xqbc72/120hz-on.sh
#     Disable with: su -c sh /data/adb/modules/sog03-global-xqbc72/120hz-off.sh
if [ -f "$MODDIR/120hz_lock" ]; then
    settings put system peak_refresh_rate 120.0
    settings put system min_refresh_rate 120.0
    settings put system user_refresh_rate 120
fi

# 3. Unlock 5GHz Wi-Fi Hotspot (SoftAp) channels (BD driver country blocks 5GHz SoftAp)
cmd wifi force-country-code enabled US 2>/dev/null

# 4. SD888 Thermal Tame: cap Cortex-X1 prime core (cpu7) to 2.496 GHz (-25-30% peak heat)
if [ -w /sys/devices/system/cpu/cpu7/cpufreq/scaling_max_freq ]; then
    echo 2496000 > /sys/devices/system/cpu/cpu7/cpufreq/scaling_max_freq 2>/dev/null
fi

# 5. Memory / ZRAM efficiency for 12 GB RAM (stop unnecessary CPU-heating swap churn)
echo 60 > /proc/sys/vm/swappiness 2>/dev/null
echo 70 > /proc/sys/vm/vfs_cache_pressure 2>/dev/null

# Record last applied timestamp
date > "$MODDIR/.last_applied"
