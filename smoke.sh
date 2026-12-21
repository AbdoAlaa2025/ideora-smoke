#!/bin/bash
# سموك تيست حقيقي على إيموليتور أندرويد: تثبيت → فتح → استنى التركيز → عدّي الشرح → ملاحظة بنص → رجوع → لقطات.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity

dump() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true; adb shell cat /sdcard/ui.xml > "$1" 2>/dev/null || true; }
tap_text() { # $1 = file, $2 = text
  local xy; xy=$(python3 taps.py "$1" "$2")
  if [ -n "$xy" ]; then echo "tap '$2' at $xy"; adb shell input tap $xy; return 0; fi
  return 1
}

adb install -r ideora-smoke.apk || { echo "INSTALL_FAIL"; exit 1; }
adb shell am start -W -n "$ACT" || { echo "START_FAIL"; exit 1; }

ok=0
for i in $(seq 1 30); do
  F=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
  echo "focus[$i]: $F"
  if echo "$F" | grep -q "$PKG"; then ok=1; break; fi
  sleep 2
done
if [ "$ok" != 1 ]; then echo "FOCUS_FAIL"; adb logcat -d -t 400 | tail -120; exit 1; fi
echo "FOCUS_OK"
sleep 4
adb exec-out screencap -p > shot1-home.png

# أول تشغيل: فيه شاشة شرح — بنعدّيها من زرار «تخطي» (أو «التالي») بدل ما نضغط إحداثيات ثابتة
dump ui0.xml
for i in 1 2 3; do
  if tap_text ui0.xml "تخطي"; then sleep 2; dump ui0.xml; continue; fi
  if tap_text ui0.xml "التالي"; then sleep 2; dump ui0.xml; continue; fi
  break
done
adb exec-out screencap -p > shot2-after-tour.png

# ملاحظة جديدة بنص من مسار المشاركة الحقيقي (ACTION_SEND) — نفس اللي المستخدم بيعمله من أي تطبيق
adb shell am start -a android.intent.action.SEND -t text/plain \
  --es android.intent.extra.TEXT "smoke 1234" -n "$ACT"
sleep 8
adb exec-out screencap -p > shot3-note.png
dump ui-note.xml
if grep -q "smoke 1234" ui-note.xml; then echo "TEXT_OK"; else echo "TEXT_NOT_VISIBLE"; fi

adb shell input keyevent 4
sleep 3
adb exec-out screencap -p > shot4-back.png

F2=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
echo "after-back: $F2"
PID=$(adb shell pidof "$PKG" || true)
echo "pid: $PID"
if [ -z "$PID" ]; then echo "PROCESS_DIED"; adb logcat -d -t 400 | tail -120; exit 1; fi
echo "SMOKE_PASS"
