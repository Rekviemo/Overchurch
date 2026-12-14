"""v4 humanoid rig: same skeleton and pose parameters as tools/art/folk.py (so every animation keeps its
timing and reach), painted with the v4 lighting painter and hand-drawn heads.

figure(spec, **pose) -> RGBA frame.  Pose keys as in folk.figure: lean bob ff bf fa ba nod mouth dx flash
crouch item_angle fade.  ff/bf = (thigh deg, knee bend) for the front/back leg, fa/ba = (upper arm deg, elbow bend).
"""
import os, sys
import numpy as np
from PIL import Image

sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from pix import PAL, hx as phx               # noqa: E402  (old palette = colour identity of the characters)
from paint import Canvas, ramp, flash as pflash, fade as pfade   # noqa: E402
from heads import HEADS, talk_variant         # noqa: E402

for k, v in {'V0': '1b211e', 'V1': '29322c', 'V2': '3b463c', 'V3': '55604f', 'V4': '737a62',
             'A0': '3a2a1a', 'A1': '5a4128', 'A2': '7a5a36', 'A3': '9c7a4c'}.items():
    PAL.setdefault(k, phx(v))

FW, FH, GY, PX = 64, 72, 69, 30


def col(k):
    return PAL[k] if isinstance(k, str) and k in PAL else (phx(k) if isinstance(k, str) else k)


def vec(deg, ln):
    r = np.radians(deg); return np.array([np.sin(r) * ln, np.cos(r) * ln])


HEAD_LEGEND = {}
for i, ch in enumerate('01234'): HEAD_LEGEND[ch] = ('skin', i)
for i, ch in enumerate('abcde'): HEAD_LEGEND[ch] = ('hair', i)
for i, ch in enumerate('ABCDE'): HEAD_LEGEND[ch] = ('hw', i)
HEAD_LEGEND.update({'k': ('void', 0), 'w': ('bone', 4), 'r': ('rose', 2), 'm': ('skin', 0),
                    'p': ('mask', 1), 'q': ('mask', 2), 's': ('mask', 3), 'y': ('trim', 1), 'z': ('trim', 3),
                    'g': ('ember', 3, 'glow')})


