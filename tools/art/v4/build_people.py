"""v4: NPCs + humanoid enemies. Same ids, frame sizes, pivots and animation rows as before (the game code is untouched).
usage: py build_people.py <assets/sprites>"""
import math, os, sys, json
import numpy as np
from PIL import Image
from rig import figure, walk, FW, FH, PX, GY
from specs import NPC, FOES
from paint import glow, dissolve


def write_sheet(anims, fw, fh, pivot, path):
    cols = max(len(f) for f, _, _ in anims.values())
    im = Image.new('RGBA', (cols * fw, len(anims) * fh))
    meta = {'frame_w': fw, 'frame_h': fh, 'pivot': pivot, 'facing': 'right', 'animations': {}}
    for r, (n, (frames, fps, loop)) in enumerate(anims.items()):
        for c, f in enumerate(frames): im.alpha_composite(f, (c * fw, r * fh))
        meta['animations'][n] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path + '.png'); json.dump(meta, open(path + '.json', 'w'), indent=2)
    return im


def npc_anims(cid, s):
    base = dict(fa=(14, -30), ba=(-6, -8))
    idle = [figure(s, **base), figure(s, **base), figure(s, **dict(base, bob=1)), figure(s, **dict(base, bob=1))]
    if cid in ('keeper', 'villager_old'):
        idle = [figure(s, fa=(18, -10), ba=(-6, -8), bob=b) for b in (0, 0, 1, 1)]
    talk = [figure(s, fa=(30, -50), ba=(-6, -8), mouth=True), figure(s, fa=(40, -70), ba=(-6, -8), nod=1)]
    anims = {'idle': (idle, 3, True), 'talk': (talk, 4, True)}
    if cid == 'noema':
        anims['idle'] = ([figure(s, fa=(14, -30), ba=(-6, -8)), figure(s, fa=(14, -30), ba=(-6, -8), bob=1),
                          figure(s, fa=(60, -110), ba=(-6, -8)), figure(s, fa=(60, -110), ba=(-6, -8), bob=1)], 3, True)
        s2 = dict(s, item=None)
        anims['idle_pages'] = ([figure(s2, fa=(50, -60)), figure(s2, fa=(60, -80)), figure(s2, fa=(50, -60)), figure(s2, fa=(40, -50))], 4, True)
    if cid == 'ivel':
        anims['idle'] = ([figure(s, fa=(80, -70 + k * 6), ba=(-6, -8)) for k in range(4)], 3, True)
        s2 = dict(s, item='leaf')
        anims['idle_after'] = ([figure(s2, fa=(40, -50), bob=b) for b in (0, 0, 1, 1)], 3, True)
    w = walk(8, 18 if s.get('height', 1) > 0.8 else 14, 16)
    anims['walk'] = ([figure(s, **p) for p in w], 9, True)
    return anims


def death_frames(s, n=5, **k):
    out = []
    for i in range(n):
        f = figure(s, lean=10 + i * 10, crouch=i * 4, fa=(60 - i * 10, -20), **k)
        out.append(dissolve(f, max(0, (i - 1) / (n - 1)) * 0.62, seed=i))
    return out


def foe_anims(name, s):
    w = walk(8, 16, 12)
    if name == 'acolyte':  # glides: the robe hides the steps, the censer swings
        walk_fr = [figure(s, fa=(20, -20), ba=(-6, -8), item_angle=30 * math.sin(i / 8 * math.tau),
                          bob=int(1.5 * abs(math.sin(i / 8 * math.tau))), ff=p['ff'], bf=p['bf']) for i, p in enumerate(w)]
        attack = [figure(s, fa=(a, -10), ba=(-10, -8), item_angle=ia, lean=l) for a, ia, l in ((-30, -60, -4), (60, 40, 6), (110, 100, 12), (40, 20, 4))]
        hk = dict(item_angle=0)
    elif name == 'drowned':
        walk_fr = [figure(s, **dict(p, fa=(30, -40), item_angle=20)) for p in w]
        attack = [figure(s, fa=(f, -30), ba=(-10, -8), item_angle=ia, lean=l) for f, ia, l in ((-20, 80, -6), (40, 40, 4), (90, 0, 14), (60, 15, 8))]
        hk = {}
    elif name == 'scribe':
        walk_fr = [figure(s, **dict(p, fa=(40, -30), ba=(-6, -10), item_angle=70)) for p in walk(8, 12, 8)]
        attack = [figure(s, fa=(f, -40), ba=(-12, -10), item_angle=ia, lean=l)
                  for f, ia, l in ((-60, 150, -6), (-90, 170, -8), (90, 20, 10), (50, 40, 4))]
        attack[1] = glow(attack[1], PX + 4, GY - 62, 8, (138, 58, 63), 0.5)
        hk = dict(item_angle=70)
    else:  # bell_bearer
        walk_fr = [figure(s, **dict(p, fa=(10, -10), ba=(-20, -150))) for p in walk(8, 12, 6)]
        attack = [figure(s, fa=(f, -20), ba=(-20, -150), lean=l, crouch=c) for f, l, c in ((-10, -8, 0), (60, 10, 2), (120, 20, 4), (60, 8, 1))]
        hk = {}
    hurt = [figure(s, lean=-8, dx=-2, flash=True, **hk), figure(s, lean=-6, dx=-2, **hk)]
    death = death_frames(s, 5, **hk)
    fps = 8 if name == 'scribe' else 9
    return {'walk': (walk_fr, fps, True), 'attack': (attack, 10, False), 'hurt': (hurt, 10, False), 'death': (death, 8, False)}


if __name__ == '__main__':
    out = sys.argv[1]
    only = set(sys.argv[2:])
    for cid, s in NPC.items():
        if only and cid not in only: continue
        write_sheet(npc_anims(cid, s), FW, FH, [PX, GY + 1], f'{out}/npc/{cid}/{cid}'); print(cid)
    for name, s in FOES.items():
        if only and name not in only: continue
        write_sheet(foe_anims(name, s), 96, FH, [PX, GY + 1], f'{out}/enemies/{name}/{name}'); print(name)
