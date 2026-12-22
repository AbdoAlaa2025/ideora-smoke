#!/bin/bash
# فحص أرقام عربية-هندية على كل شاشات الدرج + RTL على عناوين الدرج المرجعية.
set -u
TAG="${1:?tag}"
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
FAILED=0
dump() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true; adb shell cat /sdcard/ui.xml > "$1" 2>/dev/null || true; }
fail() { echo "  FAIL: $1"; FAILED=1; }
tap_desc() { local xy; xy=$(python3 taps.py "$1" "$2" 2>/dev/null); [ -n "$xy" ] && adb shell input tap $xy; }
SIZE=$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1)
W=$(echo "$SIZE" | cut -dx -f1)
H=$(echo "$SIZE" | cut -dx -f2)

# عنوان الشاشة المتوقّع ≠ اسم عنصر الدرج دايمًا (الفحص بيدوّر على العنوان مش على اسم العنصر)
title_for() {
  case "$1" in
    "الرئيسية") echo "فكرة" ;;
    "البحث") echo "ابحث في الملاحظات والمهام" ;;
    "المراجعة") echo "مراجعة" ;;
    "الإحصاءات") echo "إحصاءات" ;;
    "الخزنة المشفرة") echo "الخزنة السرية" ;;
    *) echo "$1" ;;
  esac
}

SCREENS="الرئيسية ملاحظات|صندوق الأفكار المهام التذكيرات التقويم البحث التركيز المراجعة التصنيفات الإحصاءات الأرشيف الخزنة المشفرة"

echo "== ARABIC UI $TAG (width $W) =="
adb shell am force-stop $PKG > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1 || true
adb install -r ideora-smoke.apk > /dev/null 2>&1 || true
adb shell am start -W -n "$ACT" > /dev/null 2>&1
sleep 6
dump "aui-$TAG-0.xml"
for i in 1 2 3; do tap_desc "aui-$TAG-0.xml" "تخطي"; sleep 2; dump "aui-$TAG-0.xml"; done

# الدرج نفسه + RTL على العناوين المرجعية
tap_desc "aui-$TAG-0.xml" "القائمة"; sleep 3
dump "aui-$TAG-drawer.xml"
adb exec-out screencap -p > "aui-$TAG-drawer.png"
python3 arabic_ui.py "aui-$TAG-drawer.xml" "$W" "الرئيسية,ملاحظات,المهام,التذكيرات,التقويم,البحث" && echo "  DRAWER_OK" || fail "DRAWER_BAD"
adb shell input keyevent 4; sleep 2

