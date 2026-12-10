"""Traveler v3: rig-drawn pixel sprite. Proportions: small hooded head, broad shoulders with a mantle,
narrow waist, long legs, forward lean, long scarf that trails behind. Dark clothes, burgundy scarf, staff.
Frame 112x112 (room for the full staff arc), faces right, feet on y=92, pivot (44,93)."""
import json, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, outline

FW, FH, GY, PX = 112, 112, 92, 44
THIGH, SHIN, TORSO, UARM, FARM = 13, 14, 16, 9, 9

def P(k): return PAL[k]

def vec(deg, ln):  # deg measured from straight down, positive = forward (right)
    r = np.radians(deg); return np.array([np.sin(r) * ln, np.cos(r) * ln])

def poly_limb(d, a, b, w0, w1, col):
    a, b = np.array(a, float), np.array(b, float)
    v = b - a; n = np.array([-v[1], v[0]]); n = n / (np.linalg.norm(n) + 1e-6)
    pts = [tuple(a + n * w0 / 2), tuple(b + n * w1 / 2), tuple(b - n * w1 / 2), tuple(a - n * w0 / 2)]
    d.polygon(pts, fill=col)
    return pts

def leg(d, hip, thigh, bend, front):
    knee = hip + vec(thigh, THIGH)
    foot = knee + vec(thigh - bend, SHIN)
    trous, boot, hi = (P('H2'), P('M1'), P('M3')) if front else (P('H1'), P('M0'), P('M2'))
    poly_limb(d, hip, knee, 5, 4, trous)
    mid = knee + (foot - knee) * 0.45
    poly_limb(d, knee, mid, 4, 4, trous)
    poly_limb(d, mid, foot, 4, 3, boot)
    d.line([tuple(mid + [1, 0]), tuple(foot + [1, -1])], fill=hi)       # boot shine
    toe = foot + vec(thigh - bend + 90, 4)
    d.line([tuple(foot), tuple(toe)], fill=boot, width=3)
    d.point(tuple(knee + [1, 0]), fill=hi)
    return foot

def arm(d, sh, upper, bend, front):
    el = sh + vec(upper, UARM)
    hand = el + vec(upper + bend, FARM)
    c, c2 = (P('H2'), P('H3')) if front else (P('H1'), P('H2'))
    poly_limb(d, sh, el, 5, 4, c)
    poly_limb(d, el, hand, 4, 3, c)
    d.line([tuple(sh + [-1, 1]), tuple(el + [-1, 0])], fill=c2)
    d.rectangle([hand[0] - 1, hand[1] - 1, hand[0] + 1, hand[1] + 1], fill=P('M1'))   # gloved hand
    d.point(tuple(hand + [-1, -1]), fill=P('M3'))
    return hand

def scarf(d, neck, phase, flow):
    """flow 0 = hangs down-back, 1 = streams straight back (running)."""
    pts = []
    for i in range(12):
        t = i / 11
        x = neck[0] - 3 - t * (8 + 16 * flow)
        y = neck[1] + 1 + t * (14 * (1 - flow) + 3) + np.sin(phase + t * 5) * (1 + 2 * flow) * t
        pts.append((x, y))
    for i in range(len(pts) - 1):
        w = max(1, int(4 - i * 0.3))
        d.line([pts[i], pts[i + 1]], fill=P('R2') if i % 4 else P('R3'), width=w)
    d.line([pts[-2], pts[-1]], fill=P('R1'), width=1)

def scarf_wrap(d, neck):
    d.ellipse([neck[0] - 4, neck[1] - 1, neck[0] + 4, neck[1] + 3], fill=P('R2'))
    d.line([neck[0] - 3, neck[1], neck[0] + 3, neck[1]], fill=P('R3'))

def cape(d, sh_back, hip, phase, flow):
    """Tattered half-cape hanging from the back shoulder."""
    top = np.array(sh_back) + [-1, 0]
    ln = 22
    end = top + np.array([-4 - 10 * flow + np.sin(phase) * 1.5, ln - 6 * flow])
    pts = [tuple(top + [3, -1]), tuple(top + [-3, 1]), tuple(end + [-3, 0])]
    for k in range(4):  # ragged hem
        pts.append(tuple(end + [k * 2.5 - 2, (2 if k % 2 else -1)]))
    pts.append(tuple(np.array(hip) + [-1, 2]))
    d.polygon(pts, fill=P('H1'))
    d.line([pts[0], pts[1], pts[2]], fill=P('H3'))

