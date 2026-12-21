#!/bin/bash
# سموك تيست حقيقي على إيموليتور أندرويد — باس واحد لكل تشغيل.
# الاستخدام: smoke.sh <tag>   (hd أو eco). المقاس بيتحدد من الـworkflow، والسكربت بيتأكد منه الأول.
set -u
TAG="${1:?tag مطلوب: hd أو eco}"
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

echo "== PASS $TAG =="
echo "  wm size: $(adb shell wm size | tr -d '\r')"
echo "  wm density: $(adb shell wm density | tr -d '\r')"
SIZE_LINE=$(adb shell wm size | tr -d '\r')
case "$TAG" in
  hd)  echo "$SIZE_LINE" | grep -q "1080x2400" || fail "WRONG_SIZE (hd لازم 1080x2400): $SIZE_LINE" ;;
  eco) echo "$SIZE_LINE" | grep -q "720x1600"  || fail "WRONG_SIZE (eco لازم 720x1600): $SIZE_LINE" ;;
esac

adb shell am force-stop $PKG > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1 || true     # أول تشغيل حقيقي: شاشة الترحيب هتظهر
adb install -r ideora-smoke.apk > /dev/null 2>&1 || adb install ideora-smoke.apk > /dev/null 2>&1
adb shell am start -W -n "$ACT" > /dev/null 2>&1

ok=0
for i in $(seq 1 30); do
  F=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus || true)
  if echo "$F" | grep -q "$PKG"; then ok=1; echo "  FOCUS_OK"; break; fi
  sleep 2
done
[ "$ok" = 1 ] || { fail "FOCUS_FAIL ($F)"; adb logcat -d -t 200 | tail -40; }
sleep 4
adb exec-out screencap -p > "shot-$TAG-1-home.png"

dump "ui-$TAG-0.xml"
for i in 1 2 3; do tap_any "ui-$TAG-0.xml" "تخطي" "التالي" || break; sleep 2; dump "ui-$TAG-0.xml"; done

if tap_any "ui-$TAG-0.xml" "＋ ملاحظة" "ملاحظة جديدة" "＋"; then
  sleep 5
  adb exec-out screencap -p > "shot-$TAG-2-editor.png"
  dump "ui-$TAG-1-editor.xml"
  # الـplaceholder لازم يبقى جوه الكارت بهامش 8dp على الأقل من الحد العلوي — كان بيتقصّ فوق الحد
  DENS=$(adb shell wm density | tr -d '\r' | grep -oE '[0-9]+' | tail -1)
  for ph in "العنوان" "اكتب هنا… استخدم # للعناوين و- للقوائم"; do
    if python3 inside.py "ui-$TAG-1-editor.xml" "$ph" "${DENS:-420}"; then
      echo "  PLACEHOLDER_INSIDE"
    else
      fail "PLACEHOLDER_OUTSIDE ($ph)"
    fi
  done
  # نضغط على حقل النص نفسه: الأول بمطابقة نص الـplaceholder كامل، وبعدها إحداثيات من مقاس الشاشة
  if ! tap_any "ui-$TAG-1-editor.xml" "اكتب هنا… استخدم # للعناوين و- للقوائم"; then
    WSIZE=$(adb shell wm size | tr -d "\r" | grep -oE "[0-9]+x[0-9]+" | tail -1)
    W=${WSIZE%x*}; H=${WSIZE#*x}
    adb shell input tap $((W/2)) $((H*35/100))
  fi
  sleep 2
  adb shell input text "smoke1234"
  sleep 3
  adb exec-out screencap -p > "shot-$TAG-3-typed.png"
  dump "ui-$TAG-2-typed.xml"
  if grep -q "smoke1234" "ui-$TAG-2-typed.xml"; then echo "  TEXT_OK"; else fail "TEXT_NOT_VISIBLE"; fi
  # عدّاد الكلمات إجباري طول ما فيه نص — كان بيختفي على المقاس الصغير
  if grep -q "كلمة" "ui-$TAG-2-typed.xml"; then echo "  COUNTER_PRESENT"; else fail "COUNTER_MISSING"; fi
  # الـplaceholder لازم يختفي أول ما يبقى فيه نص
  if grep -q "اكتب هنا" "ui-$TAG-2-typed.xml"; then fail "PLACEHOLDER_STILL_VISIBLE"; else echo "  PLACEHOLDER_HIDDEN"; fi
  # ممنوع أي نص شبح (placeholder) يفضل ظاهر مع نص المستخدم — عنوان أو نص
  if grep -qE 'text="[^"]*(العنوان|اكتب هنا)[^"]*"' "ui-$TAG-2-typed.xml"; then
    fail "GHOST_TEXT_VISIBLE"
  else
    echo "  NO_GHOST_TEXT"
  fi

  # نص طويل (٣ سطور وأكتر) + العنوان — لقطة لازم تبان كاملة من غير قصّ
  adb shell input keyevent 66; adb shell input text "second line"; adb shell input keyevent 66; adb shell input text "third line here"
  sleep 3
  adb exec-out screencap -p > "shot-$TAG-5-longtext.png"
  dump "ui-$TAG-4-longtext.xml"
  if grep -q "third line here" "ui-$TAG-4-longtext.xml"; then echo "  LONG_TEXT_OK"; else fail "LONG_TEXT_NOT_VISIBLE"; fi

  adb shell input keyevent 4; sleep 2; adb shell input keyevent 4; sleep 4
  adb exec-out screencap -p > "shot-$TAG-4-home.png"
  dump "ui-$TAG-3-home.xml"
  if grep -q "smoke1234" "ui-$TAG-3-home.xml"; then echo "  NOTE_SAVED_ON_HOME"; else fail "NOTE_NOT_ON_HOME"; fi
else
  fail "NO_NEW_NOTE_BUTTON"
fi

PID=$(adb shell pidof $PKG || true)
if [ -z "$PID" ]; then fail "PROCESS_DIED"; adb logcat -d -t 200 | tail -40; fi

# فحص نصوص الواجهة الأساسية — إجباري
dump "ui-$TAG-texts.xml"
for t in "الملاحظات" "＋ ملاحظة" "ترتيب:" "آخر تعديل" "الإنشاء" "العنوان" "الأسبوع ده" "كمّل من حيث ما وقفت"; do
  if grep -qF "$t" "ui-$TAG-texts.xml"; then echo "  TEXT_PRESENT: $t"; else fail "TEXT_MISSING: $t"; fi
done

if [ "$FAILED" != 0 ]; then echo "SMOKE_FAIL ($TAG)"; exit 1; fi
echo "SMOKE_PASS ($TAG)"
