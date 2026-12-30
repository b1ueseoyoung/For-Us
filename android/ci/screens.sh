#!/bin/sh
# 켜져 있는 에뮬레이터에 앱을 깔고 화면 검사를 돌린다. 찍은 화면은 $1/shots 에 남는다. 나머지는 검사를 고르는 값이다 (예: -e class com.b1ueseoyoung.forus.ScreenTest#chat)
set -u
cd "$(dirname "$0")/.."
out=$1; shift
adb shell settings put secure show_ime_with_hard_keyboard 1
adb shell settings put system screen_off_timeout 1800000
adb install -r -g app/build/outputs/apk/debug/app-debug.apk && adb install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk || exit 1
adb shell cmd locale set-app-locales com.b1ueseoyoung.forus --locales ko-KR || true
adb logcat -c
adb shell am instrument -w "$@" com.b1ueseoyoung.forus.test/androidx.test.runner.AndroidJUnitRunner | tee "$out/screens.log"
adb logcat -d -b crash > "$out/crash.log"
adb logcat -d "*:E" | tail -400 > "$out/errors.log"
adb pull /sdcard/Android/data/com.b1ueseoyoung.forus/files/shots "$out/shots" > /dev/null
ls "$out/shots" | wc -l
grep -q "^OK (" "$out/screens.log"
