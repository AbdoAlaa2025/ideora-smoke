#!/usr/bin/env python3
# فحص: النص (placeholder) لازم يبقى جوه الحاوية بتاعته بهامش 8dp على الأقل من فوق.
import sys, xml.etree.ElementTree as ET

def parse(b):
    # [x1,y1][x2,y2]
    a = b.replace('][', ',').strip('[]').split(',')
    return tuple(int(x) for x in a)

def main():
    path, text, density = sys.argv[1], sys.argv[2], float(sys.argv[3])
    root = ET.parse(path).getroot()
    parent = {c: p for p in root.iter() for c in p}
    node = None
    for n in root.iter('node'):
        if n.get('text', '') == text:
            node = n
            break
    if node is None:
        print('PLACEHOLDER_NOT_FOUND: %s' % text)
        return 2
    x1, y1, x2, y2 = parse(node.get('bounds'))
    w, h = x2 - x1, y2 - y1
    cur, anc = node, None
    while cur in parent:
        p = parent[cur]
        px1, py1, px2, py2 = parse(p.get('bounds'))
        if (px2 - px1) > w and (py2 - py1) > h:
            anc = (px1, py1, px2, py2)
            break
        cur = p
    if anc is None:
        print('PLACEHOLDER_NO_CONTAINER: %s' % text)
        return 3
    need = 8.0 * density / 160.0
    got = y1 - anc[1]
    ok = got >= need
    print('%s %s top=%d container_top=%d margin=%dpx need=%.0fpx' % (
        'PLACEHOLDER_INSIDE' if ok else 'PLACEHOLDER_OUTSIDE', text, y1, anc[1], got, need))
    return 0 if ok else 1

sys.exit(main())
