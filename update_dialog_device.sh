#!/bin/bash
# ديالوج التحديث على جهاز حقيقي: نركّب نسخة أقدم (vc91) والفيد على 92، ونتأكد إن الديالوج
# ظهر فعلًا، ونطبع نصه الحقيقي، ونشغّل الحرس عليه. أي واحدة تفشل = exit غير صفري.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
APK="${1:-ideora-smoke-old.apk}"

adb install -r "$APK" || { echo "HARNESS_FAILED: تركيب النسخة القديمة فشل"; exit 1; }
adb shell pm clear $PKG > /dev/null 2>&1
adb shell am start -W -n "$ACT" > /dev/null 2>&1

SEEN=0
for i in 1 2 3 4 5 6; do
  sleep 5
  adb shell uiautomator dump /sdcard/ud.xml > /dev/null 2>&1
  adb shell cat /sdcard/ud.xml > ui-dialog.xml 2>/dev/null
  if grep -q 'text="تحديث متاح' ui-dialog.xml 2>/dev/null; then SEEN=1; break; fi
done
adb exec-out screencap -p > update-dialog.png
if [ ! -s ui-dialog.xml ] || ! grep -q "<hierarchy" ui-dialog.xml; then
  echo "HARNESS_FAILED: الـdump فاضي/مكسور"; exit 2
fi
echo "--- نص الشاشة الحقيقي ---"
python3 -c "import re;s=open('ui-dialog.xml',encoding='utf-8').read();[print('TEXT:',t) for t in re.findall(r'text=\"([^\"]+)\"',s)]"
if [ "$SEEN" != 1 ]; then
  echo "FAIL: UPDATE_DIALOG_NOT_SHOWN (نسخة vc91 شغالة والفيد على 92 وما ظهرش ديالوج)"
  exit 1
fi
echo "UPDATE_DIALOG_SHOWN"
bash update_dialog.sh ui-dialog.xml || exit 1
echo "UPDATE_DIALOG_DEVICE_PASS"
