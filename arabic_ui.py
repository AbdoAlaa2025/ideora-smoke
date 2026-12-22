#!/usr/bin/env python3
"""فحص واجهة عربي: ممنوع أرقام عربية-هندية، والنص العربي لازم يبقى على اليمين.

الاستخدام: arabic_ui.py <ui.xml> <screen-width>
كود الخروج: 0 = تمام · 1 = فيه مخالفة
"""
import sys
import xml.etree.ElementTree as ET

AR_DIGITS = '٠١٢٣٤٥٦٧٨٩'
ARABIC = 'ابتثجحخدذرزسشصضطظعغفقكلمنهويىةءأإآؤئ'


def parse(b):
    a = b.replace('][', ',').strip('[]').split(',')
    return tuple(int(x) for x in a)


def main():
    path, width = sys.argv[1], int(sys.argv[2])
    root = ET.parse(path).getroot()
    bad_digits, bad_rtl, checked = [], [], 0
    for n in root.iter('node'):
        t = (n.get('text') or '').strip()
        d = (n.get('content-desc') or '').strip()
        for s in (t, d):
            if not s:
                continue
            if any(c in AR_DIGITS for c in s):
                bad_digits.append(s[:40])
            if any(c in ARABIC for c in s):
                checked += 1
                x1, _, x2, _ = parse(n.get('bounds'))
                # بنقيس بس على العناصر العريضة (سطر بعرض الشاشة) — الأزرار الصغيرة
                # ممكن تكون على الشمال بحق (زي «＋ جديد» جانب عنوان قسم)
                if (x2 - x1) > width * 0.5 and x2 < width * 0.85:
                    bad_rtl.append('%s @%d..%d' % (s[:30], x1, x2))
    print('ARABIC_NODES=%d' % checked)
    if bad_digits:
        print('ARABIC_DIGITS_FOUND: ' + ' | '.join(bad_digits[:5]))
    else:
        print('NO_ARABIC_DIGITS')
    if bad_rtl:
        print('RTL_SUSPECT: ' + ' | '.join(bad_rtl[:5]))
    else:
        print('RTL_OK')
    return 0 if (checked and not bad_digits and not bad_rtl) else 1


sys.exit(main())
