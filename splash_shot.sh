#!/bin/bash
# شاشة دخول ٢٠٢٧ على جهاز حقيقي:
#  ١) التحديث بيتركب فوق نسخة مثبتة (نفس مفتاح التوقيع) — مش تثبيت نضيف.
#  ٢) الشاشة بتظهر فعلًا وبتتشال لما التطبيق يبقى جاهز، من غير ثانية مصطنعة.
#  ٣) لقطات أثناء أول ثانية للدليل البصري.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
NEW="${1:-ideora-smoke.apk}"
OLD="${2:-ideora-smoke-old.apk}"
RC=0

echo "--- ١) التحديث يتركب فوق نسخة مثبتة ---"
adb install -r "$OLD" > /dev/null 2>&1 || adb install "$OLD" > /dev/null 2>&1
BEFORE=$(adb shell dumpsys package $PKG | tr -d '\r' | grep -m1 versionCode | sed 's/.*versionCode=\([0-9]*\).*/\1/')
echo "  المثبت قبل: versionCode=$BEFORE"
OUT=$(adb install -r "$NEW" 2>&1 | tr -d '\r')
echo "  $OUT"
if echo "$OUT" | grep -q "Success"; then
  echo "  UPGRADE_OVER_INSTALLED_OK"
else
  echo "  FAIL: UPGRADE_OVER_INSTALLED_FAILED"; RC=1
fi
AFTER=$(adb shell dumpsys package $PKG | tr -d '\r' | grep -m1 versionCode | sed 's/.*versionCode=\([0-9]*\).*/\1/')
echo "  المثبت بعد: versionCode=$AFTER"

echo "--- ٢) الشاشة تظهر وتتشال ---"
adb shell am force-stop $PKG > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1
adb logcat -c > /dev/null 2>&1
adb shell am start -W -n "$ACT" > /dev/null 2>&1
# لقطات سريعة في أول ثانية ونص — الشاشة بتتشال أول ما التطبيق يبقى جاهز
for i in 1 2 3 4 5 6; do
  adb exec-out screencap -p > "splash-$i.png" 2>/dev/null
done
sleep 4
adb logcat -d > splash.log 2>/dev/null
SHOWN=$(grep -m1 "NewYearSplash.*shown" splash.log | grep -oE "t=[0-9]+" | cut -d= -f2)
READY=$(grep -m1 "NewYearSplash.*ready" splash.log | grep -oE "t=[0-9]+" | cut -d= -f2)
HIDDEN=$(grep -m1 "NewYearSplash.*hidden" splash.log | grep -oE "t=[0-9]+" | cut -d= -f2)
echo "  shown=$SHOWN ready=$READY hidden=$HIDDEN"
if [ -z "${SHOWN:-}" ]; then
  echo "  FAIL: SPLASH_NEVER_SHOWN"; RC=1
elif [ -z "${HIDDEN:-}" ]; then
  echo "  FAIL: SPLASH_NEVER_HIDDEN (الشاشة قعدت مفتوحة — التطبيق مش بيقول إنه جاهز)"; RC=1
else
  echo "  SPLASH_SHOWN_AND_HIDDEN"
  DELTA=$((HIDDEN - SHOWN))
  echo "  SPLASH_VISIBLE_MS=$DELTA"
  if [ "$DELTA" -gt 2500 ]; then
    echo "  FAIL: SPLASH_TOO_LONG (أكتر من ٢.٥ ثانية = ثانية زيادة على فتح التطبيق)"; RC=1
  else
    echo "  NO_ADDED_OPEN_TIME"
  fi
fi
# الشاشة الرئيسية لازم تكون ظاهرة بعد اختفاء الشاشة
adb shell uiautomator dump /sdcard/after.xml > /dev/null 2>&1
adb shell cat /sdcard/after.xml > after.xml 2>/dev/null
if grep -q "الملاحظات\|＋ ملاحظة" after.xml; then echo "  HOME_AFTER_SPLASH"
elif grep -q "تخطي\|يلا نبدأ\|التالي" after.xml; then echo "  WELCOME_AFTER_SPLASH"
else echo "  FAIL: NOTHING_VISIBLE_AFTER_SPLASH"; RC=1; fi

if [ "$RC" = 0 ]; then echo "SPLASH_PASS"; else echo "SPLASH_FAIL"; fi
exit $RC