# كل شاشة: أرقام بس (RTL مش مقيس هنا — بيتقاس على الدرج)
# ملاحظة: أي شاشة مش بتتفتح = FAIL، مش SKIP. الفحص اللي بيعدّي وهو مش شايف حاجة أسوأ من مفيش فحص.
# «التصنيفات» مش شاشة: هي عنوان قسم جوه الدرج (AppRoot.kt:246 Text + «＋ جديد» و«تعديل»)،
# فالنقر عليها ما بيعملش تنقل والدرج بيفضل مفتوح — كانت بتطلع DRAWER_STUCK_OPEN كاذبة.
for S in "الرئيسية" "ملاحظات" "صندوق الأفكار" "المهام" "التذكيرات" "التقويم" "البحث" "التركيز" "المراجعة" "الإحصاءات" "الأرشيف" "الخزنة المشفرة"; do
  # حالة نظيفة قبل كل شاشة: force-stop + start (am start لوحده مش بيرجّع الشاشة للرئيسية)
  adb shell am force-stop $PKG > /dev/null 2>&1
  adb shell am start -W -n "$ACT" > /dev/null 2>&1
  sleep 4
  dump "aui-$TAG-cur.xml"
  # ديالوج التحديث ممكن يطلع بعد كل start — نصه يتفحص ويتقفل قبل أي تنقل
  if bash update_dialog.sh "aui-$TAG-cur.xml"; then :; else fail "UPDATE_DIALOG_BAD ($S)"; fi
  dump "aui-$TAG-cur.xml"
  tap_desc "aui-$TAG-cur.xml" "القائمة"; sleep 3
  dump "aui-$TAG-drawer2.xml"
  if ! grep -q "الرئيسية" "aui-$TAG-drawer2.xml"; then
    # فشل هيكلي: مش ٩ أعراض، عيب واحد — نبلّغ ونقفل
    echo "  FAIL: DRAWER_NOT_OPEN_FOR: $S"
    echo "STRUCTURAL_FAIL: الدرج مش بيفتح عند «$S» — الرن بيتوقف هنا"
    echo "ARABIC_UI_FAIL ($TAG)"
    exit 1
  fi
  if ! tap_desc "aui-$TAG-drawer2.xml" "$S"; then
    # العنصر ممكن يكون تحت في الدرج — نسكرول مرة ونحاول تاني
    adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/3)) 300; sleep 2
    dump "aui-$TAG-drawer2.xml"
    if ! tap_desc "aui-$TAG-drawer2.xml" "$S"; then
      echo "  FAIL: SCREEN_ENTRY_MISSING: $S (بعد سكرول الدرج)"
      echo "    نصوص الدرج: $(grep -oE 'text="[^"]{2,40}"' "aui-$TAG-drawer2.xml" | head -8 | tr '\n' ' ')"
      adb shell input keyevent 4; continue
    fi
  fi
  sleep 4
  SAFE=$(echo "$S" | tr ' |' '__')
  dump "aui-$TAG-$SAFE.xml"
  # الدرج لازم يكون اتقفل بعد التنقل — لو لسه مفتوح الحالة اتلخبطت
  if grep -q "التذكيرات" "aui-$TAG-$SAFE.xml" && grep -q "التقويم" "aui-$TAG-$SAFE.xml" && grep -q "البحث" "aui-$TAG-$SAFE.xml"; then
    adb shell input keyevent 4; sleep 2
    dump "aui-$TAG-$SAFE.xml"
    if grep -q "التذكيرات" "aui-$TAG-$SAFE.xml" && grep -q "التقويم" "aui-$TAG-$SAFE.xml"; then
      echo "  FAIL: DRAWER_STUCK_OPEN: $S (dump=aui-$TAG-$SAFE.xml و aui-$TAG-drawer2.xml)"
      echo "STRUCTURAL_FAIL: الدرج فضل مفتوح بعد «$S» — الرن بيتوقف هنا"
      echo "ARABIC_UI_FAIL ($TAG)"
      exit 1
    fi
  fi
  adb exec-out screencap -p > "aui-$TAG-$SAFE.png"
  # لازم الشاشة تكون هي المتوقعة فعلًا — مش بس «حاجة مفتوحة»
  # أي نص شكله مفتاح ترجمة (xxx.yyy_zzz) ظاهر للمستخدم = عيب
  if grep -qE 'text="[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*"' "aui-$TAG-$SAFE.xml"; then fail "RAW_KEY_VISIBLE: $S"; fi
  WANT=$(title_for "$S")
  if grep -qF "$WANT" "aui-$TAG-$SAFE.xml"; then
    echo "  TITLE_OK: $S ($WANT)"
  else
    echo "  FAIL: WRONG_SCREEN: $S (متوقع «$WANT» — dump=aui-$TAG-$SAFE.xml)"
    echo "    نصوص الشاشة: $(grep -oE 'text="[^"]{2,40}"' "aui-$TAG-$SAFE.xml" | head -6 | tr '\n' ' ')"
    FAILED=1
  fi
  if python3 arabic_ui.py "aui-$TAG-$SAFE.xml" "$W"; then echo "  SCREEN_OK: $S"; else fail "SCREEN_DIGITS: $S"; fi
done

# حارس اللقطات المتطابقة: لو لقطتين بنفس البصمة، الرن كله فاشل (الشاشة مش بتتغيّر)
DUPS=$(md5sum aui-$TAG-*.png 2>/dev/null | awk '{print $1}' | sort | uniq -d | wc -l)
if [ "$DUPS" != "0" ]; then fail "DUPLICATE_SCREENSHOTS ($DUPS)"; fi

[ "$FAILED" = 0 ] && echo "ARABIC_UI_PASS ($TAG)" || echo "ARABIC_UI_FAIL ($TAG)"
exit $FAILED
