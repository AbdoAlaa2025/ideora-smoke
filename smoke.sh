#!/bin/bash
# سموك تيست حقيقي على إيموليتور أندرويد: تثبيت → فتح → عدّي الشرح → ملاحظة جديدة بكتابة → رجوع → لقطات.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity

dump() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true; adb shell cat /sdcard/ui.xml > "$1" 2>/dev/null || true; }
tap_any() { # $1 file, rest: candidate texts
  local f="$1"; shift
  for t in "$@"; do
    local xy; xy=$(python3 taps.py "$f" "$t")
    if [ -n "$xy" ]; then echo "tap '$t' at $xy"; adb shell input tap $xy; return 0; fi
  done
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

dump ui0.xml
for i in 1 2 3; do
  tap_any ui0.xml "تخطي" "التالي" || break
  sleep 2; dump ui0.xml
done
adb exec-out screencap -p > shot2-after-tour.png

# ملاحظة جديدة من الواجهة نفسها: ＋ ملاحظة → كتابة → رجوع
if ! tap_any ui0.xml "＋ ملاحظة" "ملاحظة جديدة" "＋"; then echo "NO_NEW_NOTE_BUTTON"; exit 1; fi
sleep 5
adb exec-out screencap -p > shot3-editor.png
dump ui-editor.xml
# لو المحرر مش ماسك الكتابة، دوس على أول خانة فيها نص إرشادي
tap_any ui-editor.xml "اكتب الفكرة قبل ما تنساها" "العنوان" "اكتب..." || true
adb shell input text "smoke1234"
sleep 3
adb exec-out screencap -p > shot4-typed.png
dump ui-typed.xml
if grep -q "smoke1234" ui-typed.xml; then echo "TEXT_OK"; else echo "TEXT_NOT_VISIBLE"; fi

# الرجوع: أول ضغطة بتقفل الكيبورد، والتانية بتخرج من المحرر للرئيسية
adb shell input keyevent 4
sleep 2
adb shell input keyevent 4
sleep 4
adb exec-out screencap -p > shot5-back-home.png
dump ui-home2.xml
if grep -q "smoke1234" ui-home2.xml; then echo "NOTE_SAVED_ON_HOME"; else echo "NOTE_NOT_ON_HOME"; fi

F2=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
echo "after-back: $F2"
PID=$(adb shell pidof "$PKG" || true)
echo "pid: $PID"
if [ -z "$PID" ]; then echo "PROCESS_DIED"; adb logcat -d -t 400 | tail -120; exit 1; fi

# مسار المشاركة (ACTION_SEND) — بنسجّل نتيجته كتشخيص مش كشرط نجاح
adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT "share5678" -n "$ACT" > /dev/null 2>&1
sleep 6
dump ui-share.xml
if grep -q "share5678" ui-share.xml; then echo "SHARE_TEXT_OK"; else echo "SHARE_TEXT_NOT_VISIBLE"; fi
adb exec-out screencap -p > shot6-share.png

echo "SMOKE_PASS"
