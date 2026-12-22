#!/bin/bash
# فحص واجهة عربي على شاشات مش المحرر: القائمة (الدرج) + الإعدادات + البحث.
set -u
TAG="${1:?tag}"
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
FAILED=0
dump() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || true; adb shell cat /sdcard/ui.xml > "$1" 2>/dev/null || true; }
fail() { echo "  FAIL: $1"; FAILED=1; }
tap_desc() { local xy; xy=$(python3 taps.py "$1" "$2" 2>/dev/null); [ -n "$xy" ] && adb shell input tap $xy && echo "  tap '$2' at $xy"; }
W=$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1 | cut -dx -f1)

echo "== ARABIC UI $TAG (width $W) =="
adb shell am force-stop $PKG > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1 || true
adb install -r ideora-smoke.apk > /dev/null 2>&1 || true
adb shell am start -W -n "$ACT" > /dev/null 2>&1
sleep 6
dump "aui-$TAG-0.xml"
for i in 1 2 3; do tap_desc "aui-$TAG-0.xml" "تخطي" > /dev/null; sleep 2; dump "aui-$TAG-0.xml"; done

# الدرج
tap_desc "aui-$TAG-0.xml" "القائمة"
sleep 3
dump "aui-$TAG-1-drawer.xml"
adb exec-out screencap -p > "aui-$TAG-1-drawer.png"
python3 arabic_ui.py "aui-$TAG-1-drawer.xml" "$W" "الرئيسية,ملاحظات,المهام,التذكيرات,التقويم,البحث" && echo "  DRAWER_UI_OK" || fail "DRAWER_UI_BAD"

# البحث (من الدرج)
if tap_desc "aui-$TAG-1-drawer.xml" "البحث"; then
  sleep 4
  dump "aui-$TAG-3-search.xml"
  adb exec-out screencap -p > "aui-$TAG-3-search.png"
  python3 arabic_ui.py "aui-$TAG-3-search.xml" "$W" && echo "  SEARCH_UI_OK" || fail "SEARCH_UI_BAD"
  adb shell input keyevent 4; sleep 2
else
  fail "SEARCH_ENTRY_NOT_FOUND"
fi

# الإعدادات (من «كل الأدوات» في الرئيسية لو موجود)
if tap_desc "aui-$TAG-0.xml" "كل الأدوات"; then
  sleep 4
  dump "aui-$TAG-2-settings.xml"
  adb exec-out screencap -p > "aui-$TAG-2-settings.png"
  python3 arabic_ui.py "aui-$TAG-2-settings.xml" "$W" && echo "  SETTINGS_UI_OK" || fail "SETTINGS_UI_BAD"
  adb shell input keyevent 4; sleep 2
else
  fail "SETTINGS_ENTRY_NOT_FOUND"
fi

[ "$FAILED" = 0 ] && echo "ARABIC_UI_PASS ($TAG)" || echo "ARABIC_UI_FAIL ($TAG)"
exit $FAILED
