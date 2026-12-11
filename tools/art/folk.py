"""Generic character rig at hero scale (~54-62px tall), used for every NPC and humanoid enemy
so they match the v3 traveler. Frame 64x72, faces right, feet on y=69, pivot (32,70).

spec keys:
  coat (3 colours dark->light), legs (2), boots (2), skin (3), height (1.0 = hero), bulk (shoulder half-width),
  robe: 0 = coat to the hips, 1 = to the knees, 2 = to the floor
  head: 'hood' | 'hair' | 'cap' | 'helm' | 'scarf' | 'hat' | 'mask' | 'bald'
  hair (2 colours), beard (colour or None), stoop (deg forward bend of the back), extras (list of names)
"""
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline

FW, FH, GY, PX = 64, 72, 69, 30

def C(k): return PAL[k] if isinstance(k, str) else k

def vec(deg, ln):
    r = np.radians(deg); return np.array([np.sin(r) * ln, np.cos(r) * ln])

def limb(d, a, b, w0, w1, col):
    a, b = np.array(a, float), np.array(b, float)
    v = b - a; n = np.array([-v[1], v[0]]); n = n / (np.linalg.norm(n) + 1e-6)
    d.polygon([tuple(a + n * w0 / 2), tuple(b + n * w1 / 2), tuple(b - n * w1 / 2), tuple(a - n * w0 / 2)], fill=col)

def rim(im):
    a = np.array(im).astype(np.float32); op = a[..., 3] > 0
    K = np.all(a[..., :3] == np.array(PAL['K'][:3]), axis=-1) & op
    inner = op & ~K
    lk = np.zeros_like(op); lk[:, 1:] = K[:, :-1]
    uk = np.zeros_like(op); uk[1:, :] = K[:-1, :]
    rk = np.zeros_like(op); rk[:, :-1] = K[:, 1:]
    a[inner & (lk | uk), :3] = a[inner & (lk | uk), :3] * 1.4 + 8
    a[inner & rk & ~lk, :3] *= 0.78
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

