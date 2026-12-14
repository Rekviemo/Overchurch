"""v4 Traveler. Same skeleton, poses and timings as tools/art/hero_rig.py (gameplay hitboxes stay valid),
repainted with the v4 painter: lit hood with a hidden face, layered mantle, burgundy scarf with stripes,
belt with buckle, satchel, laced boots, a staff with brass fittings, a cleaner slash arc.
Frame 112x112, faces right, feet on y=92, pivot (44,93).  usage: py hero.py <assets/sprites/hero>"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from paint import Canvas, ramp, hx, flash as pflash
from heads import HEADS
from rig import HEAD_LEGEND

FW, FH, GY, PX = 112, 112, 92, 44
THIGH, SHIN, TORSO, UARM, FARM = 13, 14, 16, 9, 9


def vec(deg, ln):
    r = np.radians(deg); return np.array([np.sin(r) * ln, np.cos(r) * ln])


def mats(cv):
    cv.material('coat', ramp(hx('302a2a'), spread=0.09, sat=0.9))
    cv.material('coat_b', ramp(hx('1e1b1c'), spread=0.06))
    cv.material('mantle', ramp(hx('2a2425'), spread=0.10))
    cv.material('hw', ramp(hx('3b3536'), spread=0.12))
    cv.material('legs', ramp(hx('2a2422'), spread=0.07))
    cv.material('boots', ramp(hx('4a3d32'), spread=0.10))
    cv.material('scarf', ramp(hx('6e2832'), spread=0.13))
    cv.material('wood', ramp(hx('8a6d3c'), spread=0.15))
    cv.material('trim', ramp(hx('a88a4e'), spread=0.17))
    cv.material('leather', ramp(hx('6e4c3f'), spread=0.11))
    cv.material('skin', ramp(hx('a07560'), spread=0.12))
    cv.material('hair', ramp(hx('2e2c38'), spread=0.1))
    cv.material('void', [hx('0b0a0f'), hx('141217'), hx('1d1a20'), hx('2a2629'), hx('3a3436')])
    cv.material('bone', ramp(hx('d6cfc2'), spread=0.1))
    cv.material('rose', ramp(hx('8a3a3f'), spread=0.1))
    cv.material('mask', ramp(hx('d6cfc2'), spread=0.1))
    cv.material('ember', [hx('e39a45')] * 2 + [hx('f4c56a')] * 2 + [hx('fff0c2')])


def leg(cv, hip, thigh, bend, front, z):
    knee = hip + vec(thigh, THIGH)
    foot = knee + vec(thigh - bend, SHIN)
    t = 2 if front else 1
    cv.limb(hip, knee, 5, 4, 'legs', t, z=z, sep=front)
    mid = knee + (foot - knee) * 0.45
    cv.limb(knee, mid, 4, 4, 'legs', t, z=z, sep=front)
    cv.limb(mid, foot, 4, 3, 'boots', t, z=z + .1, sep=front)
    cv.line([mid + [-1, 0], mid + [2, 0]], 'boots', t + 1.5, z=z + .2, flat=True)       # boot cuff
    cv.line([mid + [1, 2], foot + [1, -1]], 'boots', t + 1, z=z + .2, flat=True)        # shine
    toe = foot + vec(thigh - bend + 90, 4)
    cv.line([foot, toe], 'boots', t, width=3, z=z + .1, sep=front)
    cv.line([foot + [-1, 1.2], toe + [0, 1.2]], 'boots', 0, z=z + .3, flat=True)
    cv.px(knee[0] + 1, knee[1], 'legs', t + 1.5, z=z + .2, flat=True)
    return foot


def arm(cv, sh, upper, bend, front, z):
    el = sh + vec(upper, UARM)
    hand = el + vec(upper + bend, FARM)
    m = 'coat' if front else 'coat_b'
    t = 2.4 if front else 1.4
    cv.limb(sh, el, 5, 4, m, t, z=z, sep=front)
    cv.limb(el, hand, 4, 3, m, t, z=z, sep=front)
    cv.line([el + (hand - el) * 0.7 + [-1, 0], el + (hand - el) * 0.7 + [1, 0]], 'leather', 2, z=z + .1, flat=True)   # bracer strap
    cv.rect([hand[0] - 1, hand[1] - 1, hand[0] + 1, hand[1] + 1], 'leather', 1.5 if front else 1, z=z + .2, sep=front)
    cv.px(hand[0] - 1, hand[1] - 1, 'leather', 3, z=z + .3, flat=True)
    return hand


def scarf(cv, neck, phase, flow, z):
    pts = []
    for i in range(12):
        t = i / 11
        x = neck[0] - 3 - t * (8 + 16 * flow)
        y = neck[1] + 1 + t * (14 * (1 - flow) + 3) + np.sin(phase + t * 5) * (1 + 2 * flow) * t
        pts.append(np.array([x, y]))
    for i in range(len(pts) - 1):
        w = max(1, int(4 - i * 0.3))
        cv.line([pts[i], pts[i + 1]], 'scarf', 1.6 if i % 4 else 2.6, width=w, z=z)
    cv.line([pts[2] + [0, -1], pts[7] + [0, -1]], 'scarf', 3, z=z + .1, flat=True)       # lit upper edge
    tip = pts[-1]
    for k in range(3):                                                                      # frayed tassels
        cv.px(tip[0] - k, tip[1] + 1 + (k % 2), 'scarf', 1, z=z + .1, flat=True)


def cape(cv, sh_back, hip, phase, flow, z):
    top = np.array(sh_back) + [-1, 0]
    ln = 22
    end = top + np.array([-4 - 10 * flow + np.sin(phase) * 1.5, ln - 6 * flow])
    pts = [top + [3, -1], top + [-3, 1], end + [-3, 0]]
    for k in range(5):  # ragged hem
        pts.append(end + [k * 2 - 2, (2 if k % 2 else -1)])
    pts.append(np.array(hip) + [-1, 2])
    cv.poly(pts, 'mantle', 1.2, z=z)
    cv.line([top + [-2, 2], end + [-1, -2]], 'mantle', 0.4, z=z + .1, flat=True)
    cv.line([top + [0, 2], (end + hip) / 2 + [0, -2]], 'mantle', 2.4, z=z + .1, flat=True)


def torso(cv, hip, neck, z):
    up = (neck - hip) / np.linalg.norm(neck - hip); n = np.array([-up[1], up[0]])
    sh_f, sh_b = neck + n * 7 + up * -1, neck + n * -7 + up * -1
    w_f, w_b = hip + n * 4, hip + n * -4
    cv.poly([sh_b, sh_f, neck + n * 8 + up * -6, w_f, w_b, neck - n * 7.5 + up * -6], 'coat', 2, z=z)
    cv.line([(sh_b + sh_f) / 2 + up * -1 + n, (w_b + w_f) / 2 + n], 'coat', 1, z=z + .1, flat=True)       # buttoned seam
    for k in (0.3, 0.55, 0.8):
        p = (sh_b + sh_f) / 2 * (1 - k) + (w_b + w_f) / 2 * k + n * 2
        cv.px(p[0], p[1], 'trim', 2, z=z + .2, flat=True)
    # coat skirt split at the front
    cv.poly([w_b, w_f, w_f + [2, 9], w_f + [0, 10], w_b + [-3, 11]], 'coat', 1.4, z=z + 1)
    cv.line([w_b + [0, 1], w_b + [-3, 11]], 'coat', 3, z=z + 1.1, flat=True)
    cv.line([w_f + [-1, 2], w_f + [0, 9]], 'coat', 0.4, z=z + 1.1, flat=True)
    # layered mantle over the shoulders
    m0 = neck + up * 1
    mp = [m0 + n * 9 + up * -2, m0 + n * -9 + up * -2, m0 + n * -8 + up * -7, m0 + n * 7 + up * -8]
    cv.poly(mp, 'mantle', 2, z=z + 3, sep=True)
    cv.line([mp[0], mp[1]], 'mantle', 3.4, z=z + 3.1, flat=True)
    cv.line([mp[3] + up * 0.5, mp[2] + up * 0.5], 'mantle', 0.5, z=z + 3.1, flat=True)
    # chest strap + belt with buckle
    cv.line([sh_f + up * -1, w_b + up * 3], 'leather', 2, z=z + 2)
    cv.line([w_f + up * 2, w_b + up * 2], 'leather', 1.6, width=2, z=z + 2.1)
    bc = (w_f + w_b) / 2 + up * 2
    cv.rect([bc[0] - 0.5, bc[1] - 1, bc[0] + 1, bc[1] + 0.5], 'trim', 3, z=z + 2.2, flat=True)
    # satchel at the back hip
    s = w_b - n * 1 + up * 1
    cv.rect([s[0] - 3, s[1] - 1, s[0] + 1, s[1] + 4], 'leather', 2, z=z + 2.3, sep=True)
    cv.line([[s[0] - 3, s[1] - 1], [s[0] + 1, s[1] - 1]], 'leather', 3.5, z=z + 2.4, flat=True)
    cv.px(s[0] - 1, s[1] + 1, 'trim', 3, z=z + 2.4, flat=True)
    return sh_f, sh_b


def staff_draw(cv, hand, deg, z, grip=0.35):
    r = np.radians(deg); dvec = np.array([np.cos(r), -np.sin(r)])
    L = 46
    tip = hand + dvec * L * (1 - grip); knob = hand - dvec * L * grip
    cv.line([knob, tip], 'wood', 2, width=2, z=z)
    cv.line([knob + [0, 0], tip], 'wood', 3.2, z=z + .1)
    for k in (0.12, 0.88):                                                   # brass rings
        p = knob + (tip - knob) * k
        cv.rect([p[0] - 1, p[1] - 1, p[0] + 1, p[1] + 1], 'trim', 2.5, z=z + .2)
    cv.rect([knob[0] - 1.5, knob[1] - 1.5, knob[0] + 1.5, knob[1] + 1.5], 'trim', 2, z=z + .2)
    cv.px(knob[0] - 1, knob[1] - 1, 'trim', 4, z=z + .3, flat=True)
    cv.px(tip[0], tip[1], 'trim', 4, z=z + .3, flat=True)


def pose(lean=6, bob=0, ff=(8, 4), bf=(-8, 4), fa=(30, -60), ba=(-15, -10), staff=None, staff_back=False,
         scarf_flow=0.2, phase=0.0, dx=0, slash=None, flash=False, crouch=0):
    cv = Canvas(FW, FH); mats(cv)
    def leg_drop(th, bd): return (vec(th, THIGH) + vec(th - bd, SHIN))[1]
    drop = max(leg_drop(*ff), leg_drop(*bf))
    hip = np.array([PX + dx, GY - drop - bob + crouch], float)
    neck = hip + np.array([np.sin(np.radians(lean)) * TORSO, -np.cos(np.radians(lean)) * TORSO])
    head = neck + np.array([np.sin(np.radians(lean)) * 6 + 1, -6])
    up = (neck - hip) / TORSO; n = np.array([-up[1], up[0]])
    sh_b = neck - n * 6 + up * -2; sh_f = neck + n * 6 + up * -2
    cape(cv, sh_b, hip, phase, scarf_flow, z=2)
    scarf(cv, neck + [-2, 1], phase, scarf_flow, z=3)
    hb = arm(cv, sh_b, *ba, front=False, z=5)
    if staff is not None and staff_back: staff_draw(cv, hb, staff, z=4)
    leg(cv, hip + [-1, 0], *bf, front=False, z=8)
    torso(cv, hip, neck, z=20)
    leg(cv, hip + [1, 0], *ff, front=True, z=30)
    # scarf wrap at the throat
    cv.ellipse([neck[0] - 4, neck[1], neck[0] + 4, neck[1] + 4], 'scarf', 2, z=40)
    cv.line([[neck[0] - 3, neck[1] + 1], [neck[0] + 3, neck[1] + 1]], 'scarf', 3.5, z=40.1, flat=True)
    cv.line([[neck[0] - 2, neck[1] + 3], [neck[0] + 3, neck[1] + 3]], 'scarf', 0.8, z=40.1, flat=True)
    cv.stamp(HEADS['hood_peak'], round(head[0]) - 5, round(head[1]) - 6, HEAD_LEGEND, z=45)
    hf = arm(cv, sh_f, *fa, front=True, z=50)
    if staff is not None and not staff_back: staff_draw(cv, hf, staff, z=55)
    im = cv.finish()
    if slash:
        fx = Image.new('RGBA', (FW, FH)); fd = ImageDraw.Draw(fx)
        c = hf + (np.array([0, 22]) if fa[0] > 120 else np.array([0, -14]) if staff is not None and staff < -60 else np.array([0, 0]))
        for r, col, w in ((43, (86, 119, 143, 150), 1), (41, (138, 166, 184, 230), 2), (38, (236, 230, 214, 255), 3), (34, (138, 166, 184, 220), 2), (31, (53, 80, 107, 140), 1)):
            fd.arc([c[0] - r, c[1] - r, c[0] + r, c[1] + r], -slash[1], -slash[0], fill=col, width=w)
        im.alpha_composite(fx)
    if flash: im = pflash(im)
    return im


def walk_cycle(n=8, amp=24, run=False):
    fr = []
    for i in range(n):
        t = i / n * 2 * np.pi
        s = np.sin(t)
        ft = amp * s; bt = -amp * s
        fb = 8 + (50 if run else 30) * max(0, -np.cos(t)) * (1 if s < 0.3 else 0.3)
        bb = 8 + (50 if run else 30) * max(0, np.cos(t)) * (1 if -s < 0.3 else 0.3)
        bob = int(round(abs(np.cos(t)) * (2 if run else 1)))
        if run:
            fr.append(pose(lean=16, bob=bob, ff=(ft, fb), bf=(bt, bb), fa=(-30 * s - 10, -80), ba=(30 * s - 20, -40),
                           staff=165, staff_back=True, scarf_flow=1.0, phase=t * 2))
        else:
            fr.append(pose(lean=7, bob=bob, ff=(ft, fb), bf=(bt, bb), fa=(-18 * s + 6, -30), ba=(14 * s - 4, -30),
                           staff=100 + 6 * s, staff_back=True, scarf_flow=0.35, phase=t))
    return fr


def anims():
    return {
        'idle': ([pose(phase=p, bob=b, fa=(18, -40), ba=(-4, -40), staff=104, staff_back=True) for p, b in ((0, 0), (0.8, 0), (1.6, 1), (2.4, 1))], 4, True),
        'walk': (walk_cycle(8, 24), 10, True),
        'run': (walk_cycle(8, 38, run=True), 14, True),
        'jump': ([pose(lean=8, ff=(55, 80), bf=(-15, 30), fa=(60, -40), ba=(-40, -50), staff=150, staff_back=True, scarf_flow=0.1, phase=1)], 1, False),
        'fall': ([pose(lean=4, ff=(18, 20), bf=(-12, 10), fa=(130, -30), ba=(-60, -40), staff=140, staff_back=True, scarf_flow=0.0, phase=2)], 1, False),
        'land': ([pose(lean=14, ff=(35, 70), bf=(-20, 60), fa=(30, -50), ba=(-20, -40), staff=110, staff_back=True, crouch=5, phase=0.5)], 1, False),
        'attack': ([pose(lean=-2, ff=(10, 6), bf=(-12, 8), fa=(-40, -50), ba=(-20, -20), staff=172, phase=0.2),
                    pose(lean=-8, ff=(6, 10), bf=(-16, 10), fa=(-70, -40), ba=(-30, -20), staff=158, phase=0.3),
                    pose(lean=16, ff=(32, 24), bf=(-24, 6), fa=(90, -5), ba=(-40, -30), staff=12, dx=3, slash=(-25, 150), scarf_flow=0.9, phase=1),
                    pose(lean=20, ff=(34, 26), bf=(-26, 6), fa=(65, 10), ba=(-45, -30), staff=-25, dx=4, slash=(-60, 40), scarf_flow=0.8, phase=1.3),
                    pose(lean=20, ff=(34, 26), bf=(-26, 6), fa=(55, 10), ba=(-45, -30), staff=-40, dx=4, scarf_flow=0.6, phase=1.6),
                    pose(lean=12, ff=(20, 14), bf=(-16, 6), fa=(35, -20), ba=(-25, -20), staff=20, dx=2, phase=2),
                    pose(lean=7, ff=(12, 8), bf=(-10, 6), fa=(20, -40), ba=(-10, -30), staff=70, phase=2.3)], 14, False),
        'attack_up': ([pose(lean=2, fa=(20, -20), staff=-60, phase=0.2),
                       pose(lean=0, fa=(60, -40), staff=-20, phase=0.3),
                       pose(lean=-2, fa=(170, 0), staff=90, slash=(20, 160), phase=1),
                       pose(lean=-2, fa=(160, 0), staff=110, slash=(90, 190), phase=1.3),
                       pose(lean=0, fa=(120, -30), staff=120, phase=1.6)], 14, False),
        'attack_down': ([pose(lean=6, ff=(55, 80), bf=(-15, 30), fa=(140, -20), staff=80, phase=0.2),
                         pose(lean=8, ff=(55, 80), bf=(-15, 30), fa=(150, -10), staff=100, phase=0.3),
                         pose(lean=10, ff=(55, 80), bf=(-15, 30), fa=(10, 0), staff=-88, slash=(200, 340), phase=1),
                         pose(lean=10, ff=(55, 80), bf=(-15, 30), fa=(10, 0), staff=-92, slash=(240, 320), phase=1.3),
                         pose(lean=8, ff=(55, 80), bf=(-15, 30), fa=(20, -10), staff=-80, phase=1.6)], 14, False),
        'hurt': ([pose(lean=-14, ff=(-5, 20), bf=(-25, 10), fa=(60, -60), ba=(-70, -40), staff=140, staff_back=True, dx=-3, flash=True, scarf_flow=0.6),
                  pose(lean=-14, ff=(-5, 20), bf=(-25, 10), fa=(60, -60), ba=(-70, -40), staff=140, staff_back=True, dx=-3, scarf_flow=0.6)], 10, False),
    }


def sheet(png, js):
    A = anims(); names = list(A); cols = max(len(A[n][0]) for n in names)
    im = Image.new('RGBA', (cols * FW, len(names) * FH))
    meta = {'frame_w': FW, 'frame_h': FH, 'pivot': [PX, GY + 1], 'facing': 'right',
            'note': 'pivot = ground point under the hip', 'animations': {}}
    for r, nm in enumerate(names):
        frames, fps, loop = A[nm]
        for c, f in enumerate(frames): im.alpha_composite(f, (c * FW, r * FH))
        meta['animations'][nm] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    im.save(png); json.dump(meta, open(js, 'w'), indent=2, ensure_ascii=False)
    return im


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    sheet(f'{out}/hero.png', f'{out}/hero.json'); print('hero')
