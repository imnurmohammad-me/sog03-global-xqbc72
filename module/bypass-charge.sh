#!/system/bin/sh
# System-wide H.S. Power Control (Bypass Charging) for Xperia 1 III (stops battery charging heat while plugged in)
# Usage: bypass-charge.sh on | off | status
NODE="/sys/class/battchg_ext/lrc_charge_disable"
case "$1" in
  on)     echo 1 > "$NODE" && echo "Bypass charging ON (battery paused, powered by USB)." ;;
  off)    echo 0 > "$NODE" && echo "Bypass charging OFF (normal charging resumed)." ;;
  *)      echo "lrc_charge_disable=$(cat "$NODE") (1=bypass ON, 0=normal)" ;;
esac