def figure(s, lean=0, bob=0, ff=(6, 3), bf=(-6, 3), fa=(10, -20), ba=(-8, -10), nod=0, mouth=False,
           dx=0, flash=False, crouch=0, item_angle=None, fade=1.0):
    h = s.get('height', 1.0)
    TH, SH, TO, UA, FA = 12 * h, 13 * h, 16 * h, 9 * h, 9 * h
    bulk = s.get('bulk', 6)
    im = Image.new('RGBA', (FW, FH)); d = ImageDraw.Draw(im)
    def leg_drop(th, bd): return (vec(th, TH) + vec(th - bd, SH))[1]
    drop = max(leg_drop(*ff), leg_drop(*bf))
    hip = np.array([PX + dx, GY - drop - bob + crouch])
    L = lean + s.get('stoop', 0)
    up = np.array([np.sin(np.radians(L)), -np.cos(np.radians(L))])
    nrm = np.array([-up[1], up[0]])
    neck = hip + up * TO
    head = neck + up * 5 + np.array([1 + s.get('stoop', 0) * 0.08, 0]) + [0, nod]
    sh_f = neck + nrm * bulk + up * -2; sh_b = neck - nrm * bulk + up * -2
    c0, c1, c2 = (C(x) for x in s['coat'])
    lg0, lg1 = (C(x) for x in s.get('legs', ('D', 'G')))
    b0, b1 = (C(x) for x in s.get('boots', ('M0', 'M2')))
    sk = [C(x) for x in s.get('skin', ('S1', 'S2', 'S3'))]
    robe = s.get('robe', 0)
    ex = s.get('extras', [])

    def leg(hp, th, bd, front):
        knee = hp + vec(th, TH); foot = knee + vec(th - bd, SH)
        col = lg1 if front else lg0
        limb(d, hp, knee, 5, 4, col); limb(d, knee, foot, 4, 3, col)
        bt = b1 if front else b0
        limb(d, knee + (foot - knee) * 0.55, foot, 4, 4, bt)
        d.line([tuple(foot), tuple(foot + vec(th - bd + 90, 4))], fill=bt, width=3)
        return foot

    def arm(sh, up_, bd, front):
        el = sh + vec(up_, UA); hand = el + vec(up_ + bd, FA)
        col = c1 if front else c0
        limb(d, sh, el, 5, 4, col); limb(d, el, hand, 4, 4 if 'wide_sleeves' in ex else 3, col)
        if 'wide_sleeves' in ex:
            d.polygon([tuple(el), tuple(hand + [-3, 1]), tuple(hand + [3, 2])], fill=col)
        hc = C(s.get('gloves', sk[1]))
        d.rectangle([hand[0] - 1, hand[1] - 1, hand[0] + 1, hand[1] + 1], fill=hc)
        return hand

    # back arm, back leg
    hb = arm(sh_b, *ba, front=False)
    if 'cape' in ex:
        end = sh_b + np.array([-5, 26 * h])
        d.polygon([tuple(sh_b + [2, -1]), tuple(sh_b + [-3, 1]), tuple(end + [-2, 0]), tuple(end + [5, 2]), tuple(hip + [-2, 2])], fill=C(s.get('cape', c0)))
    if robe < 2: leg(hip + [-1, 0], *bf, False)
    # torso
    wf, wb = hip + nrm * (bulk - 2), hip - nrm * (bulk - 2)
    d.polygon([tuple(sh_b), tuple(sh_f), tuple(wf), tuple(wb)], fill=c1)
    d.line([tuple(sh_b), tuple(wb)], fill=c2)
    d.line([tuple((sh_b + sh_f) / 2), tuple((wb + wf) / 2)], fill=c0)
    if robe >= 1:
        ln = (TH + SH) * (0.55 if robe == 1 else 1.0) + 1
        fl = s.get('flare', 4)
        hem_b = wb + np.array([-fl, ln]); hem_f = wf + np.array([fl + 1, ln])
        if robe == 2: hem_b[1] = hem_f[1] = GY + crouch * 0 + 1 - bob * 0
        d.polygon([tuple(wb), tuple(wf), tuple(hem_f), tuple(hem_b)], fill=c1)
        d.line([tuple(wb), tuple(hem_b)], fill=c2)
        for k in (0.3, 0.65):  # folds
            p0 = wb + (wf - wb) * k; p1 = hem_b + (hem_f - hem_b) * k
            d.line([tuple(p0), tuple(p1)], fill=c0)
        if s.get('hem'): d.line([tuple(hem_b + [0, -1]), tuple(hem_f + [0, -1])], fill=C(s['hem']))
    if robe < 2: leg(hip + [1, 0], *ff, True)
    else:
        for k, (th, bd) in enumerate((bf, ff)):  # shoes peeking from under the robe
            fx = hip[0] + vec(th, TH)[0] + vec(th - bd, SH)[0] * 0.6
            d.rectangle([fx - 1, GY - 1, fx + 3, GY + 1], fill=b1 if k else b0)
    # belt / apron / sash
    if s.get('belt'): d.line([tuple(wf + up * 1), tuple(wb + up * 1)], fill=C(s['belt']), width=2)
    if 'apron' in ex:
        ap = C(s.get('apron', 'A2'))
        d.polygon([tuple(wf + up * 8 + nrm * -1), tuple(wf + up * 2 + nrm * 1), tuple(wf + np.array([3, 15 * h])), tuple(wf + np.array([-5, 15 * h]))], fill=ap)
    if 'sash' in ex:
        d.line([tuple(sh_f), tuple(wb + up * 2)], fill=C(s.get('sash', 'Y1')), width=2)
    if 'satchel' in ex:
        sp = wb + up * 1
        d.rectangle([sp[0] - 3, sp[1], sp[0] + 1, sp[1] + 5], fill=PAL['S1']); d.line([sp[0] - 3, sp[1], sp[0] + 1, sp[1]], fill=PAL['S2'])
    if 'stole' in ex:
        for side in (-3, 3):
            p0 = neck + nrm * side; p1 = p0 + np.array([0, 26 * h])
            d.line([tuple(p0), tuple(p1)], fill=PAL['Y1'], width=2)
    # collar / mantle
    if s.get('mantle'):
        mc = C(s['mantle'])
        d.polygon([tuple(neck + nrm * (bulk + 2) + up * -3), tuple(neck - nrm * (bulk + 2) + up * -3), tuple(neck - nrm * (bulk - 1) + up * 3), tuple(neck + nrm * (bulk - 1) + up * 3)], fill=mc)
    # head
    hx, hy = head
    sk1, sk2, sk3 = sk
    ht = s.get('head', 'hair')
    if ht == 'hood' or ht == 'mask':
        hc0, hc1 = (C(x) for x in s.get('hoodc', (c0, c2)))
        pts = [(hx - 3, hy + 5), (hx - 5, hy - 1), (hx - 7, hy - 4), (hx - 3, hy - 6), (hx + 1, hy - 5), (hx + 4, hy - 2), (hx + 4, hy + 2), (hx + 3, hy + 5)]
        d.polygon(pts, fill=hc0); d.line(pts[2:5], fill=hc1)
        if ht == 'mask':
            d.polygon([(hx + 1, hy - 3), (hx + 4, hy - 2), (hx + 4, hy + 3), (hx + 1, hy + 3)], fill=C(s.get('maskc', 'W')))
            d.point((hx + 3, hy), fill=PAL['K'])
        else:
            d.polygon([(hx + 1, hy - 3), (hx + 3, hy - 2), (hx + 4, hy + 2), (hx + 1, hy + 3)], fill=PAL['K'])
            d.point((hx + 3, hy + 2), fill=sk2)
    else:
        # friendlier face: lit skin, soft shading at the back, clear eye with brow, small nose, cheek warmth
        d.ellipse([hx - 4, hy - 4, hx + 4, hy + 5], fill=sk3)
        d.chord([hx - 4, hy - 4, hx + 4, hy + 5], 100, 260, fill=sk2)
        d.point((hx + 5, hy + 1), fill=sk3); d.point((hx + 4, hy + 2), fill=sk2)        # nose
        d.point((hx + 2, hy), fill=PAL['K']); d.point((hx + 3, hy), fill=PAL['W'] if s.get('eye_white', True) else sk3)
        d.line([hx + 1, hy - 2, hx + 3, hy - 2], fill=C(s.get('hair', ('D', 'G'))[0]))  # brow
        d.point((hx + 2, hy + 2), fill=PAL['R3'])                                         # cheek
        d.point((hx - 1, hy + 1), fill=sk1)                                               # ear
        if mouth: d.line([hx + 2, hy + 4, hx + 3, hy + 4], fill=PAL['R1'])
        else: d.point((hx + 3, hy + 4), fill=sk1)
        h0, h1 = (C(x) for x in s.get('hair', ('D', 'G')))
        if ht in ('hair', 'cap', 'hat', 'helm'):
            d.chord([hx - 5, hy - 6, hx + 4, hy + 1], 180, 360, fill=h0)
            d.polygon([(hx - 5, hy - 3), (hx - 2, hy - 3), (hx - 2, hy + 3), (hx - 5, hy + 2)], fill=h0)
            d.line([hx - 3, hy - 5, hx + 2, hy - 5], fill=h1)
            if s.get('long_hair'):
                d.polygon([(hx - 5, hy), (hx - 1, hy + 2), (hx - 2, hy + 12), (hx - 6, hy + 11)], fill=h0); d.line([hx - 5, hy + 2, hx - 5, hy + 10], fill=h1)
            if s.get('bun'): d.ellipse([hx - 8, hy - 5, hx - 3, hy], fill=h0)
        if ht == 'scarf':
            sc0, sc1 = (C(x) for x in s.get('scarfc', ('g', 'l')))
            d.chord([hx - 5, hy - 6, hx + 4, hy + 4], 150, 360, fill=sc0)
            d.polygon([(hx - 5, hy - 2), (hx - 1, hy - 2), (hx - 1, hy + 6), (hx - 6, hy + 5)], fill=sc0)
            d.line([hx - 4, hy - 5, hx + 2, hy - 5], fill=sc1); d.point((hx - 7, hy + 4), fill=sc0)
        if ht == 'cap':
            cc0, cc1 = (C(x) for x in s.get('capc', ('M1', 'M2')))
            d.chord([hx - 5, hy - 7, hx + 4, hy + 1], 180, 360, fill=cc0); d.line([hx - 1, hy - 3, hx + 7, hy - 3], fill=cc1, width=2)
        if ht == 'hat':
            hc0, hc1 = (C(x) for x in s.get('hatc', ('Y1', 'Y2')))
            d.ellipse([hx - 11, hy - 5, hx + 11, hy - 1], fill=hc0); d.line([hx - 10, hy - 3, hx + 10, hy - 3], fill=hc1)
            d.chord([hx - 5, hy - 10, hx + 5, hy - 2], 180, 360, fill=hc0); d.line([hx - 5, hy - 4, hx + 5, hy - 4], fill=PAL['R1'])
        if ht == 'helm':
            d.chord([hx - 6, hy - 8, hx + 5, hy + 2], 180, 360, fill=PAL['l']); d.line([hx - 6, hy - 3, hx + 6, hy - 3], fill=PAL['L'])
            d.line([hx - 1, hy - 8, hx - 1, hy - 11], fill=PAL['R2'], width=2)
        if ht == 'bald':
            d.arc([hx - 4, hy - 4, hx + 4, hy + 5], 200, 300, fill=sk3)
            d.polygon([(hx - 5, hy), (hx - 2, hy), (hx - 2, hy + 4), (hx - 5, hy + 3)], fill=C(s.get('hair', ('l', 'L'))[0]))
        if s.get('beard'):
            bc = C(s['beard'])
            d.polygon([(hx, hy + 2), (hx + 4, hy + 2), (hx + 4, hy + 5 + s.get('beard_len', 2)), (hx + 1, hy + 6 + s.get('beard_len', 2)), (hx - 1, hy + 4)], fill=bc)
            d.line([hx + 2, hy + 3, hx + 3, hy + 3], fill=PAL['K'] if mouth else bc)
        if s.get('moustache'): d.line([hx + 1, hy + 2, hx + 5, hy + 2], fill=C(s['moustache']), width=1)
    # front arm + held item
    hf = arm(sh_f, *fa, front=True)
    item = s.get('item')
    if item:
        draw_item(d, item, hf, hb, item_angle, h)
    im = rim(outline(im))
    if flash:
        a = np.array(im).astype(np.float32); m = a[..., 3] > 0
        a[m, :3] = a[m, :3] * 0.3 + np.array([214, 207, 194]) * 0.7; im = Image.fromarray(a.astype(np.uint8))
    if fade < 1:
        a = np.array(im); a[..., 3] = (a[..., 3] * fade).astype(np.uint8); im = Image.fromarray(a)
    return im

