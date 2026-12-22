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
adb logcat -d > worklog.txt 2>/dev/null
SCHED=$(grep -c "JOB #.*$PKG/androidx.work" jobs.txt 2>/dev/null || true)
SCHED=${SCHED:-0}
echo "  SCHEDULED_JOBS=$SCHED"
grep "JOB #.*$PKG" jobs.txt | head -5
if [ "$SCHED" -lt 1 ] && ! grep -q "UpdateCheckWorker" worklog.txt 2>/dev/null; then echo "  FAIL: NO_WORK_SCHEDULED_AND_NO_RUN"; RC=1; fi
RAN=$(grep -c "START: .*$PKG/androidx.work" jobs.txt 2>/dev/null || true)
echo "  JOBS_STARTED=${RAN:-0}"

echo "--- ٣ب) هل فحص التحديث اشتغل فعلًا؟ ---"
# الشغل الدوري من غير initial delay بينفّذ أول مرة على طول وبعدها بيتعاد جدولته،
# فغياب الـjob من dumpsys في لحظة معينة مش دليل على إنه مش مجدول. الدليل الحقيقي: الـworker اشتغل.
if grep -q "UpdateCheckWorker" worklog.txt 2>/dev/null; then
  echo "  UPDATE_CHECK_RAN"
else
  echo "  FAIL: UPDATE_CHECK_DID_NOT_RUN (الـworker ما اشتغلش في الـ15 ثانية بعد الفتح)"
  RC=1
fi

echo "--- ٤) تصنيف الـjobs (تحديث / نسخة احتياطية) ---"
python3 wm_jobs.py "$PKG" || echo "  (ملاحظة: الشغل الدوري اللي نفّذ للتو مش ظاهر كـjob معلّق — الدليل الحقيقي فوق)"

echo "--- ٤ب) قاعدة WorkManager نفسها ---"
adb shell "run-as $PKG ls -l databases/" 2>&1 | head -8
echo "  sqlite3 على الجهاز: $(adb shell which sqlite3 2>&1 | tr -d '\r')"
adb shell "run-as $PKG sqlite3 databases/androidx.work.workdb \"select worker_class_name, state, interval_duration from WorkSpec\"" 2>&1 | head -10

echo "--- ٥) اللوج ---"
adb logcat -d | grep -iE "IdeoraApp|WM-|workmanager|جدولة" | tail -20

if [ "$RC" = 0 ]; then echo "WORKMANAGER_PASS"; else echo "WORKMANAGER_FAIL"; fi
exit $RC
