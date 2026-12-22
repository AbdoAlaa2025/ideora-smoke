#!/bin/bash
# فحص إن جدولة WorkManager اشتغلت فعلًا على الجهاز — مش بس إن الكود بينده.
# الفحص الثابت: الـmanifest لازم يكون فيه androidx.work.WorkManagerInitializer.
# الفحص الحي: بعد فتح التطبيق، dumpsys jobscheduler لازم يبيّن الشغل المسجّل.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
APK="${1:-ideora-smoke.apk}"
RC=0

echo "--- ١) الـmanifest ---"
if adb shell pm dump $PKG 2>/dev/null | grep -q "WorkManagerInitializer"; then
  echo "  WORKMANAGER_INITIALIZER_PRESENT"
else
  echo "  FAIL: WORKMANAGER_INITIALIZER_MISSING (مفيش حاجة بتهيّئ WorkManager — getInstance هترمي IllegalStateException)"
  RC=1
fi

echo "--- ٢) تشغيل التطبيق ---"
adb install -r "$APK" > /dev/null 2>&1 || adb install "$APK" > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1
adb shell am start -W -n "$ACT" > /dev/null 2>&1
sleep 12

echo "--- ٣) الشغل المسجّل في jobscheduler ---"
adb shell dumpsys jobscheduler > jobs.txt 2>/dev/null
JOBS=$(grep -c "com.aladdinadv.ideora.debug" jobs.txt 2>/dev/null || echo 0)
echo "  IDEORA_JOB_ENTRIES=$JOBS"
grep -E "JOB #|ideora_update_check|AutoBackupWorker|UpdateCheckWorker" jobs.txt | head -8
if [ "${JOBS:-0}" -lt 1 ]; then
  echo "  FAIL: NO_WORK_SCHEDULED (التطبيق فتح ومفيش أي job مسجّل — صفر إشعارات تحديث في الخلفية)"
  RC=1
fi
if grep -q "ideora_update_check" jobs.txt; then
  echo "  UPDATE_JOB_SCHEDULED"
else
  echo "  FAIL: UPDATE_JOB_MISSING (شغل التحديث مش مسجّل)"
  RC=1
fi

echo "--- ٤) لوج التطبيق ---"
adb logcat -d -t 400 | grep -iE "workmanager|ideora" | grep -iE "already|initial|schedul" | tail -5

if [ "$RC" = 0 ]; then echo "WORKMANAGER_PASS"; else echo "WORKMANAGER_FAIL"; fi
exit $RC
