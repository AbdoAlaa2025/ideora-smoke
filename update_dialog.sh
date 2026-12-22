#!/bin/bash
# فحص ديالوج التحديث: لازم يظهر كنص عربي مفهوم، وبعدها بيتقفل عشان باقي الفحوص تكمل.
# ممنوع يظهر JSON خام أو أقواس أو علامات تنصيص أو مفاتيح إنجليزية (version_code/app_name).
# الاستخدام: bash update_dialog.sh <ui.xml>   → exit 0 لو مفيش ديالوج أو الديالوج سليم ومتقفل، exit 1 لو نصه خربان.
set -u
F="${1:?xml مطلوب}"
RC=0
if ! grep -qE 'text="(تحديث متاح|التحديث جاهز|لسه على بيانات الموبايل|تنزيل الملف الكامل|إذن التثبيت)' "$F" 2>/dev/null; then
  exit 0
fi
echo "  UPDATE_DIALOG_SEEN"
BAD=$(grep -oE 'text="[^"]*(&quot;|\{|version_code|app_name)[^"]*"' "$F" 2>/dev/null | head -3)
if [ -n "$BAD" ]; then
  echo "  FAIL: UPDATE_DIALOG_RAW_TEXT"
  printf '%s\n' "$BAD" | cut -c1-160 | sed 's/^/    /'
  RC=1
else
  echo "  UPDATE_DIALOG_TEXT_OK"
fi
# لازم يبقى فيه عنوان + سطر شرح عربي
grep -qE 'text="تحديث متاح' "$F" || { echo "  FAIL: UPDATE_DIALOG_NO_TITLE"; RC=1; }
XY=$(python3 taps.py "$F" "لاحقاً" 2>/dev/null)
if [ -n "$XY" ]; then
  adb shell input tap $XY; sleep 2; echo "  UPDATE_DIALOG_DISMISSED"
else
  echo "  FAIL: UPDATE_DIALOG_NO_DISMISS_BUTTON"; RC=1
fi
exit $RC
