#!/system/bin/sh
# Switch SD888 Cortex-X1 (cpu7) between thermal-tamed 2.50 GHz and full 2.84 GHz
# Usage: perf-max.sh max | cool
NODE="/sys/devices/system/cpu/cpu7/cpufreq/scaling_max_freq"
case "$1" in
  max)  echo 2841600 > "$NODE" && echo "Cortex-X1 uncapped: 2.84 GHz (max perf)" ;;
  cool) echo 2496000 > "$NODE" && echo "Cortex-X1 capped: 2.50 GHz (cool / sustained 120Hz)" ;;
  *)    echo "cpu7 scaling_max_freq=$(cat "$NODE")" ;;
esac
