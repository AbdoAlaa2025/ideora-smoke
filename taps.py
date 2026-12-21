#!/usr/bin/env python3
"""يبحث عن نص في UI dump ويطبع إحداثيات مركزه: x y (أو لا شيء)."""
import re, sys, xml.etree.ElementTree as ET

path, wanted = sys.argv[1], sys.argv[2]
try:
    root = ET.parse(path).getroot()
except Exception:
    sys.exit(0)

def center(bounds):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds or '')
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    return (x1 + x2) // 2, (y1 + y2) // 2

for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        if (node.get(attr) or '').strip() == wanted:
            c = center(node.get('bounds'))
            if c:
                print(c[0], c[1])
                sys.exit(0)
sys.exit(0)
