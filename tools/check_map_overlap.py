#!/usr/bin/env python3
"""Проверка: прямоугольники комнат на карте (map_pos, размер в экранах 40x23, округление вверх) не пересекаются."""
import json, glob, math, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
R = {}
for f in glob.glob(str(ROOT / 'data/rooms/*.json')):
    d = json.load(open(f, encoding='utf-8'))
    if 'map_pos' not in d or d['id'].startswith('test'):
        continue
    w = math.ceil(len(d['map'][0]) / 40); h = math.ceil(len(d['map']) / 23)
    R[d['id']] = (d['map_pos'][0], d['map_pos'][1], w, h)
bad = 0
ids = sorted(R)
for i, a in enumerate(ids):
    for b in ids[i + 1:]:
        A, B = R[a], R[b]
        if A[0] < B[0] + B[2] and B[0] < A[0] + A[2] and A[1] < B[1] + B[3] and B[1] < A[1] + A[3]:
            print('ПЕРЕСЕЧЕНИЕ', a, A, b, B); bad += 1
print('Комнат на карте: %d, пересечений: %d' % (len(R), bad))
sys.exit(1 if bad else 0)
