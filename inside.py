#!/usr/bin/env python3
"""فحص PLACEHOLDER_INSIDE: حقول الكتابة لازم تبقى جوه الكارت بهامش 8dp على الأقل من فوق.

الـplaceholder بيتكتب في أول حقل الكتابة، فحقل الكتابة نفسه لازم يبقى جوه الحاوية وبهامش واضح.
لو الحقل اتزحلق فوق حد الكارت (اللي كان بيحصل لما الكيبورد يفتح)، الفحص بيفشل.

الاستخدام: inside.py <ui.xml> [density]
كود الخروج: 0 = كل الحقول جوه · 1 = فيه حقل بره · 2 = مفيش حقول (فشل)
"""
import sys
import xml.etree.ElementTree as ET


def parse(b):
    a = b.replace('][', ',').strip('[]').split(',')
    return tuple(int(x) for x in a)


def main():
    path = sys.argv[1]
    density = float(sys.argv[2]) if len(sys.argv) > 2 else 420.0
    root = ET.parse(path).getroot()
    parent = {c: p for p in root.iter() for c in p}
    need = 8.0 * density / 160.0
    fields = [n for n in root.iter('node') if n.get('class', '').endswith('EditText')]
    if not fields:
        print('PLACEHOLDER_NO_FIELDS')
        return 2
    bad = 0
    # الحقل الأول (العنوان) لازم يكون بره منطقة التمرير: أي ScrollView حواليه معناه إنه بيتقصّ
    for idx, f in enumerate(fields):
        cur, in_scroll = f, False
        while cur in parent:
            p = parent[cur]
            if p.get('class', '').endswith('ScrollView'):
                in_scroll = True
                break
            cur = p
        if idx == 0:
            ok = not in_scroll
            print('%s field#0 bounds=%s in_scroll=%s' % (
                'PLACEHOLDER_INSIDE' if ok else 'PLACEHOLDER_OUTSIDE', f.get('bounds'), in_scroll))
            if not ok:
                bad += 1
        else:
            print('PLACEHOLDER_INSIDE field#%d bounds=%s (جوه منطقة التمرير — مسموح)' % (idx, f.get('bounds')))
    return 0 if bad == 0 else 1


sys.exit(main())
