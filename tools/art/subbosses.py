"""Подбоссы расширения (docs/EXPANSION.md). Процедурный пиксель-арт в палитре pix.PAL.

hookman (Багорщик, Сточные ходы): 128x112, опора [56,110]
  idle 4, walk 6, windup 3, throw 3, pull 4, sweep 5, sink 5, rise 4, hurt 2, death 6

usage: python3 subbosses.py <out_sprites_dir> [name ...]
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from pix import PAL, canvas, outline, glow
from npc import shade_pass
from mech import write_sheet

P = PAL


def finish(im):
    return outline(Image.fromarray(shade_pass(np.array(im))))


def white(im, k=0.75):
    a = np.array(im).astype(np.float32); m = a[..., 3] > 0
    a[m, :3] = a[m, :3] + (255 - a[m, :3]) * k
    return Image.fromarray(a.astype(np.uint8))


def fade(im, alpha):
    a = np.array(im); a[..., 3] = (a[..., 3] * alpha).astype(np.uint8); return Image.fromarray(a)


def sink_cut(im, depth, gy):
    """Опустить фигуру на depth пикселей под пол (линия gy) и срезать то, что ниже пола."""
    out = canvas(*im.size)
    out.alpha_composite(im, (0, int(depth)))
    a = np.array(out); a[gy + 1:, :, 3] = 0
    return Image.fromarray(a)


# ---------------------------------------------------------------- HOOKMAN
HW, HH, HPX, HGY = 128, 112, 56, 109


def hook_shape(d, x, y, ang, s=1.0, col=None):
    """Крюк багра: остриё и загиб. x,y — ушко, ang — куда смотрит остриё."""
    c, sn = math.cos(ang), math.sin(ang)
    def r(px, py):
        return (x + (px * c - py * sn) * s, y + (px * sn + py * c) * s)
    col = col or P['L']
    d.line([r(0, 0), r(9, 0)], fill=col, width=3)
    d.line([r(9, 0), r(12, 4), r(10, 9), r(6, 10)], fill=col, width=2)
    d.point(r(5, 9), fill=P['W'])
    d.point(r(9, -1), fill=P['W'])
    d.point(r(2, 1), fill=P['R1'])


def hookman(lean=0, arm=0.0, step=0, breath=0, hook='hand', mouth=0, drip=0, spin=0.0, tug=0):
    """lean: наклон вперёд (px); arm: -1 назад (замах) .. 0 вниз .. 1 вперёд (бросок);
    hook: 'hand' в руке, 'none' брошен, 'spin' крутит у ног (spin — угол); tug: откинулся назад, тянет цепь."""
    im = canvas(HW, HH); d = ImageDraw.Draw(im)
    cx = HPX - tug
    gy = HGY
    top = 22 + breath + max(0, lean // 3)
    # ноги: короткие, широко расставлены, в тяжёлых обмотках
    for s, k in ((-1, step), (1, -step)):
        fx = cx + s * 11 + k * 3
        d.polygon([(cx + s * 6, gy - 26), (cx + s * 15, gy - 26), (fx + s * 6, gy - 3), (fx - s * 5, gy - 3)], fill=P['B1'])
        d.rectangle([fx - 7, gy - 4, fx + 7, gy], fill=P['D'])
        for wy in range(gy - 22, gy - 4, 4):
            d.line([fx - 6 + (wy % 3), wy, fx + 6, wy + 1], fill=P['G'])
    # торс: огромный, горбатый, мокрый плащ шлюзника
    bx = cx + lean
    body = [(bx - 22, top + 16), (bx - 8, top + 4), (bx + 12, top + 6), (bx + 26, top + 20), (cx + 24, gy - 22),
            (cx + 28, gy - 12), (cx - 26, gy - 12), (cx - 24, gy - 26)]
    d.polygon(body, fill=P['B1'])
    d.polygon([(bx - 22, top + 16), (bx - 8, top + 4), (bx - 2, top + 8), (cx - 14, gy - 14), (cx - 26, gy - 12), (cx - 24, gy - 26)], fill=P['B2'])
    # фактура мокрой ткани: тёмные потёки сверху вниз
    for x in range(cx - 22, cx + 24, 4):
        y0 = top + 18 + (x * 7) % 11
        d.line([x, y0, x + (x % 2), gy - 16], fill=P['B0'] if x % 2 else P['B2'])
    # водоросли и лохмотья по подолу
    rng = np.random.default_rng(5)
    for x in range(cx - 25, cx + 28, 4):
        ln = int(rng.integers(4, 12)) + (drip if x % 8 == 0 else 0)
        d.line([x, gy - 13, x + int(rng.integers(-1, 2)), gy - 13 + ln], fill=P['G'] if x % 3 else hx_green())
    # широкий пояс с ржавыми цепями и висячим замком шлюза
    d.line([cx - 24, gy - 30, cx + 25, gy - 28], fill=P['D'], width=4)
    for x in range(cx - 20, cx + 24, 5):
        d.point((x, gy - 29 + (x % 2)), fill=P['R2'])
    d.rectangle([cx + 6, gy - 30, cx + 13, gy - 22], fill=P['Y0'])
    d.arc([cx + 7, gy - 35, cx + 12, gy - 28], 180, 360, fill=P['Y1'])
    d.point((cx + 9, gy - 26), fill=P['K'])
    # спина: горб, на нём проржавевший ошейник-обруч
    d.ellipse([bx - 18, top - 2, bx + 14, top + 18], fill=P['B1'])
    d.arc([bx - 18, top - 2, bx + 14, top + 18], 190, 300, fill=P['B3'])
    d.line([bx - 6, top + 10, bx + 14, top + 12], fill=P['R1'], width=3)
    d.line([bx - 5, top + 9, bx + 13, top + 11], fill=P['R3'])
    # голова: опущена вперёд, бледная, раздутая, капюшон из мешковины
    hx_, hy = bx + 14, top + 2
    d.polygon([(hx_ - 9, hy - 2), (hx_ + 2, hy - 8), (hx_ + 11, hy - 2), (hx_ + 12, hy + 10), (hx_ - 6, hy + 12)], fill=P['G'])
    d.ellipse([hx_ - 1, hy - 1, hx_ + 11, hy + 13], fill=P['B4'])
    d.ellipse([hx_ + 1, hy + 1, hx_ + 9, hy + 11], fill=P['B5'])
    d.point((hx_ + 6, hy + 4), fill=P['K']); d.point((hx_ + 9, hy + 4), fill=P['K'])
    d.point((hx_ + 6, hy + 5), fill=P['B2'])
    if mouth:
        d.line([hx_ + 5, hy + 9, hx_ + 9, hy + 9], fill=P['K']); d.point((hx_ + 7, hy + 10), fill=P['K'])
    else:
        d.line([hx_ + 6, hy + 9, hx_ + 8, hy + 9], fill=P['B2'])
    # капли с подбородка
    if drip:
        d.point((hx_ + 7, hy + 14 + drip % 3), fill=P['B5'])
    # левая рука (дальняя): висит, держит провисшую цепь
    d.line([bx - 12, top + 18, cx - 22, gy - 40], fill=P['B1'], width=6)
    d.ellipse([cx - 26, gy - 44, cx - 18, gy - 36], fill=P['B4'])
    # правая рука с крюком: arm -1..1
    sx, sy = bx + 12, top + 18
    ang = math.radians(100 - 85 * arm)       # arm 0 → вниз-вперёд, 1 → вперёд, -1 → назад-вверх
    ex, ey = sx + math.cos(ang) * 18, sy + math.sin(ang) * 18
    ang2 = ang - math.radians(20 if arm >= 0 else -30)
    hx2, hy2 = ex + math.cos(ang2) * 16, ey + math.sin(ang2) * 16
    d.line([sx, sy, ex, ey], fill=P['B2'], width=7)
    d.line([ex, ey, hx2, hy2], fill=P['B2'], width=6)
    d.ellipse([hx2 - 5, hy2 - 5, hx2 + 5, hy2 + 5], fill=P['B4'])
    d.point((hx2 + 2, hy2 - 2), fill=P['B5'])
    out = finish(im)
    out = glow(out, hx_ + 7, hy + 4, 7, (190, 225, 235), 0.6)
    d = ImageDraw.Draw(out)
    d.point((hx_ + 6, hy + 4), fill=(225, 245, 255, 255)); d.point((hx_ + 9, hy + 4), fill=(225, 245, 255, 255))
    # цепь от руки
    if hook == 'hand':
        # крюк висит под кулаком на короткой цепи
        cx2, cy2 = hx2 + 2, hy2 + 4
        for i in range(5):
            d.ellipse([cx2 - 1, cy2 + i * 3, cx2 + 1, cy2 + i * 3 + 2], outline=P['l'])
        hook_shape(d, cx2, cy2 + 16, math.radians(90 - 40 * arm), 1.6)
    elif hook == 'spin':
        r = 30
        hx3 = hx2 + math.cos(spin) * r; hy3 = min(gy - 4, hy2 + 10 + math.sin(spin) * r * 0.45)
        n = 8
        for i in range(n):
            k = i / n
            px, py = hx2 + (hx3 - hx2) * k, hy2 + (hy3 - hy2) * k
            d.point((px, py), fill=P['l'])
        hook_shape(d, hx3, hy3, spin + 1.6, 1.6)
        for i in range(1, 4):   # след
            a2 = spin - i * 0.35
            d.point((hx2 + math.cos(a2) * r, min(gy - 4, hy2 + 10 + math.sin(a2) * r * 0.45)), fill=(170, 200, 215, 180 - i * 50))
    elif hook == 'none':
        # цепь уходит вперёд из кадра — её дорисует игра
        pass
    return out


def hx_green():
    return (38, 52, 44, 255)


def hookman_sheet():
    idle = [hookman(breath=(0, 1, 1, 0)[k], drip=k) for k in range(4)]
    walk = [hookman(step=(-2, -1, 1, 2, 1, -1)[k], breath=k % 2, lean=2, drip=k) for k in range(6)]
    windup = [hookman(arm=-0.3, lean=-2), hookman(arm=-0.7, lean=-4, mouth=1), hookman(arm=-1.0, lean=-6, mouth=1)]
    throw = [hookman(arm=0.4, lean=4, hook='none', mouth=1), hookman(arm=1.0, lean=8, hook='none', mouth=1), hookman(arm=0.9, lean=6, hook='none')]
    pull = [hookman(arm=0.8, tug=t, lean=-3, hook='none', mouth=k % 2) for k, t in enumerate((2, 4, 6, 4))]
    sweep = [hookman(hook='spin', spin=k * 1.25, lean=2, step=(k % 2) * 2 - 1, mouth=1, arm=0.2) for k in range(5)]
    base = hookman(arm=0.0)
    sink = [sink_cut(hookman(lean=4 + k, breath=1), 6 + k * 18, HGY) for k in range(5)]
    rise = [sink_cut(hookman(arm=1.0, lean=6, mouth=1), 60 - k * 18, HGY) for k in range(4)]
    hurt = [white(hookman(lean=-4, mouth=1)), hookman(lean=-4, mouth=1)]
    death = [hookman(lean=-4, mouth=1), hookman(lean=0, breath=2, mouth=1, hook='none'),
             sink_cut(hookman(lean=6, breath=3, hook='none'), 10, HGY), sink_cut(hookman(lean=10, breath=3, hook='none'), 26, HGY),
             fade(sink_cut(hookman(lean=12, breath=3, hook='none'), 44, HGY), 0.7), fade(sink_cut(base, 70, HGY), 0.4)]
    return {'idle': (idle, 4, True), 'walk': (walk, 7, True), 'windup': (windup, 8, False), 'throw': (throw, 12, False),
            'pull': (pull, 8, True), 'sweep': (sweep, 14, True), 'sink': (sink, 10, False), 'rise': (rise, 12, False),
            'hurt': (hurt, 10, False), 'death': (death, 6, False)}


# ---------------------------------------------------------------- RINGER (Двое звонарей)
RW, RH, RPX, RGY = 96, 112, 44, 109


def ringer(robe=('R1', 'R2', 'R3'), lean=0, step=0, arm=0.0, bell_tilt=0, bell_off=0.0, collapse=0.0, glint=False):
    """Звонарь: высокий, в рясе, вместо головы — бронзовый колокол под капюшоном.
    arm: 0 — било у бедра, -1 — занесено над головой, 1 — ударило в пол.
    bell_off: 0..1 колокол сползает с плеч (смерть). collapse: 0..1 ряса оседает."""
    im = canvas(RW, RH); d = ImageDraw.Draw(im)
    c0, c1, c2 = (P[k] for k in robe)
    cx = RPX
    gy = RGY
    drop = int(collapse * 40)
    top = 20 + drop
    bx = cx + lean
    # ноги под рясой
    for s, k in ((-1, step), (1, -step)):
        fx = cx + s * 6 + k * 3
        d.rectangle([fx - 4, gy - 4, fx + 4, gy], fill=P['D'])
    # ряса: длинная, узкая у плеч, колоколом к подолу
    d.polygon([(bx - 10, top + 16), (bx + 10, top + 16), (cx + 14, gy - 30), (cx + 20, gy - 3), (cx - 20, gy - 3), (cx - 14, gy - 30)], fill=c1)
    d.polygon([(bx - 10, top + 16), (bx - 4, top + 16), (cx - 8, gy - 3), (cx - 20, gy - 3), (cx - 14, gy - 30)], fill=c2)
    for fx in (-9, -2, 6, 13):
        d.line([bx + fx * 0.4, top + 22, cx + fx, gy - 4], fill=c0)
    d.line([cx - 19, gy - 6, cx + 19, gy - 6], fill=P['Y0'])
    for x in range(cx - 18, cx + 19, 4):
        d.point((x, gy - 7), fill=P['Y1'])
    # верёвка-пояс с узлами, как колокольная
    d.line([cx - 13, gy - 44, cx + 13, gy - 42], fill=P['Y1'], width=2)
    for i in range(3):
        d.line([cx + 4 + i * 3, gy - 42, cx + 3 + i * 4, gy - 30 + i * 3], fill=P['Y0'])
    # колокол вместо головы, капюшон наброшен сверху
    hx_ = bx + 1 + int(bell_off * 16)
    hy = top - 2 + int(bell_off * (gy - top - 14))
    tilt = bell_tilt + int(bell_off * 6)
    d.polygon([(hx_ - 7 + tilt, hy - 2), (hx_ + 7 + tilt, hy - 2), (hx_ + 11, hy + 15), (hx_ + 13, hy + 18), (hx_ - 13, hy + 18), (hx_ - 11, hy + 15)], fill=P['Y1'])
    d.polygon([(hx_ - 7 + tilt, hy - 2), (hx_ - 3 + tilt, hy - 2), (hx_ - 8, hy + 18), (hx_ - 13, hy + 18), (hx_ - 11, hy + 15)], fill=P['Y2'])
    d.line([hx_ - 12, hy + 16, hx_ + 12, hy + 16], fill=P['Y0'])
    d.point((hx_ - 6, hy + 4), fill=P['Y3'])
    d.ellipse([hx_ - 2 + tilt, hy - 5, hx_ + 2 + tilt, hy - 1], outline=P['Y0'])  # ушко
    if bell_off < 0.3:
        # тёмная пустота под колоколом, в ней язык
        d.polygon([(hx_ - 11, hy + 18), (hx_ + 11, hy + 18), (hx_ + 6, hy + 21), (hx_ - 6, hy + 21)], fill=P['K'])
        d.ellipse([hx_ - 2, hy + 17, hx_ + 2, hy + 22], fill=P['l'])
        # капюшон спадает на плечи
        d.polygon([(hx_ - 13, hy + 10), (hx_ - 9, hy + 2), (hx_ - 15, hy + 22), (bx - 11, top + 20)], fill=c2)
        d.polygon([(hx_ + 13, hy + 10), (hx_ + 9, hy + 4), (hx_ + 14, hy + 22), (bx + 11, top + 20)], fill=c0)
    # руки и било
    sx, sy = bx + 8, top + 22
    ang = math.radians(80 - 55 * arm)
    if arm < 0:
        ang = math.radians(80 + 150 * arm)        # -1 → над головой
    ex, ey = sx + math.cos(ang) * 14, sy + math.sin(ang) * 14
    hx2, hy2 = ex + math.cos(ang - 0.3) * 13, ey + math.sin(ang - 0.3) * 13
    d.line([sx, sy, ex, ey], fill=c1, width=5)
    d.line([ex, ey, hx2, hy2], fill=c1, width=4)
    d.ellipse([hx2 - 3, hy2 - 3, hx2 + 3, hy2 + 3], fill=P['S2'])
    # било: тяжёлый железный язык на рукояти
    ca = ang + (0.9 if arm >= 0 else -0.6)
    tx, ty = hx2 + math.cos(ca) * 24, hy2 + math.sin(ca) * 24
    d.line([hx2, hy2, tx, ty], fill=P['M1'], width=3)
    d.ellipse([tx - 6, ty - 6, tx + 6, ty + 6], fill=P['g'])
    d.ellipse([tx - 4, ty - 5, tx + 2, ty + 1], fill=P['l'])
    d.line([bx - 8, top + 22, cx - 16, gy - 40], fill=c2, width=5)
    out = finish(im)
    if glint:
        out = glow(out, int(hx_), int(hy + 8), 14, (255, 225, 150), 0.6)
    return out


def ringer_sheet(robe):
    R = lambda **k: ringer(robe=robe, **k)
    idle = [R(bell_tilt=(0, 1, 0, -1)[k]) for k in range(4)]
    walk = [R(step=(-2, -1, 1, 2, 1, -1)[k], lean=1, bell_tilt=(k % 2)) for k in range(6)]
    windup = [R(arm=-0.4, lean=-1), R(arm=-0.8, lean=-2, glint=True), R(arm=-1.0, lean=-3, glint=True)]
    slam = [R(arm=0.5, lean=3), R(arm=1.0, lean=5, bell_tilt=2), R(arm=0.9, lean=4, bell_tilt=1)]
    toll = [R(bell_tilt=t, glint=k % 2 == 0) for k, t in enumerate((3, -3, 2, -2))]
    charge = [R(lean=8, step=(-2, 2, -2, 2)[k], bell_tilt=4, arm=0.3) for k in range(4)]
    hurt = [white(R(lean=-2, bell_tilt=-2)), R(lean=-2, bell_tilt=-2)]
    death = [R(bell_tilt=-3), R(bell_off=0.25, collapse=0.1), R(bell_off=0.5, collapse=0.3), R(bell_off=0.8, collapse=0.55),
             R(bell_off=1.0, collapse=0.8), fade(R(bell_off=1.0, collapse=0.95), 0.75)]
    return {'idle': (idle, 4, True), 'walk': (walk, 8, True), 'windup': (windup, 8, False), 'slam': (slam, 12, False),
            'toll': (toll, 10, True), 'charge': (charge, 12, True), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}


SHEETS = {
    'hookman': (hookman_sheet, HW, HH, [HPX, HGY + 1]),
    'ringer_elder': (lambda: ringer_sheet(('R0', 'R1', 'R2')), RW, RH, [RPX, RGY + 1]),
    'ringer_younger': (lambda: ringer_sheet(('D', 'G', 'g')), RW, RH, [RPX, RGY + 1]),
}

if __name__ == '__main__':
    out = sys.argv[1]
    names = sys.argv[2:] or list(SHEETS)
    for name in names:
        fn, fw, fh, piv = SHEETS[name]
        os.makedirs(f'{out}/enemies/{name}', exist_ok=True)
        write_sheet(fn(), fw, fh, piv, f'{out}/enemies/{name}/{name}')
        print(name)
