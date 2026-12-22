#!/bin/bash
# هل WorkManager بيجدول فعلًا على الجهاز؟
# ١) الـmanifest: لازم يكون فيه androidx.work.WorkManagerInitializer (بيتقرأ من الـAPK نفسه، مش pm dump).
# ٢) الشغل: بعد فتح التطبيق، لازم يكون فيه job مسجّل لليوزر بتاع التطبيق + WorkSpec فيه الشغل الدوري.
set -u
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
APK="${1:-ideora-smoke.apk}"
RC=0

echo "--- ١) الـmanifest (من الـAPK) ---"
AAPT2=$(ls "${ANDROID_HOME:-$ANDROID_SDK_ROOT}"/build-tools/*/aapt2 2>/dev/null | tail -1)
if [ -z "${AAPT2:-}" ]; then echo "HARNESS_FAILED: aapt2 مش موجود"; exit 2; fi
"$AAPT2" dump xmltree "$APK" --file AndroidManifest.xml > manifest.txt 2>/dev/null
if grep -q "androidx.work.WorkManagerInitializer" manifest.txt; then
  echo "  WORKMANAGER_INITIALIZER_PRESENT"
else
  echo "  FAIL: WORKMANAGER_INITIALIZER_MISSING (مفيش حاجة بتهيّئ WorkManager)"
  RC=1
fi

echo "--- ٢) تشغيل التطبيق ---"
adb install -r "$APK" > /dev/null 2>&1 || adb install "$APK" > /dev/null 2>&1
adb shell pm clear $PKG > /dev/null 2>&1
adb shell am start -W -n "$ACT" > /dev/null 2>&1
sleep 15

echo "--- ٣) jobs مسجّلة للـpackage ---"
adb shell dumpsys jobscheduler > jobs.txt 2>/dev/null
SCHED=$(grep -c "JOB #.*$PKG/androidx.work" jobs.txt 2>/dev/null || true)
SCHED=${SCHED:-0}
echo "  SCHEDULED_JOBS=$SCHED"
grep "JOB #.*$PKG" jobs.txt | head -5
if [ "$SCHED" -lt 1 ]; then echo "  FAIL: NO_WORK_SCHEDULED"; RC=1; fi
RAN=$(grep -c "START: .*$PKG/androidx.work" jobs.txt 2>/dev/null || true)
echo "  JOBS_STARTED=${RAN:-0}"

echo "--- ٤) الشغل الدوري في قاعدة WorkManager ---"
adb shell "run-as $PKG sqlite3 databases/androidx.work.workdb \"select worker_class_name, interval_duration, state from WorkSpec\"" > workspec.txt 2>/dev/null
cat workspec.txt
if grep -q "UpdateCheckWorker" workspec.txt; then
  echo "  UPDATE_WORKER_REGISTERED"
else
  echo "  FAIL: UPDATE_WORKER_NOT_REGISTERED (إشعارات التحديث مش مجدولة)"; RC=1
fi
if grep -q "AutoBackupWorker" workspec.txt; then echo "  BACKUP_WORKER_REGISTERED"; else echo "  WARN: BACKUP_WORKER_NOT_REGISTERED"; fi

echo "--- ٥) اللوج ---"
adb logcat -d -t 500 | grep -iE "workmanager|alread|initial" | tail -5

if [ "$RC" = 0 ]; then echo "WORKMANAGER_PASS"; else echo "WORKMANAGER_FAIL"; fi
exit $RC
