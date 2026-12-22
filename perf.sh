#!/bin/bash
# قياس أداء: فتح بارد + أول محتوى ظاهر. بيطبع أرقام بالمللي ثانية.
set -u
TAG="${1:?tag}"
PKG=com.aladdinadv.ideora.debug
ACT=$PKG/com.aladdinadv.ideora.MainActivity
echo "== PERF $TAG =="
echo "  wm size: $(adb shell wm size | tr -d '\r' | tr '\n' ' ')"
echo "  wm density: $(adb shell wm density | tr -d '\r' | tr '\n' ' ')"
adb install -r ideora-smoke.apk > /dev/null 2>&1 || true

median() { printf '%s\n' "$@" | sort -n | sed -n '2p'; }

COLD=""
for i in 1 2 3; do
  adb shell am force-stop $PKG
  sleep 1
  OUT=$(adb shell am start -W -n "$ACT" | tr -d '\r')
  T=$(echo "$OUT" | awk '/TotalTime:/ {print $2}')
  [ -n "$T" ] && COLD="$COLD $T"
  DISP=$(adb logcat -d -s ActivityTaskManager | grep -m1 "Displayed com.aladdinadv.ideora" | sed 's/.*+//;s/ms.*//')
  echo "  cold run $i: TotalTime=${T}ms Displayed=${DISP:-?}ms"
  sleep 1
done
[ -n "$COLD" ] && echo "  COLD_START_MEDIAN=$(median $COLD)ms"

# أول محتوى ظاهر بعد الفتح
FIRST=""
for i in 1 2 3; do
  adb shell am force-stop $PKG; sleep 1
  START=$(date +%s%3N)
  adb shell am start -n "$ACT" > /dev/null 2>&1
  GOT=""
  for k in $(seq 1 60); do
    adb shell uiautomator dump /sdcard/p.xml > /dev/null 2>&1
    if adb shell cat /sdcard/p.xml 2>/dev/null | grep -qE 'text="[^"]+"'; then GOT=$(( $(date +%s%3N) - START )); break; fi
    sleep 0.3
  done
  [ -n "$GOT" ] && FIRST="$FIRST $GOT" && echo "  first-content run $i: ${GOT}ms"
done
[ -n "$FIRST" ] && echo "  FIRST_CONTENT_MEDIAN=$(median $FIRST)ms"