def hood(d, head, lean):
    hx, hy = head
    pts = [(hx - 3, hy + 4), (hx - 5, hy - 1), (hx - 8, hy - 4), (hx - 5, hy - 5), (hx - 2, hy - 6), (hx + 1, hy - 5), (hx + 3, hy - 3), (hx + 4, hy - 1),
           (hx + 4, hy + 1), (hx + 3, hy + 4), (hx - 1, hy + 5)]
    d.polygon(pts, fill=P('H2'))
    d.line([(hx - 8, hy - 4), (hx - 5, hy - 5), (hx - 2, hy - 6), (hx + 1, hy - 5)], fill=P('H4'))
    d.line([(hx - 5, hy - 1), (hx - 8, hy - 4)], fill=P('H3'))
    # face: hood pushed back enough to show a calm profile (skin, brow, eye, nose, mouth)
    d.polygon([(hx, hy - 3), (hx + 3, hy - 3), (hx + 4, hy - 1), (hx + 5, hy + 1), (hx + 4, hy + 2), (hx + 4, hy + 4), (hx + 2, hy + 5), (hx, hy + 4)], fill=P('S2'))
    d.line([(hx + 3, hy - 2), (hx + 4, hy - 1)], fill=P('S3')); d.point((hx + 5, hy + 1), fill=P('S3'))   # lit brow ridge + nose tip
    d.line([(hx + 1, hy - 2), (hx + 3, hy - 2)], fill=P('H1'))      # brow / hood shadow line
    d.point((hx + 3, hy - 1), fill=P('K'))                           # eye
    d.point((hx + 3, hy + 3), fill=P('S1'))                          # mouth
    d.line([(hx, hy - 2), (hx, hy + 4)], fill=P('S1'))               # shadow under the hood edge
    d.point((hx + 4, hy + 4), fill=P('S1'))                          # chin

def torso(d, hip, neck, lean):
    up = (neck - hip) / np.linalg.norm(neck - hip); n = np.array([-up[1], up[0]])   # n points forward-ish
    sh_f, sh_b = neck + n * 7 + up * -1, neck + n * -7 + up * -1
    w_f, w_b = hip + n * 4, hip + n * -4
    # coat body
    d.polygon([tuple(sh_b), tuple(sh_f), tuple(w_f + up * -0), tuple(w_b)], fill=P('G'))
    d.line([tuple((sh_b + sh_f) / 2 + up * -1), tuple((w_b + w_f) / 2)], fill=P('D'))   # coat seam
    # long coat skirt split at the front (behind front thigh, over back thigh)
    d.polygon([tuple(w_b), tuple(w_f), tuple(w_f + [2, 9]), tuple(w_b + [-3, 11])], fill=P('H1'))
    d.line([tuple(w_b), tuple(w_b + [-3, 11])], fill=P('H3'))
    # mantle over the shoulders (broadens the silhouette)
    m0 = neck + up * 1
    d.polygon([tuple(m0 + n * 9 + up * -2), tuple(m0 + n * -9 + up * -2), tuple(m0 + n * -7 + up * -7), tuple(m0 + n * 7 + up * -8)], fill=P('H1'))
    d.line([tuple(m0 + n * 9 + up * -2), tuple(m0 + n * -9 + up * -2)], fill=P('H4'))
    # chest strap + belt
    d.line([tuple(sh_f + up * -1), tuple(w_b + up * 3)], fill=P('Y0'))
    d.line([tuple(w_f + up * 2), tuple(w_b + up * 2)], fill=P('Y0'), width=2)
    bc = (w_f + w_b) / 2 + up * 2; d.point(tuple(bc + n * -1), fill=P('Y3'))
    # rim light on the back edge
    d.line([tuple(sh_b), tuple(w_b)], fill=P('H3'))
    # satchel at the back hip
    s = w_b - n * 1 + up * 1
    d.rectangle([s[0] - 3, s[1] - 1, s[0] + 1, s[1] + 4], fill=P('S1')); d.line([s[0] - 3, s[1] - 1, s[0] + 1, s[1] - 1], fill=P('S2'))
    return sh_f, sh_b

def staff_draw(d, hand, deg, grip=0.35):
    """deg: direction of the long (striking) end, 0 = forward, 90 = up, -90 = down."""
    r = np.radians(deg); dvec = np.array([np.cos(r), -np.sin(r)])
    L = 46
    tip = hand + dvec * L * (1 - grip); knob = hand - dvec * L * grip
    d.line([tuple(knob), tuple(tip)], fill=P('Y1'), width=2)
    d.line([tuple(knob), tuple(hand)], fill=P('Y2'), width=1)
    d.rectangle([knob[0] - 1, knob[1] - 1, knob[0] + 1, knob[1] + 1], fill=P('Y2'))
    d.point(tuple(tip), fill=P('Y3'))

