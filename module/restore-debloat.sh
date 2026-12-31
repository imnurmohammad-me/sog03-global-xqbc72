#!/system/bin/sh
# Restores all Tier A debloated packages for user 0 (run via: adb shell su -c sh /data/adb/modules/sog03-global-xqbc72/restore-debloat.sh)
pm enable --user 0 com.sonymobile.simplehome
pm enable --user 0 com.sonymobile.enterprise.service
pm enable --user 0 com.sonyericsson.devicemonitor
pm enable --user 0 com.sonyericsson.unsupportedheadsetnotifier
pm enable --user 0 com.sonyericsson.mtp.extension.update
pm enable --user 0 com.sonymobile.appprediction
pm enable --user 0 com.sonymobile.moviecreator
pm enable --user 0 com.sonymobile.xvrservice
pm enable --user 0 com.sonymobile.dualdrive
pm enable --user 0 com.sonymobile.extmonitorapp
pm enable --user 0 com.sonyericsson.android.addoncamera.artfilter
pm enable --user 0 com.sonyericsson.android.camera3d
pm enable --user 0 com.sonymobile.addoncamera.portraitselfie
pm enable --user 0 com.android.bips
pm enable --user 0 com.android.printspooler
pm enable --user 0 com.google.android.printservice.recommendation
pm enable --user 0 com.google.mainline.telemetry
pm enable --user 0 com.qti.ltebc
