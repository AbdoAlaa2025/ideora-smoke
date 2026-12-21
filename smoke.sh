#!/bin/bash
# سموك تيست حقيقي على إيموليتور أندرويد: تثبيت → فتح → استنى التركيز → ملاحظة بنص → رجوع → لقطات.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity

adb install -r ideora-smoke.apk || { echo "INSTALL_FAIL"; exit 1; }

adb shell am start -W -n "$ACT" || { echo "START_FAIL"; exit 1; }

ok=0
for i in $(seq 1 30); do
  F=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
  echo "focus[$i]: $F"
  if echo "$F" | grep -q "$PKG"; then ok=1; break; fi
  sleep 2
done
if [ "$ok" != 1 ]; then
  echo "FOCUS_FAIL"
  adb logcat -d -t 400 | tail -120
  exit 1
fi
echo "FOCUS_OK"
sleep 5
adb exec-out screencap -p > shot1-home.png

# ملاحظة جديدة بنص من مسار المشاركة الحقيقي (ACTION_SEND) — نفس اللي المستخدم بيعمله من أي تطبيق
adb shell am start -a android.intent.action.SEND -t text/plain \
  --es android.intent.extra.TEXT "smoke 1234" -n "$ACT"
sleep 8
adb exec-out screencap -p > shot2-note.png
adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true
adb shell cat /sdcard/ui.xml > ui-note.xml 2>/dev/null || true
if grep -q "smoke 1234" ui-note.xml; then echo "TEXT_OK"; else echo "TEXT_NOT_VISIBLE"; fi

# رجوع
adb shell input keyevent 4
sleep 3
adb exec-out screencap -p > shot3-back.png

F2=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
echo "after-back: $F2"
if ! echo "$F2" | grep -q "$PKG"; then echo "APP_LEFT_FOREGROUND"; exit 1; fi

# التطبيق لسه شغال (مفيش crash)؟
PID=$(adb shell pidof "$PKG" || true)
echo "pid: $PID"
if [ -z "$PID" ]; then echo "PROCESS_DIED"; adb logcat -d -t 400 | tail -120; exit 1; fi

echo "SMOKE_PASS"