def setup(cv, s):
    """Register a character's materials from its spec (mid colours taken from the old palette)."""
    coat = s['coat']
    cv.material('coat', ramp(col(coat[1]), spread=s.get('coat_spread', 0.13)))
    cv.material('coat_b', ramp(tuple((a + b) // 2 for a, b in zip(col(coat[0]), col(coat[1]))), spread=0.11))               # back sleeve / inside of the robe
    cv.material('legs', ramp(col(s.get('legs', ('D', 'G'))[1]), spread=0.10))
    cv.material('boots', ramp(col(s.get('boots', ('M0', 'M2'))[1]), spread=0.11))
    cv.material('skin', ramp(col(s.get('skin', ('S1', 'S2', 'S3'))[2]), spread=0.15, sat=0.85))
    hair = s.get('hair', ('D', 'G'))
    cv.material('hair', ramp(col(hair[1]), spread=0.14))
    hw = s.get('hoodc') or s.get('scarfc') or s.get('hatc') or s.get('capc') or s.get('helmc') or (coat[0], coat[1])
    cv.material('hw', ramp(col(hw[1]), spread=s.get('hw_spread', 0.13)))
    cv.material('void', [col('K'), col('D'), col('G'), col('g'), col('l')])
    cv.material('bone', ramp(col('W'), spread=0.12))
    cv.material('rose', ramp(col('R3'), spread=0.10))
    cv.material('mask', ramp(col(s.get('maskc', 'W')), spread=0.14))
    cv.material('trim', ramp(col(s.get('trim', 'Y2')), spread=0.15))
    cv.material('ember', [col('O1'), col('O1'), col('O2'), col('O2'), col('O3')])
    cv.material('metal', ramp(col('l'), spread=0.17))
    cv.material('wood', ramp(col('M2'), spread=0.12))
    cv.material('leather', ramp(col('S1'), spread=0.12))
    cv.material('paper', ramp(col('W'), spread=0.10))
    cv.material('flame', [col('O1'), col('O1'), col('O2'), col('O3'), col('O3')])
    for k in ('apron', 'cape', 'sash', 'belt', 'mantle', 'hem', 'gloves'):
        if s.get(k):
            cv.material(k, ramp(col(s[k]), spread=0.12))


def figure(s, lean=0, bob=0, ff=(6, 3), bf=(-6, 3), fa=(10, -20), ba=(-8, -10), nod=0, mouth=False,
           dx=0, flash=False, crouch=0, item_angle=None, fade=1.0, fw=None, head_turn=0, extra=None):
    fw = fw or s.get('fw', FW)
    h = s.get('height', 1.0)
    TH, SH, TO, UA, FA = 12 * h, 13 * h, 16 * h, 9 * h, 9 * h
    bulk = s.get('bulk', 6)
    cv = Canvas(fw, FH); setup(cv, s)
    ex = s.get('extras', [])
    robe = s.get('robe', 0)

    def leg_drop(th, bd): return (vec(th, TH) + vec(th - bd, SH))[1]
    drop = max(leg_drop(*ff), leg_drop(*bf))
    hip = np.array([PX + dx, GY - drop - bob + crouch], float)
    L = lean + s.get('stoop', 0)
    up = np.array([np.sin(np.radians(L)), -np.cos(np.radians(L))])
    nrm = np.array([-up[1], up[0]])
    neck = hip + up * TO
    head = neck + up * 5 + np.array([1 + s.get('stoop', 0) * 0.08, 0]) + [0, nod]
    sh_f = neck + nrm * bulk + up * -2; sh_b = neck - nrm * bulk + up * -2
    wf, wb = hip + nrm * (bulk - 2), hip - nrm * (bulk - 2)

    def leg(hp, th, bd, front, z):
        knee = hp + vec(th, TH); foot = knee + vec(th - bd, SH)
        t = 2 if front else 1
        if robe < 2:
            cv.limb(hp, knee, 5, 4, 'legs', t, z=z, sep=front)
            cv.limb(knee, knee + (foot - knee) * 0.5, 4, 4, 'legs', t, z=z, sep=front)
            # boot: shaft + foot with a sole and a lit toe cap
            cv.limb(knee + (foot - knee) * 0.5, foot, 4, 4, 'boots', t, z=z + 0.1, sep=front)
            toe = foot + vec(th - bd + 90, 4)
            cv.line([foot, toe], 'boots', t, width=3, z=z + 0.1, sep=front)
            cv.line([foot + [-1, 1.2], toe + [0, 1.2]], 'boots', 0, z=z + 0.2, flat=True)
            cv.px(toe[0] - 1, toe[1] - 1, 'boots', 4, z=z + 0.3, flat=True)
        return foot, knee

    def arm(sh, up_, bd, front, z):
        el = sh + vec(up_, UA); hand = el + vec(up_ + bd, FA)
        mat = 'coat' if front else 'coat_b'
        t = 2.6 if front else 1
        cv.limb(sh, el, 5, 4, mat, t, z=z, sep=front)
        if 'wide_sleeves' in ex:
            cv.limb(el, hand, 4, 5, mat, t, z=z, sep=front)
            cuff = el + (hand - el) * 0.85
            cv.limb(cuff, hand, 5, 5, mat, t - 1, z=z + 0.05, flat=True)
        else:
            cv.limb(el, hand, 4, 3, mat, t, z=z, sep=front)
        # hand: 3x3 with knuckle light and a thumb
        gm = 'gloves' if s.get('gloves') else 'skin'
        cv.rect([hand[0] - 1, hand[1] - 1, hand[0] + 1, hand[1] + 1], gm, 2 if front else 1, z=z + 0.2, sep=front)
        cv.px(hand[0] - 1, hand[1] - 1, gm, 3 if front else 2, z=z + 0.25, flat=True)
        cv.px(hand[0] + 1, hand[1] - 2, gm, 2 if front else 1, z=z + 0.25)
        return hand

    # ---------------------------------------------------------------- back layer
    hb = arm(sh_b, *ba, front=False, z=10)
    if 'cape' in ex:
        end = sh_b + np.array([-5, 26 * h])
        pts = [sh_b + [2, -1], sh_b + [-3, 1], end + [-2, 0], end + [1, 2], end + [3, 0], end + [5, 2], hip + [-2, 2]]
        cv.poly(pts, 'cape', 1, z=11)
        cv.line([sh_b + [-2, 2], end + [-1, -1]], 'cape', 0, z=11.1, flat=True)
    bfoot, bknee = leg(hip + [-1, 0], *bf, False, z=12)
    ffoot_pre = hip + [1, 0] + vec(ff[0], TH) + vec(ff[0] - ff[1], SH)

    # ---------------------------------------------------------------- torso
    chest = neck + nrm * (bulk + 1) + up * -7
    back = neck - nrm * (bulk + 0.5) + up * -6
    cv.poly([sh_b, sh_b + up * 1 + nrm * 2, sh_f + up * 1 - nrm * 2, sh_f, chest, wf, wb, back], 'coat', 2, z=20)
    cv.ellipse([sh_f[0] - 2.5, sh_f[1] - 1.5, sh_f[0] + 2.5, sh_f[1] + 3], 'coat', 3, z=20.05)     # shoulder caps
    cv.ellipse([sh_b[0] - 2.5, sh_b[1] - 1.5, sh_b[0] + 2.5, sh_b[1] + 3], 'coat', 2, z=20.05)
    cv.line([(sh_b + sh_f) / 2 + up * -2 + nrm * 1, (wb + wf) / 2 + nrm * 1], 'coat', 1, z=20.1, flat=True)     # centre seam
    cv.line([back + up * 2 + nrm * 1, wb + nrm * 1 + up * 1], 'coat', 3, z=20.1, flat=True)              # lit back panel
    cv.line([chest + up * 1 - nrm * 1, wf - nrm * 1 + up * 1], 'coat', 1, z=20.1, flat=True)            # chest in shade
    if robe >= 1:
        ln = (TH + SH) * (0.55 if robe == 1 else 1.0) + 1
        fl = s.get('flare', 4)
        hem_b = wb + np.array([-fl, ln]); hem_f = wf + np.array([fl + 1, ln])
        if robe == 2:
            hem_b[1] = hem_f[1] = GY + 1
            # the hem follows the feet: it swings forward over a striding front foot
            hem_f[0] = max(hem_f[0], ffoot_pre[0] + 3)
            hem_b[0] = min(hem_b[0], bfoot[0] - 2)
        mid_hem = (hem_b + hem_f) / 2 + [0, 1]
        cv.poly([wb, wf, hem_f, mid_hem, hem_b], 'coat', 2, z=21)
        # folds: a shadow crease with a lit ridge beside it
        for k in (0.28, 0.62):
            p0 = wb + (wf - wb) * k; p1 = hem_b + (hem_f - hem_b) * k
            cv.line([p0 + up * -2, p1], 'coat', 0.6, z=21.2, flat=True)
            cv.line([p0 + up * -2 + [1, 2], p1 + [1, -1]], 'coat', 3.4, z=21.1, flat=True)
        if robe == 2:
            fk = hip + [1, 0] + vec(ff[0], TH)          # crease pulled by the front knee
            cv.line([fk + [1, 0], (ffoot_pre + hem_f) / 2 + [-1, -1]], 'coat', 1, z=21.3, flat=True)
        cv.line([hem_b + [1, -1], hem_f + [-1, -1]], 'coat', 1, z=21.4, flat=True)    # hem shadow
        low = (cv.mat == cv.names['coat']) & (np.arange(cv.h)[:, None] > hem_b[1] - 9) & ~cv.flat
        cv.tone[low] -= 0.5
        if s.get('hem'):
            cv.line([hem_b + [0, -1], hem_f + [0, -1]], 'hem', 2, z=21.5)
            for x in np.arange(hem_b[0] + 2, hem_f[0] - 1, 3):
                cv.px(x, hem_b[1] - 1, 'hem', 4, z=21.6, flat=True)
    ffoot, fknee = leg(hip + [1, 0], *ff, True, z=30)
    if robe >= 2:
        for k, (foot, z) in enumerate(((bfoot, 22), (ffoot, 23))):  # shoes peeking from under the robe
            fx = foot[0]
            cv.rect([fx - 1, GY - 1, fx + 3, GY + 1], 'boots', 1 + k, z=z)
            cv.px(fx + 3, GY - 1, 'boots', 3, z=z + 0.1, flat=True)

    # ---------------------------------------------------------------- belt / apron / sash / stole
    if s.get('belt'):
        cv.line([wf + up * 1, wb + up * 1], 'belt', 2, width=2, z=40)
        bk = (wf + wb) / 2 + up * 1 + nrm * 1
        cv.px(bk[0], bk[1], 'trim', 4, z=40.2, flat=True); cv.px(bk[0], bk[1] + 1, 'trim', 2, z=40.2, flat=True)
    if 'apron' in ex:
        bot = 15 * h
        pts = [wf + up * 7 - nrm * 4, wf + up * 7 + nrm * 0.5, wf + nrm * 1.5, wf + np.array([3, bot]), wf + np.array([-9, bot + 1]), wf - nrm * 6.5]
        cv.poly(pts, 'apron', 2, z=41, sep=True)
        cv.line([pts[4] + [1, -1], pts[3] + [-1, -1]], 'apron', 1, z=41.1, flat=True)
        cv.line([wf - nrm * 5 + [0, 2], pts[4] + [2, -2]], 'apron', 3, z=41.1, flat=True)
        cv.line([wf - nrm * 2 + [0, 3], wf + np.array([-2, bot - 1])], 'apron', 1, z=41.1, flat=True)
        cv.line([wf - nrm * 6.5 + up * 0.5, wf + nrm * 1.5 + up * 0.5], 'belt' if s.get('belt') else 'apron', 1, z=41.2)
    if 'sash' in ex:
        cv.line([sh_f, wb + up * 2], 'sash', 2, width=2, z=42)
    if 'satchel' in ex:
        sp = wb + up * 1
        cv.rect([sp[0] - 3, sp[1], sp[0] + 1, sp[1] + 5], 'leather', 2, z=43, sep=True)
        cv.line([[sp[0] - 3, sp[1]], [sp[0] + 1, sp[1]]], 'leather', 3, z=43.1, flat=True)
        cv.px(sp[0] - 1, sp[1] + 2, 'trim', 3, z=43.2, flat=True)
    if 'stole' in ex:
        for side in (-3, 3):
            p0 = neck + nrm * side; p1 = p0 + np.array([0, 26 * h])
            cv.line([p0, p1], 'trim', 2, width=2, z=44)
            for y in np.arange(p0[1] + 4, p1[1], 5):
                cv.px(p0[0], y, 'trim', 4, z=44.1, flat=True)
    if s.get('mantle'):
        pts = [neck + nrm * (bulk + 2) + up * -3, neck - nrm * (bulk + 2) + up * -3,
               neck - nrm * (bulk - 1) + up * 3, neck + nrm * (bulk - 1) + up * 3]
        cv.poly(pts, 'mantle', 2, z=45, sep=True)

    # ---------------------------------------------------------------- neck + collar
    cv.limb(neck + up * 1, head + [0, 4], 3, 3, 'skin', 1, z=46)
    cv.poly([neck - nrm * 4 + up * 1, neck - nrm * 3 + up * -1.5, neck + nrm * 2 + up * -1, neck + nrm * 4 + up * 1, neck + up * 2.5], 'coat', 3, z=47, sep=True)
    # ---------------------------------------------------------------- head
    grid = HEADS[s.get('headgrid', 'hair')]
    if mouth: grid = talk_variant(grid)
    cv.stamp(grid, round(head[0]) - 5 + head_turn, round(head[1]) - 6, HEAD_LEGEND, z=50)
    if s.get('long_hair'):
        hp = np.array([round(head[0]) - 5, round(head[1]) - 6])
        cv.poly([hp + [0, 6], hp + [4, 7], hp + [3, 17], hp + [-1, 16]], 'hair', 1, z=49)
        cv.line([hp + [0, 8], hp + [0, 15]], 'hair', 3, z=49.1, flat=True)

    # ---------------------------------------------------------------- front arm + item
    hf = arm(sh_f, *fa, front=True, z=60)
    item = s.get('item')
    if item:
        draw_item(cv, item, hf, hb, item_angle, h, s)
    if extra: extra(cv, dict(hip=hip, neck=neck, head=head, hf=hf, hb=hb, up=up, nrm=nrm))
    im = cv.finish()
    if flash: im = pflash(im)
    if fade < 1: im = pfade(im, fade)
    return im


def draw_item(cv, item, hf, hb, ang, h, s):
    Z = 70
    if item == 'halberd':
        top = hf + np.array([1, -30 * h]); bot = hf + np.array([0, 22 * h])
        cv.line([bot, top], 'wood', 2, width=2, z=Z)
        cv.line([bot + [1, 0], top + [1, 0]], 'wood', 1, z=Z + .1, flat=True)
        cv.poly([top + [0, -7], top + [3, -1], top + [1, 3], top + [-1, -1]], 'metal', 3, z=Z + 1)
        cv.poly([top + [1, 2], top + [8, -1], top + [8, 8], top + [1, 6]], 'metal', 2, z=Z + 1, sep=True)
        cv.line([top + [8, -1], top + [8, 8]], 'metal', 4, z=Z + 1.1, flat=True)
        cv.line([top + [1, 3], top + [-3, 6]], 'metal', 1, z=Z + 1)
        cv.px(top[0] + 3, top[1] + 4, 'trim', 3, z=Z + 1.2, flat=True)
    elif item == 'cane':
        cv.line([hf, np.array([hf[0] + 2, GY])], 'wood', 2, width=2, z=Z)
        cv.line([hf + [-3, 0], hf + [1, 0]], 'wood', 3, width=2, z=Z + .1)
    elif item == 'basket':
        cv.rect([hf[0] - 4, hf[1], hf[0] + 4, hf[1] + 6], 'apron', 2, z=Z, sep=True)
        for x in range(-3, 4, 2): cv.line([[hf[0] + x, hf[1] + 1], [hf[0] + x, hf[1] + 5]], 'apron', 1, z=Z + .1, flat=True)
        cv.line([[hf[0] - 4, hf[1]], [hf[0] - 2, hf[1] - 4], [hf[0] + 2, hf[1] - 4], [hf[0] + 4, hf[1]]], 'apron', 3, z=Z + .2)
        cv.px(hf[0] - 1, hf[1] - 1, 'flame', 2, z=Z + .3, flat=True); cv.px(hf[0] + 2, hf[1] - 1, 'paper', 3, z=Z + .3, flat=True)
    elif item == 'oilcan':
        cv.rect([hb[0] - 3, hb[1], hb[0] + 3, hb[1] + 8], 'metal', 1, z=5)
        cv.line([[hb[0] - 3, hb[1]], [hb[0] + 3, hb[1]]], 'metal', 3, z=5.1, flat=True)
        cv.line([[hb[0] + 3, hb[1] + 2], [hb[0] + 6, hb[1] - 1]], 'metal', 2, z=5.1)
    elif item == 'book':
        cv.rect([hf[0] - 1, hf[1] - 5, hf[0] + 5, hf[1] + 2], 'rose', 1, z=Z, sep=True)
        cv.line([[hf[0] + 5, hf[1] - 4], [hf[0] + 5, hf[1] + 2]], 'paper', 3, z=Z + .1, flat=True)
        cv.line([[hf[0], hf[1] - 5], [hf[0] + 4, hf[1] - 5]], 'rose', 3, z=Z + .1, flat=True)
        cv.px(hf[0] + 2, hf[1] - 2, 'trim', 4, z=Z + .2, flat=True)
    elif item == 'notes':
        cv.rect([hf[0] - 1, hf[1] - 5, hf[0] + 4, hf[1] + 1], 'paper', 3, z=Z, sep=True)
        cv.line([[hf[0], hf[1] - 3], [hf[0] + 3, hf[1] - 3]], 'void', 3, z=Z + .1, flat=True)
        cv.line([[hf[0], hf[1] - 1], [hf[0] + 2, hf[1] - 1]], 'void', 3, z=Z + .1, flat=True)
    elif item == 'censer':
        a = np.radians(ang if ang is not None else 0)
        end = hf + np.array([np.sin(a) * 12, np.cos(a) * 12])
        cv.line([hf, end], 'metal', 1, z=Z)
        cv.ellipse([end[0] - 3, end[1], end[0] + 3, end[1] + 5], 'trim', 2, z=Z + 1)
        cv.line([[end[0] - 3, end[1] + 2], [end[0] + 3, end[1] + 2]], 'trim', 1, z=Z + 1.1, flat=True)
        cv.px(end[0], end[1] + 3, 'flame', 3, z=Z + 1.2, glow=True)
        cv.px(end[0] - 1, end[1] - 2, 'mask', 2, z=Z + 1.2, flat=True); cv.px(end[0] - 2, end[1] - 4, 'mask', 1, z=Z + 1.2, flat=True)
    elif item == 'lantern':
        cv.line([hf, hf + [0, 3]], 'metal', 1, z=Z)
        cv.rect([hf[0] - 2, hf[1] + 3, hf[0] + 2, hf[1] + 9], 'flame', 2, z=Z, glow=True)
        cv.px(hf[0], hf[1] + 5, 'flame', 4, z=Z + .1, glow=True)
        cv.line([[hf[0] - 3, hf[1] + 3], [hf[0] + 3, hf[1] + 3]], 'metal', 2, z=Z + .2)
        cv.line([[hf[0] - 2, hf[1] + 10], [hf[0] + 2, hf[1] + 10]], 'metal', 1, z=Z + .2)
    elif item == 'hook':
        a = np.radians(ang if ang is not None else 30)
        tip = hf + np.array([np.cos(a) * 18, -np.sin(a) * 18])
        cv.line([hf - (tip - hf) * 0.3, tip], 'wood', 1, width=2, z=Z)
        for t in np.linspace(-1.6, 2.2, 9):
            p = tip + np.array([np.cos(a + t) * 4, -np.sin(a + t) * 4])
            cv.px(p[0], p[1], 'metal', 2 if t < 0.5 else 3, z=Z + 1)
    elif item == 'magnifier':
        cv.line([hf + [1, 0], hf + [1, -2]], 'trim', 1, z=Z)
        cv.ellipse([hf[0] - 1, hf[1] - 7, hf[0] + 4, hf[1] - 2], 'trim', 2, z=Z + 1)
        cv.ellipse([hf[0], hf[1] - 6, hf[0] + 3, hf[1] - 3], 'mask', 3, z=Z + 1.1, flat=True)
        cv.px(hf[0] + 1, hf[1] - 5, 'bone', 4, z=Z + 1.2, flat=True)
    elif item == 'shears':
        cv.line([hf, hf + [6, -5]], 'metal', 3, z=Z); cv.line([hf, hf + [7, -3]], 'metal', 2, z=Z)
        cv.px(hf[0] - 1, hf[1] + 1, 'leather', 2, z=Z + .1)
    elif item == 'leaf':
        cv.material('leaf', ramp((197, 138, 52, 255), spread=0.15))
        cv.poly([hf + [-1, -1], hf + [2, -6], hf + [5, -1]], 'leaf', 2, z=Z)
        cv.line([hf + [0, -1], hf + [3, -4]], 'leaf', 4, z=Z + .1, flat=True)
    elif item == 'quill':
        a = np.radians(ang if ang is not None else 60)
        tip = hf + np.array([np.cos(a) * 14, -np.sin(a) * 14])
        cv.line([hf, tip], 'paper', 3, z=Z)
        cv.line([hf + (tip - hf) * 0.35 + [1, 1], tip + [1, 1]], 'paper', 2, z=Z - .1)
        cv.ellipse([hf[0] - 2, hf[1] + 1, hf[0] + 1, hf[1] + 4], 'void', 0, z=Z + .2, flat=True)
    elif item == 'bell':
        c = hb + np.array([-9, -6 * h])
        pts = [(c[0] - 10, c[1] + 14), (c[0] - 7, c[1] + 1), (c[0], c[1] - 2), (c[0] + 7, c[1] + 1), (c[0] + 10, c[1] + 14)]
        cv.poly(pts, 'trim', 1, z=8)
        cv.line([(c[0] - 6, c[1] + 2), (c[0] - 8, c[1] + 12)], 'trim', 3, z=8.1, flat=True)
        cv.line([(c[0] - 4, c[1] + 1), (c[0] - 5, c[1] + 12)], 'trim', 2, z=8.1, flat=True)
        cv.line([(c[0] - 10, c[1] + 14), (c[0] + 10, c[1] + 14)], 'trim', 3, z=8.2, flat=True)
        cv.line([(c[0] - 9, c[1] + 11), (c[0] + 9, c[1] + 11)], 'trim', 0, z=8.2, flat=True)
        cv.line([c + [0, 14], c + [0, 16]], 'trim', 2, z=8.3)


def walk(n=8, amp=22, arm_amp=22):
    out = []
    for i in range(n):
        t = i / n * 2 * np.pi; s = np.sin(t)
        out.append(dict(ff=(amp * s, 6 + 18 * max(0, -np.cos(t)) * (1 if s < 0.3 else 0.3)),
                        bf=(-amp * s, 6 + 18 * max(0, np.cos(t)) * (1 if s > -0.3 else 0.3)),
                        fa=(-arm_amp * s * 0.8 + 4, -14), ba=(arm_amp * s * 0.8 - 4, -10), bob=int(abs(np.cos(t)) * 1.5)))
    return out
