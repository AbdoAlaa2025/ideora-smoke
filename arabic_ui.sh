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
W=$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1 | cut -dx -f1)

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
for S in "الرئيسية" "ملاحظات" "صندوق الأفكار" "المهام" "التذكيرات" "التقويم" "البحث" "التركيز" "المراجعة" "التصنيفات" "الإحصاءات" "الأرشيف" "الخزنة المشفرة"; do
  # نرجّع التطبيق للمقدمة بدل زرار الرجوع (الرجوع من الرئيسية بيقفل التطبيق)
  adb shell am start -n "$ACT" > /dev/null 2>&1; sleep 2
  dump "aui-$TAG-cur.xml"
  tap_desc "aui-$TAG-cur.xml" "القائمة"; sleep 3
  dump "aui-$TAG-drawer2.xml"
  if ! grep -q "الرئيسية" "aui-$TAG-drawer2.xml"; then fail "DRAWER_NOT_OPEN_FOR: $S"; continue; fi
  if ! tap_desc "aui-$TAG-drawer2.xml" "$S"; then fail "SCREEN_ENTRY_MISSING: $S"; adb shell input keyevent 4; continue; fi
  sleep 4
  SAFE=$(echo "$S" | tr ' |' '__')
  dump "aui-$TAG-$SAFE.xml"
  adb exec-out screencap -p > "aui-$TAG-$SAFE.png"
  # لازم الشاشة تكون هي المتوقعة فعلًا — مش بس «حاجة مفتوحة»
  if grep -qF "$S" "aui-$TAG-$SAFE.xml"; then echo "  TITLE_OK: $S"; else fail "WRONG_SCREEN: $S"; fi
  if python3 arabic_ui.py "aui-$TAG-$SAFE.xml" "$W"; then echo "  SCREEN_OK: $S"; else fail "SCREEN_DIGITS: $S"; fi
done

# حارس اللقطات المتطابقة: لو لقطتين بنفس البصمة، الرن كله فاشل (الشاشة مش بتتغيّر)
DUPS=$(md5sum aui-$TAG-*.png 2>/dev/null | awk '{print $1}' | sort | uniq -d | wc -l)
if [ "$DUPS" != "0" ]; then fail "DUPLICATE_SCREENSHOTS ($DUPS)"; fi

[ "$FAILED" = 0 ] && echo "ARABIC_UI_PASS ($TAG)" || echo "ARABIC_UI_FAIL ($TAG)"
exit $FAILED
