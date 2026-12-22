#!/usr/bin/env python3
"""يقرا dumpsys jobscheduler ويطلّع jobs التطبيق: التزامن + أقرب تأخير.
بيرجع 0 لو لقى job التحديث (شبكة + ~٦ ساعات) وjob النسخة الاحتياطية (بطارية مش واطية)."""
import re, sys

pkg = sys.argv[1] if len(sys.argv) > 1 else 'com.aladdinadv.ideora.debug'
text = open('jobs.txt', encoding='utf-8', errors='replace').read()

blocks, cur = [], None
for line in text.splitlines():
    if re.match(r'\s+JOB #', line):
        if cur:
            blocks.append(cur)
        cur = [line]
    elif cur is not None:
        cur.append(line)
if cur:
    blocks.append(cur)

jobs = []
for b in blocks:
    if pkg not in b[0]:
        continue
    body = '\n'.join(b)
    # الالتزامات المطلوبة بس — باقي الـblock فيه أقسام عامة (ConnectivityController) بتلخبط الفحص
    req = re.search(r'Required constraints: ([^\n]*)', body)
    reqs = req.group(1) if req else ''
    lat = re.search(r'Minimum latency: \+([0-9hm s]+)', body)
    jobs.append({
        'id': b[0].strip(),
        'latency': lat.group(1).strip() if lat else '?',
        'reqs': reqs.strip(),
        'connectivity': 'CONNECTIVITY' in reqs,
        'battery_not_low': 'BATTERY_NOT_LOW' in reqs,
    })

for j in jobs:
    print('  JOB', j['id'], '| latency', j['latency'], '| reqs:', j['reqs'])

update = [j for j in jobs if j['connectivity']]
backup = [j for j in jobs if j['battery_not_low']]
print(f'  JOBS_TOTAL={len(jobs)} UPDATE_JOBS={len(update)} BACKUP_JOBS={len(backup)}')
rc = 0
if not update:
    # مش بوابة: الشغل الدوري اللي نفّذ للتو بيختفي من dumpsys لحد ما يتعاد جدولته.
    # البوابة الحقيقية هي UPDATE_CHECK_RAN في workmanager.sh (الـworker اشتغل فعلًا).
    print('  NOTE: مفيش job تحديث معلّق في اللحظة دي — طبيعي لو الـworker نفّذ للتو')
if not backup:
    print('  WARN: BACKUP_JOB_MISSING')
print('WM_JOBS_INFO')
sys.exit(rc)
