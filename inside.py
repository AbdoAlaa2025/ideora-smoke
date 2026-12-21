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
    for idx, f in enumerate(fields):
        fx1, fy1, fx2, fy2 = parse(f.get('bounds'))
        cur, anc = f, None
        while cur in parent:
            p = parent[cur]
            if p.get('class', '').endswith('ScrollView'):
                cur = p          # الـScrollView هو اللي بيقصّ — بنقيس على الحاوية اللي فوقه
                continue
            px1, py1, px2, py2 = parse(p.get('bounds'))
            if px1 <= fx1 and px2 >= fx2 and py2 > fy1:
                anc = (px1, py1, px2, py2)
                break
            cur = p
        if anc is None:
            print('PLACEHOLDER_NO_CONTAINER field#%d' % idx)
            bad += 1
            continue
        margin = fy1 - anc[1]
        ok = margin >= need
        print('%s field#%d top=%d container_top=%d margin=%dpx need=%.0fpx' % (
            'PLACEHOLDER_INSIDE' if ok else 'PLACEHOLDER_OUTSIDE', idx, fy1, anc[1], margin, need))
        if not ok:
            bad += 1
    return 0 if bad == 0 else 1


sys.exit(main())
