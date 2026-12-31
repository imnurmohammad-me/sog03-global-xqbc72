#!/system/bin/sh
# On-demand Sony Lahaina Qualcomm USB Diag enabler (05C6:9110 -> COM port + ADB simultaneously)
# Usage: enable-diag.sh [on|off]
case "$1" in
  off)
    (sleep 1; setprop persist.usb.eng 0; setprop sys.usb.config mtp,adb) </dev/null >/dev/null 2>&1 &
    echo "Switching USB back to normal mtp,adb..."
    ;;
  *)
    (sleep 1; setprop persist.usb.eng 1; setprop sys.usb.config eng_mode,adb) </dev/null >/dev/null 2>&1 &
    echo "Switching USB to Sony eng_mode,adb (VID 05C6 PID 9110: Diag COM + ADB)..."
    ;;
esac