def pose(lean=6, bob=0, ff=(8, 4), bf=(-8, 4), fa=(30, -60), ba=(-15, -10), staff=None, staff_back=False,
         scarf_flow=0.2, phase=0.0, dx=0, slash=None, flash=False, crouch=0):
    im = Image.new('RGBA', (FW, FH)); d = ImageDraw.Draw(im)
    # hip height from the planted (lower) leg so feet touch the ground
    def leg_drop(th, bd): return (vec(th, THIGH) + vec(th - bd, SHIN))[1]
    drop = max(leg_drop(*ff), leg_drop(*bf))
    hip = np.array([PX + dx, GY - drop - bob + crouch])
    neck = hip + vec(180 - lean, TORSO) * [1, 1]
    neck = hip + np.array([np.sin(np.radians(lean)) * TORSO, -np.cos(np.radians(lean)) * TORSO])
    head = neck + np.array([np.sin(np.radians(lean)) * 6 + 1, -6])
    up = (neck - hip) / TORSO; n = np.array([-up[1], up[0]])
    sh_b = neck - n * 6 + up * -2; sh_f = neck + n * 6 + up * -2
    cape(d, sh_b, hip, phase, scarf_flow)
    scarf(d, neck + [-2, 1], phase, scarf_flow)
    hb = arm(d, sh_b, *ba, front=False)
    if staff and staff_back: staff_draw(d, hb, staff)
    leg(d, hip + [-1, 0], *bf, front=False)
    torso(d, hip, neck, lean)
    leg(d, hip + [1, 0], *ff, front=True)
    scarf_wrap(d, neck + [0, 1])
    hood(d, head, lean)
    hf = arm(d, sh_f, *fa, front=True)
    if staff is not None and not staff_back: staff_draw(d, hf, staff)
    im = outline(im)
    a = np.array(im).astype(np.float32); op = a[..., 3] > 0
    inner = op & ~np.all(a[..., :3] == np.array(PAL['K'][:3]), axis=-1)
    # rim light from upper-left: interior pixels touching the outline on the left/top
    K = np.all(a[..., :3] == np.array(PAL['K'][:3]), axis=-1) & op
    lk = np.zeros_like(op); lk[:, 1:] = K[:, :-1]
    uk = np.zeros_like(op); uk[1:, :] = K[:-1, :]
    a[inner & (lk | uk), :3] = a[inner & (lk | uk), :3] * 1.45 + 10
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if slash:
        fx = Image.new('RGBA', (FW, FH)); fd = ImageDraw.Draw(fx)
        c = hf + (np.array([0, 22]) if fa[0] > 120 else np.array([0, -14]) if staff is not None and staff < -60 else np.array([0, 0]))
        for r, col, w in ((42, 'B4', 2), (39, 'W', 3), (35, 'B5', 2), (31, 'B3', 1)):
            fd.arc([c[0] - r, c[1] - r, c[0] + r, c[1] + r], -slash[1], -slash[0], fill=P(col), width=w)
        im.alpha_composite(fx)
    if flash:
        a = np.array(im).astype(np.float32); m = a[..., 3] > 0
        a[m, :3] = a[m, :3] * 0.3 + np.array([214, 207, 194]) * 0.7
        im = Image.fromarray(a.astype(np.uint8))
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

ANIMS = {
    'idle': ([pose(phase=p, bob=b, fa=(18, -40), ba=(-4, -40), staff=104, staff_back=True) for p, b in ((0, 0), (0.8, 0), (1.6, 1), (2.4, 1))], 4, True),
    'walk': (walk_cycle(8, 24), 10, True),
    'run': (walk_cycle(8, 38, run=True), 14, True),
    'jump': ([pose(lean=8, ff=(55, 80), bf=(-15, 30), fa=(60, -40), ba=(-40, -50), staff=150, staff_back=True, scarf_flow=0.1, phase=1)], 1, False),
    'fall': ([pose(lean=4, ff=(18, 20), bf=(-12, 10), fa=(130, -30), ba=(-60, -40), staff=140, staff_back=True, scarf_flow=0.0, phase=2)], 1, False),
    'land': ([pose(lean=14, ff=(35, 70), bf=(-20, 60), fa=(30, -50), ba=(-20, -40), staff=110, staff_back=True, crouch=5, phase=0.5)], 1, False),
    # 7 frames @14fps (0.5 s): 0-1 wind-up, 2 STRIKE (active), 3 follow-through (active), 4 hold, 5-6 recover.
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

def frame(*a, **k):  # compatibility helper for demo scripts: standing frame
    return ANIMS['idle'][0][0]

def sheet(png, js):
    names = list(ANIMS); cols = max(len(ANIMS[n][0]) for n in names)
    im = Image.new('RGBA', (cols * FW, len(names) * FH))
    meta = {'frame_w': FW, 'frame_h': FH, 'pivot': [PX, GY + 1], 'facing': 'right',
            'note': 'pivot = ground point under the hip', 'animations': {}}
    for r, n in enumerate(names):
        frames, fps, loop = ANIMS[n]
        for c, f in enumerate(frames): im.alpha_composite(f, (c * FW, r * FH))
        meta['animations'][n] = {'row': r, 'frames': len(frames), 'fps': fps, 'loop': loop}
    im.save(png); json.dump(meta, open(js, 'w'), indent=2, ensure_ascii=False)
    return im

if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '.'
    im = sheet(f'{out}/hero.png', f'{out}/hero.json')
    bg = Image.new('RGBA', im.size, PAL['B3']); bg.alpha_composite(im)
    bg.resize((im.width * 3, im.height * 3), Image.NEAREST).save(f'{out}/hero_preview.png')
