#!/usr/bin/env bash
# Runs inside the Android emulator. Installs the x86_64 APK, plays the radio and records evidence.
set -u
OUT=ci-out
mkdir -p $OUT
PKG=com.belal.quran_app
APK=$(ls build/app/outputs/flutter-apk/app-x86_64-release.apk)
adb wait-for-device
adb shell getprop ro.build.version.sdk > $OUT/sdk.txt
adb install -r "$APK" > $OUT/install.txt 2>&1
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS > $OUT/grant.txt 2>&1
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > $OUT/launch.txt 2>&1
sleep 10
adb exec-out screencap -p > $OUT/01_home.png
SIZE=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1)
W=${SIZE%x*}; H=${SIZE#*x}
X=$((W / 2)); Y=$((H * 787 / 1000))
echo "screen $W x $H tap $X $Y" > $OUT/tap.txt
adb shell input tap $X $Y
sleep 20
adb exec-out screencap -p > $OUT/02_after_play.png
adb shell dumpsys notification --noredact > $OUT/dumpsys_notification.txt 2>&1
adb shell dumpsys media_session > $OUT/dumpsys_media_session.txt 2>&1
adb shell dumpsys activity services $PKG > $OUT/dumpsys_services.txt 2>&1
adb shell cmd statusbar expand-notifications
sleep 3
adb exec-out screencap -p > $OUT/03_shade.png
adb shell input keyevent KEYCODE_HOME
sleep 2
adb shell cmd statusbar expand-notifications
sleep 3
adb exec-out screencap -p > $OUT/04_shade_app_in_background.png
adb logcat -d > $OUT/logcat.txt 2>&1
{
  echo "## Emulator result"
  echo "Android SDK: $(cat $OUT/sdk.txt)"
  echo "install: $(cat $OUT/install.txt | tr '\n' ' ')"
  echo "tap: $(cat $OUT/tap.txt)"
  echo
  echo "### Notifications from $PKG"
  if grep -q "pkg=$PKG" $OUT/dumpsys_notification.txt; then echo "FOUND a notification record for $PKG"; else echo "NO notification record for $PKG"; fi
  grep -n -A12 "pkg=$PKG" $OUT/dumpsys_notification.txt | head -60
  echo
  echo "### Foreground service"
  grep -n -iE "isForeground|foregroundServiceType|AudioService" $OUT/dumpsys_services.txt | head -20
  echo
  echo "### Media session"
  grep -n -iE "state=PlaybackState|package=$PKG|active=" $OUT/dumpsys_media_session.txt | head -20
  echo
  echo "### Errors in logcat"
  grep -iE "FATAL|AndroidRuntime|Invalid notification|small icon|NotificationService.*$PKG|ExoPlayer|PlayerException|CLEARTEXT" $OUT/logcat.txt | head -40
} > $OUT/summary.md
cat $OUT/summary.md
