#!/bin/bash
# سموك تيست حقيقي على إيموليتور أندرويد، على مقاسين: موبايل عادي وموبايل اقتصادي.
# كل باس: تثبيت/تصفير بيانات → فتح → استنى التركيز → عدّي الترحيب → ملاحظة جديدة بكتابة → رجوع →
#          الملاحظة في الرئيسية → فحص نصوص الواجهة (بيفشل الرن لو نص ناقص) → لقطات.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
FAILED=0

dump() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true; adb shell cat /sdcard/ui.xml > "$1" 2>/dev/null || true; }
tap_any() {
  local f="$1"; shift
  for t in "$@"; do
    local xy; xy=$(python3 taps.py "$f" "$t")
    if [ -n "$xy" ]; then echo "  tap '$t' at $xy"; adb shell input tap $xy; return 0; fi
  done
  return 1
}
fail() { echo "  FAIL: $1"; FAILED=1; }

run_pass() {
  SIZE="$1"; DENSITY="$2"; TAG="$3"
  echo "== PASS $TAG ($SIZE @ ${DENSITY}dpi) =="
  adb shell wm size "$SIZE" > /dev/null 2>&1
  adb shell wm density "$DENSITY" > /dev/null 2>&1
  adb shell settings put system font_scale 1.0 > /dev/null 2>&1
  sleep 3

  adb shell am force-stop $PKG > /dev/null 2>&1
  adb shell pm clear $PKG > /dev/null 2>&1 || true   # أول تشغيل حقيقي: شاشة الترحيب هتظهر
  adb install -r ideora-smoke.apk > /dev/null 2>&1 || adb install ideora-smoke.apk > /dev/null 2>&1
  adb shell am start -W -n "$ACT" > /dev/null 2>&1

  ok=0
  for i in $(seq 1 30); do
    F=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
    if echo "$F" | grep -q "$PKG"; then ok=1; echo "  FOCUS_OK"; break; fi
    sleep 2
  done
  [ "$ok" = 1 ] || { fail "FOCUS_FAIL ($F)"; adb logcat -d -t 200 | tail -40; return; }
  sleep 4
  adb exec-out screencap -p > "shot-$TAG-1-home.png"

  dump "ui-$TAG-0.xml"
  for i in 1 2 3; do tap_any "ui-$TAG-0.xml" "تخطي" "التالي" || break; sleep 2; dump "ui-$TAG-0.xml"; done

  # ملاحظة جديدة من الواجهة: ＋ ملاحظة → كتابة → رجوع
  if tap_any "ui-$TAG-0.xml" "＋ ملاحظة" "ملاحظة جديدة" "＋"; then
    sleep 5
    adb exec-out screencap -p > "shot-$TAG-2-editor.png"
    dump "ui-$TAG-1-editor.xml"
    tap_any "ui-$TAG-1-editor.xml" "اكتب الفكرة قبل ما تنساها" "العنوان" "اكتب..." || true
    adb shell input text "smoke1234"
    sleep 3
    adb exec-out screencap -p > "shot-$TAG-3-typed.png"
    dump "ui-$TAG-2-typed.xml"
    if grep -q "smoke1234" "ui-$TAG-2-typed.xml"; then echo "  TEXT_OK"; else fail "TEXT_NOT_VISIBLE"; fi

    adb shell input keyevent 4; sleep 2; adb shell input keyevent 4; sleep 4
    adb exec-out screencap -p > "shot-$TAG-4-home.png"
    dump "ui-$TAG-3-home.xml"
    if grep -q "smoke1234" "ui-$TAG-3-home.xml"; then echo "  NOTE_SAVED_ON_HOME"; else fail "NOTE_NOT_ON_HOME"; fi
  else
    fail "NO_NEW_NOTE_BUTTON"
  fi

  F2=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
  PID=$(adb shell pidof $PKG || true)
  if [ -z "$PID" ]; then fail "PROCESS_DIED"; adb logcat -d -t 200 | tail -40; fi

  # فحص نصوص الواجهة الأساسية — خطوة إجبارية
  dump "ui-$TAG-texts.xml"
  for t in "الملاحظات" "＋ ملاحظة" "ترتيب:" "آخر تعديل" "الإنشاء" "العنوان" "الأسبوع ده" "كمّل من حيث ما وقفت"; do
    if grep -qF "$t" "ui-$TAG-texts.xml"; then echo "  TEXT_PRESENT: $t"; else fail "TEXT_MISSING: $t"; fi
  done
  echo "  pass done ($TAG)"
}

run_pass 1080x2400 420 hd
run_pass 720x1600 320 eco

if [ "$FAILED" != 0 ]; then echo "SMOKE_FAIL"; exit 1; fi
echo "SMOKE_PASS"