def draw_item(d, item, hf, hb, ang, h):
    P = PAL
    if item == 'halberd':
        top = hf + np.array([1, -30 * h]); bot = hf + np.array([0, 22 * h])
        d.line([tuple(bot), tuple(top)], fill=P['M2'], width=2)
        d.polygon([tuple(top + [0, -6]), tuple(top + [4, 0]), tuple(top + [1, 3])], fill=P['L'])
        d.polygon([tuple(top + [1, 2]), tuple(top + [7, 0]), tuple(top + [7, 7]), tuple(top + [1, 6])], fill=P['l'])
        d.line([tuple(top + [1, 2]), tuple(top + [-3, 5])], fill=P['l'])
    elif item == 'cane':
        d.line([tuple(hf), tuple(np.array([hf[0] + 2, GY]))], fill=P['M3'], width=2); d.line([tuple(hf + [-2, 0]), tuple(hf)], fill=P['M3'], width=2)
    elif item == 'basket':
        d.rectangle([hf[0] - 4, hf[1], hf[0] + 4, hf[1] + 6], fill=P['A2']); d.arc([hf[0] - 4, hf[1] - 5, hf[0] + 4, hf[1] + 5], 180, 360, fill=P['A1'])
        d.point((hf[0] - 1, hf[1] - 1), fill=P['O1']); d.point((hf[0] + 2, hf[1] - 1), fill=P['W'])
    elif item == 'oilcan':
        d.rectangle([hb[0] - 3, hb[1], hb[0] + 3, hb[1] + 8], fill=P['G']); d.line([hb[0] - 3, hb[1], hb[0] + 3, hb[1]], fill=P['l'])
        d.line([hb[0] + 3, hb[1] + 2, hb[0] + 6, hb[1] - 1], fill=P['g'])
    elif item == 'book':
        d.rectangle([hf[0] - 1, hf[1] - 4, hf[0] + 5, hf[1] + 2], fill=P['R1']); d.line([hf[0] + 5, hf[1] - 4, hf[0] + 5, hf[1] + 2], fill=P['W'])
    elif item == 'notes':
        d.rectangle([hf[0] - 1, hf[1] - 5, hf[0] + 4, hf[1] + 1], fill=P['W']); d.line([hf[0], hf[1] - 3, hf[0] + 3, hf[1] - 3], fill=P['l'])
    elif item == 'censer':
        a = np.radians(ang if ang is not None else 0)
        end = hf + np.array([np.sin(a) * 12, np.cos(a) * 12])
        d.line([tuple(hf), tuple(end)], fill=P['g'])
        d.ellipse([end[0] - 3, end[1], end[0] + 3, end[1] + 5], fill=P['Y1']); d.point((end[0], end[1] + 3), fill=P['O2'])
        d.point((end[0] - 1, end[1] - 2), fill=P['B4']); d.point((end[0] - 2, end[1] - 4), fill=P['B3'])
    elif item == 'lantern':
        d.line([tuple(hf), tuple(hf + [0, 3])], fill=P['D'])
        d.rectangle([hf[0] - 2, hf[1] + 3, hf[0] + 2, hf[1] + 9], fill=P['O2']); d.line([hf[0] - 3, hf[1] + 3, hf[0] + 3, hf[1] + 3], fill=P['G'])
    elif item == 'hook':
        a = np.radians(ang if ang is not None else 30)
        tip = hf + np.array([np.cos(a) * 18, -np.sin(a) * 18])
        d.line([tuple(hf - (tip - hf) * 0.3), tuple(tip)], fill=P['M1'], width=2)
        d.arc([tip[0] - 4, tip[1] - 4, tip[0] + 4, tip[1] + 4], 270, 120, fill=P['l'], width=2)
    elif item == 'magnifier':
        d.ellipse([hf[0] - 1, hf[1] - 6, hf[0] + 4, hf[1] - 1], outline=P['Y2']); d.point((hf[0] + 1, hf[1] - 4), fill=P['B5'])
    elif item == 'shears':
        d.line([tuple(hf), tuple(hf + [6, -5])], fill=P['L']); d.line([tuple(hf), tuple(hf + [7, -3])], fill=P['l'])
    elif item == 'leaf':
        d.polygon([tuple(hf + [-1, -1]), tuple(hf + [2, -5]), tuple(hf + [4, -1])], fill=(197, 138, 52, 255)); d.point(tuple(hf + [2, -3]), fill=(246, 221, 146, 255))
    elif item == 'quill':
        # длинное перо переписчика с каплей чернил на кончике
        a = np.radians(ang if ang is not None else 60)
        tip = hf + np.array([np.cos(a) * 14, -np.sin(a) * 14])
        d.line([tuple(hf), tuple(tip)], fill=P['W'])
        d.line([tuple(hf + [1, 0]), tuple(tip + [1, 1])], fill=P['L'])
        d.point(tuple(hf - (tip - hf) * 0.15), fill=P['D'])
        d.ellipse([hf[0] - 2, hf[1] + 1, hf[0] + 1, hf[1] + 4], fill=P['K'])
    elif item == 'bell':
        c = hb + np.array([-9, -6 * h])
        d.polygon([(c[0] - 10, c[1] + 14), (c[0] - 7, c[1] + 1), (c[0], c[1] - 2), (c[0] + 7, c[1] + 1), (c[0] + 10, c[1] + 14)], fill=P['Y0'])
        d.line([c[0] - 10, c[1] + 14, c[0] + 10, c[1] + 14], fill=P['Y2']); d.line([c[0] - 6, c[1] + 2, c[0] - 8, c[1] + 12], fill=P['Y1'])
        d.line([tuple(c + [0, 14]), tuple(c + [0, 16])], fill=P['Y1'])

def walk(n=8, amp=22, arm_amp=22):
    out = []
    for i in range(n):
        t = i / n * 2 * np.pi; s = np.sin(t)
        out.append(dict(ff=(amp * s, 6 + 18 * max(0, -np.cos(t)) * (1 if s < 0.3 else 0.3)),
                        bf=(-amp * s, 6 + 18 * max(0, np.cos(t)) * (1 if s > -0.3 else 0.3)),
                        fa=(-arm_amp * s * 0.8 + 4, -14), ba=(arm_amp * s * 0.8 - 4, -10), bob=int(abs(np.cos(t)) * 1.5)))
    return out
