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


# ---------------------------------------------------------------- BINDER (Переплётчик)
BW, BH, BPX, BGY = 96, 112, 46, 109


def binder(lean=0, step=0, arm=0.0, crouch=0, needle=True, pull=0, mouth=0, apron_page=0, fall=0.0):
    """Переплётчик: сутулый, в кожаном фартуке, очки, на поясе катушки ниток;
    в руке огромная игла (как копьё). arm: -1 занесена за плечо, 0 у бедра, 1 вперёд.
    crouch: присел перед прыжком (px). pull: тянет нить на себя (px отклонения)."""
    im = canvas(BW, BH); d = ImageDraw.Draw(im)
    cx = BPX - pull
    gy = BGY
    top = 30 + crouch + int(fall * 40)
    bx = cx + lean
    # ноги
    for s, k in ((-1, step), (1, -step)):
        fx = cx + s * 6 + k * 3
        d.polygon([(cx + s * 3, gy - 26 + crouch // 2), (cx + s * 9, gy - 26 + crouch // 2), (fx + s * 4, gy - 3), (fx - s * 3, gy - 3)], fill=P['M1'])
        d.rectangle([fx - 5, gy - 4, fx + 5, gy], fill=P['K'])
    # туловище в серой рубахе, сутулое
    d.polygon([(bx - 12, top + 10), (bx + 8, top + 6), (bx + 16, top + 18), (cx + 14, gy - 24 + crouch // 2), (cx - 14, gy - 24 + crouch // 2), (cx - 15, top + 24)], fill=P['g'])
    d.polygon([(bx - 12, top + 10), (bx - 4, top + 8), (cx - 6, gy - 24), (cx - 14, gy - 24), (cx - 15, top + 24)], fill=P['l'])
    # кожаный фартук с заплатами-страницами
    d.polygon([(bx - 6, top + 16), (bx + 12, top + 16), (cx + 16, gy - 10), (cx - 12, gy - 10)], fill=P['S1'])
    d.polygon([(bx - 6, top + 16), (bx - 1, top + 16), (cx - 6, gy - 10), (cx - 12, gy - 10)], fill=P['S2'])
    d.line([bx - 6, top + 16, bx + 12, top + 16], fill=P['M0'])
    for i, (px, py) in enumerate(((cx - 2, gy - 34), (cx + 6, gy - 22), (cx - 6, gy - 18))):
        if i <= apron_page + 1:
            d.rectangle([px, py, px + 5, py + 6], fill=P['W']); d.line([px + 1, py + 2, px + 4, py + 2], fill=P['l']); d.line([px + 1, py + 4, px + 3, py + 4], fill=P['l'])
    # пояс с катушками
    d.line([cx - 14, gy - 34, cx + 14, gy - 33], fill=P['M0'], width=3)
    for i, col in enumerate(('R2', 'Y2', 'B4')):
        x = cx - 11 + i * 7
        d.rectangle([x, gy - 37, x + 4, gy - 30], fill=P[col]); d.line([x - 1, gy - 37, x + 5, gy - 37], fill=P['M2']); d.line([x - 1, gy - 30, x + 5, gy - 30], fill=P['M2'])
    # голова: лысеющая, седой венчик, круглые очки, нос вниз
    hx_, hy = bx + 10, top - 4
    d.ellipse([hx_ - 8, hy, hx_ + 7, hy + 15], fill=P['S2'])
    d.arc([hx_ - 9, hy + 1, hx_ + 6, hy + 14], 120, 250, fill=P['W'], width=2)
    d.ellipse([hx_ + 1, hy + 5, hx_ + 5, hy + 9], outline=P['Y2'])
    d.point((hx_ + 3, hy + 7), fill=P['O3'])
    d.line([hx_ + 6, hy + 8, hx_ + 8, hy + 11], fill=P['S1'])
    if mouth:
        d.line([hx_ + 2, hy + 12, hx_ + 5, hy + 12], fill=P['K'])
    # дальняя рука держит пучок нитей
    d.line([bx - 8, top + 14, cx - 16, gy - 42], fill=P['g'], width=4)
    d.ellipse([cx - 19, gy - 45, cx - 13, gy - 39], fill=P['S2'])
    # ближняя рука с иглой
    sx, sy = bx + 10, top + 16
    ang = math.radians(70 - 70 * arm) if arm >= 0 else math.radians(70 - 160 * arm)
    ex, ey = sx + math.cos(ang) * 13, sy + math.sin(ang) * 13
    d.line([sx, sy, ex, ey], fill=P['g'], width=5)
    d.ellipse([ex - 3, ey - 3, ex + 3, ey + 3], fill=P['S2'])
    out = finish(im)
    d = ImageDraw.Draw(out)
    if needle:
        na = math.radians(-60 if arm < 0 else (90 - 90 * arm))
        if arm < 0:
            na = math.radians(200)
        L = 30
        tx, ty = ex + math.cos(na) * L, ey + math.sin(na) * L
        bx2, by2 = ex - math.cos(na) * 8, ey - math.sin(na) * 8
        d.line([bx2, by2, tx, ty], fill=P['L'], width=2)
        d.point((tx, ty), fill=P['W'])
        d.ellipse([bx2 - 2, by2 - 2, bx2 + 2, by2 + 2], outline=P['L'])
        d.line([bx2, by2, bx2 - 4, by2 + 10], fill=P['R3'])   # нитка из ушка
    return out


def binder_sheet():
    idle = [binder(apron_page=k % 2, lean=(0, 0, 1, 0)[k]) for k in range(4)]
    walk = [binder(step=(-2, -1, 1, 2, 1, -1)[k], lean=1) for k in range(6)]
    windup = [binder(arm=-0.3, lean=-2), binder(arm=-0.7, lean=-3, mouth=1), binder(arm=-1.0, lean=-4, mouth=1)]
    throw = [binder(arm=0.6, lean=4, needle=False), binder(arm=1.0, lean=6, needle=False, mouth=1), binder(arm=0.8, lean=5, needle=False)]
    pull = [binder(arm=0.6, pull=p, lean=-2, needle=False, mouth=k % 2) for k, p in enumerate((2, 4, 5, 4))]
    jump = [binder(crouch=6, lean=3), binder(crouch=10, lean=4, mouth=1), binder(crouch=-4, lean=2, arm=-1.0)]
    land = [binder(crouch=10, arm=1.0, lean=6), binder(crouch=8, arm=1.0, lean=6, mouth=1), binder(crouch=6, arm=0.9, lean=5)]
    hurt = [white(binder(lean=-3, mouth=1)), binder(lean=-3, mouth=1)]
    death = [binder(lean=-3, mouth=1), binder(lean=0, crouch=6, needle=False), binder(lean=3, crouch=14, needle=False),
             binder(lean=5, fall=0.3, needle=False), fade(binder(lean=6, fall=0.5, needle=False), 0.7), fade(binder(lean=6, fall=0.6, needle=False), 0.35)]
    return {'idle': (idle, 4, True), 'walk': (walk, 8, True), 'windup': (windup, 8, False), 'throw': (throw, 12, False),
            'pull': (pull, 8, True), 'jump': (jump, 10, False), 'land': (land, 10, False), 'hurt': (hurt, 10, False),
            'death': (death, 6, False)}


# ---------------------------------------------------------------- PENDULUM (Маятник)
PW_, PH_, PPX, PGY = 96, 96, 48, 48     # опора — центр диска


def pendulum(glow_k=0.0, crack=0, eyes=True, hand=0, tilt=0):
    """Диск маятника: бронзовый, с циферблатом без стрелок; к нему прирос служитель —
    торс и руки обхватывают обод, лицо в центре циферблата."""
    im = canvas(PW_, PH_); d = ImageDraw.Draw(im)
    cx, cy = PPX, PGY
    R = 30
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=P['Y1'])
    d.ellipse([cx - R + 3, cy - R + 3, cx + R - 3, cy + R - 3], fill=P['Y0'])
    d.arc([cx - R, cy - R, cx + R, cy + R], 200, 320, fill=P['Y3'], width=2)
    d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=P['W'])
    d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=P['L'])
    for i in range(12):
        a = i * math.tau / 12
        x0, y0 = cx + math.cos(a) * 17, cy + math.sin(a) * 17
        x1, y1 = cx + math.cos(a) * 20, cy + math.sin(a) * 20
        d.line([x0, y0, x1, y1], fill=P['G'], width=2 if i % 3 == 0 else 1)
    # лицо служителя в центре: серое, глаза закрыты или открыты
    d.ellipse([cx - 9, cy - 11, cx + 9, cy + 9], fill=P['S2'])
    d.polygon([(cx - 10, cy - 8), (cx, cy - 15), (cx + 10, cy - 8), (cx + 9, cy - 3), (cx - 9, cy - 3)], fill=P['G'])   # капюшон
    if eyes:
        d.line([cx - 5, cy - 2, cx - 2, cy - 2], fill=P['K']); d.line([cx + 2, cy - 2, cx + 5, cy - 2], fill=P['K'])
    else:
        d.point((cx - 4, cy - 2), fill=P['O3']); d.point((cx + 4, cy - 2), fill=P['O3'])
    d.line([cx - 2, cy + 4, cx + 2, cy + 4], fill=P['S1'])
    # руки, вросшие в обод
    for s in (-1, 1):
        ax = cx + s * (12 + hand)
        d.line([cx + s * 8, cy + 6, ax + s * 8, cy + 18, cx + s * 18, cy + 26], fill=P['G'], width=4)
        d.ellipse([cx + s * 18 - 3, cy + 23, cx + s * 18 + 3, cy + 29], fill=P['S2'])
    # трещины
    rng = np.random.default_rng(11)
    for k in range(crack):
        a = rng.uniform(0, math.tau); x, y = cx + math.cos(a) * 26, cy + math.sin(a) * 26
        for _ in range(4):
            nx, ny = x + rng.integers(-5, 6), y + rng.integers(-5, 6)
            d.line([x, y, nx, ny], fill=P['K']); x, y = nx, ny
    out = finish(im)
    if tilt:
        out = out.rotate(tilt, resample=Image.NEAREST)
    if glow_k > 0:
        out = glow(out, cx, cy, 40, (255, 235, 180), 0.5 * glow_k)
    return out


def pendulum_sheet():
    idle = [pendulum(hand=(0, 1, 2, 1)[k]) for k in range(4)]
    freeze = [pendulum(glow_k=k / 3, eyes=False) for k in range(4)]
    hurt = [white(pendulum(eyes=False)), pendulum(eyes=False)]
    death = [pendulum(crack=2, eyes=False), pendulum(crack=4), pendulum(crack=6, tilt=8), pendulum(crack=8, tilt=16),
             fade(pendulum(crack=10, tilt=24), 0.6), fade(pendulum(crack=12, tilt=30), 0.3)]
    return {'idle': (idle, 6, True), 'freeze': (freeze, 8, False), 'hurt': (hurt, 10, False), 'death': (death, 6, False)}


# ---------------------------------------------------------------- NAMELESS (Безымянный)
NW, NH, NPX, NGY = 96, 120, 46, 117


def nameless(lean=0, step=0, arm=0.0, lamp=True, lamp_k=0.6, raise_=0.0, crouch=0, fall=0.0):
    """Безымянный: высокий, худой, в длинном пальто и широкополой шляпе; лица нет —
    гладкий бледный овал. В руке фонарь на цепи. arm: -1 фонарь занесён назад, 0 у бедра,
    1 выброшен вперёд. raise_: обе руки вверх (зовёт имена)."""
    im = canvas(NW, NH); d = ImageDraw.Draw(im)
    cx, gy = NPX, NGY
    top = 22 + crouch + int(fall * 50)
    bx = cx + lean
    for s, k in ((-1, step), (1, -step)):
        fx = cx + s * 5 + k * 3
        d.polygon([(cx + s * 2, gy - 34), (cx + s * 8, gy - 34), (fx + s * 3, gy - 3), (fx - s * 3, gy - 3)], fill=P['D'])
        d.rectangle([fx - 4, gy - 4, fx + 5, gy], fill=P['K'])
    # пальто до щиколоток, полы расходятся
    d.polygon([(bx - 11, top + 18), (bx + 11, top + 18), (cx + 17, gy - 10), (cx + 6, gy - 6), (cx - 6, gy - 6), (cx - 17, gy - 10)], fill=P['M1'])
    d.polygon([(bx - 11, top + 18), (bx - 4, top + 18), (cx - 7, gy - 7), (cx - 17, gy - 10)], fill=P['M0'])
    d.line([bx + 1, top + 20, cx + 1, gy - 8], fill=P['M0'])
    for i in range(4):
        d.point((bx + 3, top + 26 + i * 9), fill=P['Y1'])
    # шея, голова-овал без лица
    hx, hy = bx + 2, top
    d.rectangle([hx - 2, hy + 12, hx + 3, hy + 19], fill=P['S2'])
    d.ellipse([hx - 7, hy - 2, hx + 7, hy + 15], fill=P['L'])
    d.arc([hx - 7, hy - 2, hx + 7, hy + 15], 300, 60, fill=P['W'])
    # шляпа
    d.rectangle([hx - 14, hy + 1, hx + 15, hy + 3], fill=P['K'])
    d.polygon([(hx - 8, hy + 1), (hx - 7, hy - 9), (hx + 8, hy - 9), (hx + 9, hy + 1)], fill=P['D'])
    d.line([hx - 8, hy - 1, hx + 9, hy - 1], fill=P['R1'])
    # дальняя рука
    if raise_ > 0:
        d.line([bx - 8, top + 22, bx - 12, top + 22 - int(26 * raise_)], fill=P['M1'], width=4)
        d.ellipse([bx - 15, top + 18 - int(26 * raise_), bx - 9, top + 24 - int(26 * raise_)], fill=P['L'])
    else:
        d.line([bx - 8, top + 22, cx - 13, gy - 46], fill=P['M0'], width=4)
        d.ellipse([cx - 16, gy - 49, cx - 10, gy - 43], fill=P['L'])
    # ближняя рука с фонарём
    sx, sy = bx + 8, top + 22
    if raise_ > 0:
        ex, ey = bx + 12, top + 22 - int(26 * raise_)
    else:
        ang = math.radians(80 - 75 * arm) if arm >= 0 else math.radians(80 - 150 * arm)
        ex, ey = sx + math.cos(ang) * 18, sy + math.sin(ang) * 18
    d.line([sx, sy, ex, ey], fill=P['M1'], width=4)
    d.ellipse([ex - 3, ey - 3, ex + 3, ey + 3], fill=P['L'])
    out = finish(im)
    if lamp:
        d = ImageDraw.Draw(out)
        lx, ly = ex + (4 if arm >= 0 else -4), ey + 12
        d.line([ex, ey, lx, ly - 6], fill=P['G'])
        d.rectangle([lx - 4, ly - 6, lx + 4, ly + 5], fill=P['K'])
        d.rectangle([lx - 3, ly - 4, lx + 3, ly + 3], fill=P['Y2'] if lamp_k > 0.3 else P['O1'])
        d.point((lx, ly - 1), fill=P['W'])
        if lamp_k > 0:
            out = glow(out, int(lx), int(ly), 18, (255, 220, 140), lamp_k)
    return out


def nameless_sheet():
    idle = [nameless(lamp_k=(0.5, 0.6, 0.7, 0.6)[k], lean=(0, 0, 1, 0)[k]) for k in range(4)]
    walk = [nameless(step=(-2, -1, 1, 2, 1, -1)[k], lean=1) for k in range(6)]
    windup = [nameless(arm=-0.4, lean=-2), nameless(arm=-0.8, lean=-3, lamp_k=0.8), nameless(arm=-1.0, lean=-4, lamp_k=1.0)]
    swing = [nameless(arm=0.4, lean=4, lamp_k=1.0), nameless(arm=1.0, lean=6, lamp_k=1.0), nameless(arm=0.8, lean=5, lamp_k=0.7)]
    vanish = [fade(nameless(lamp_k=0.2), a) for a in (0.8, 0.55, 0.3, 0.1)]
    appear = [fade(nameless(lamp_k=0.4, arm=-0.6), a) for a in (0.15, 0.4, 0.7, 1.0)]
    call = [nameless(raise_=r, lamp_k=0.9) for r in (0.4, 0.8, 1.0, 1.0)]
    hurt = [white(nameless(lean=-3)), nameless(lean=-3)]
    death = [nameless(lean=-3, lamp_k=0.3), nameless(crouch=6, lamp_k=0.2), nameless(crouch=14, lamp=False),
             nameless(fall=0.3, lamp=False), fade(nameless(fall=0.5, lamp=False), 0.6), fade(nameless(fall=0.6, lamp=False), 0.3)]
    return {'idle': (idle, 4, True), 'walk': (walk, 8, True), 'windup': (windup, 8, False), 'swing': (swing, 12, False),
            'vanish': (vanish, 10, False), 'appear': (appear, 10, False), 'call': (call, 8, False), 'hurt': (hurt, 10, False),
            'death': (death, 6, False)}


SHEETS = {
    'hookman': (hookman_sheet, HW, HH, [HPX, HGY + 1]),
    'ringer_elder': (lambda: ringer_sheet(('R0', 'R1', 'R2')), RW, RH, [RPX, RGY + 1]),
    'pendulum': (pendulum_sheet, PW_, PH_, [PPX, PGY]),
    'binder': (binder_sheet, BW, BH, [BPX, BGY + 1]),
    'ringer_younger': (lambda: ringer_sheet(('D', 'G', 'g')), RW, RH, [RPX, RGY + 1]),
    'nameless': (nameless_sheet, NW, NH, [NPX, NGY + 1]),
}

if __name__ == '__main__':
    out = sys.argv[1]
    names = sys.argv[2:] or list(SHEETS)
    for name in names:
        fn, fw, fh, piv = SHEETS[name]
        os.makedirs(f'{out}/enemies/{name}', exist_ok=True)
        write_sheet(fn(), fw, fh, piv, f'{out}/enemies/{name}/{name}')
        print(name)
