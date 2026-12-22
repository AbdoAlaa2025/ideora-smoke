#!/bin/bash
# فحص البحث العربي: يشغّل الاختبارات، يسحب سطور التشخيص من الجهاز، ويطبع سطر نتيجة واحد.
# ملاحظة: مشغّل المحاكي بينفّذ كل سطر لوحده، فكل المنطق هنا في ملف واحد بدل سطور متعددة في الـworkflow.
set -u
PKG=com.aladdinadv.ideora.debug
TESTPKG=com.aladdinadv.ideora.debug.test
RUNNER=androidx.test.runner.AndroidJUnitRunner
CLASS=com.aladdinadv.ideora.SearchArabicUiTest

adb install -r ideora-smoke.apk > /dev/null 2>&1
adb install -r ideora-smoke-test.apk > /dev/null 2>&1

adb shell am instrument -w -e class "$CLASS" "$TESTPKG/$RUNNER" > instr.txt 2>&1
RC=$?
cat instr.txt

echo "===== DIAGNOSTICS ====="
MISSING=""
for f in search-save search-back search-notitle search-save-back search-early search-nomatch search-perf500; do
  echo "--- $f ---"
  OUT=$(adb shell run-as "$PKG" cat "files/$f.txt" 2>/dev/null | tr -d '\r')
  if [ -z "$OUT" ]; then
    echo "MISSING $f"
    MISSING="$MISSING $f"
  else
    echo "$OUT"
  fi
done

echo "===== DB ====="
DB=$(adb shell run-as "$PKG" ls databases 2>/dev/null | tr -d '\r' | grep -m1 '\.db$')
echo "db_file=${DB:-none}"
if [ -n "$DB" ]; then
  echo "tables:"; adb shell "run-as $PKG sqlite3 databases/$DB '.tables'" 2>&1 | tr -d '\r'
  echo -n "notes_total="; adb shell "run-as $PKG sqlite3 databases/$DB 'SELECT count(id) FROM notes'" 2>&1 | tr -d '\r'
  echo -n "notes_active="; adb shell "run-as $PKG sqlite3 databases/$DB 'SELECT count(id) FROM notes WHERE isTrashed=0 AND isSecure=0'" 2>&1 | tr -d '\r'
  echo -n "fts_tables="; adb shell "run-as $PKG sqlite3 databases/$DB \"SELECT ifnull(group_concat(name),'none') FROM sqlite_master WHERE type='table' AND name LIKE '%fts%'\"" 2>&1 | tr -d '\r'
  echo "newest_titles:"; adb shell "run-as $PKG sqlite3 databases/$DB 'SELECT title FROM notes ORDER BY createdAt DESC LIMIT 3'" 2>&1 | tr -d '\r'
fi

echo "===== TREE (لو موجودة) ====="
for f in search-save-tree search-back-tree; do
  OUT=$(adb shell run-as "$PKG" cat "files/$f.txt" 2>/dev/null | tr -d '\r' | head -c 1200)
  [ -n "$OUT" ] && { echo "--- $f ---"; echo "$OUT"; }
done

echo "===== RESULT ====="
need_key() {
  local f="$1" k="$2"
  local out
  out=$(adb shell run-as "$PKG" cat "files/$f.txt" 2>/dev/null | tr -d '\r')
  case "$out" in
    *"$k"*) return 0 ;;
    *) echo "HARNESS_FAILED: $f ناقص $k"; MISSING="$MISSING $f:$k"; return 1 ;;
  esac
}

need_key search-save "CASE=save"
need_key search-save "DB_AFTER="
need_key search-save "FOUND="
need_key search-back "CASE=back"
need_key search-back "DB_AFTER="
need_key search-notitle "CASE=notitle"
need_key search-notitle "REQUIRES_TITLE="
need_key search-save-back "CASE=save-back"
need_key search-save-back "DELTA="
need_key search-early "CASE=early"
need_key search-early "INDEX_AT_TYPE="
need_key search-early "FOUND="
need_key search-nomatch "CASE=nomatch"
need_key search-nomatch "ANY_NOTE_SHOWN="
need_key search-perf500 "CASE=perf500"
need_key search-perf500 "MAX_MS="

if [ -n "$MISSING" ]; then
  echo "RESULT: HARNESS_FAILED ($MISSING)"
  exit 1
fi
if grep -q "HARNESS_FAILED" instr.txt; then
  echo "RESULT: HARNESS_FAILED (من الاختبار)"
  exit 1
fi
if [ "$RC" -ne 0 ] || grep -q "FAILURES!!!" instr.txt; then
  echo "RESULT: APP_FAILED"
  sed -n '/There w.* failure/,/Tests run/p' instr.txt
  exit 1
fi
echo "RESULT: PASS"
exit 0
