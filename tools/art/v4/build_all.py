"""Rebuild every character sheet (hero, NPCs, enemies, bosses) and the dialogue portraits with the v4 painter.
usage: py build_all.py <assets/sprites>"""
import os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.dirname(HERE))

import build_people, hero, bosses                       # noqa: E402
from rig import figure                                  # noqa: E402
from specs import NPC, FOES                             # noqa: E402
from npc2 import auto_portrait                          # noqa: E402  (old portrait framing, unchanged)


def tint(img, col, k):
    a = np.array(img).astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - k) + np.array(col[:3]) * k
    return Image.fromarray(a.astype(np.uint8))


if __name__ == '__main__':
    out = sys.argv[1]
    for cid, s in NPC.items():
        build_people.write_sheet(build_people.npc_anims(cid, s), 64, 72, [30, 70], f'{out}/npc/{cid}/{cid}'); print(cid)
    for name, s in FOES.items():
        build_people.write_sheet(build_people.foe_anims(name, s), 96, 72, [30, 70], f'{out}/enemies/{name}/{name}'); print(name)
    os.makedirs(f'{out}/hero', exist_ok=True)
    hero.sheet(f'{out}/hero/hero.png', f'{out}/hero/hero.json'); print('hero')
    bosses.write_sheet(bosses.archivist_sheet(), 96, 112, [48, 110], f'{out}/enemies/archivist/archivist'); print('archivist')
    bosses.write_sheet(bosses.singer_sheet(), 96, 112, [48, 110], f'{out}/enemies/singer/singer'); print('singer')
    bosses.write_sheet(bosses.warden_sheet(), 128, 112, [56, 110], f'{out}/enemies/bell_warden/bell_warden'); print('bell_warden')
    bosses.write_sheet(bosses.wisp_sheet(), 32, 32, [16, 16], f'{out}/enemies/candle_wisp/candle_wisp'); print('candle_wisp')
    bosses.write_sheet(bosses.swirl_sheet(), 48, 48, [24, 24], f'{out}/enemies/page_swirl/page_swirl'); print('page_swirl')
    bosses.write_sheet(bosses.stranger_sheet(), 40, 48, [20, 46], f'{out}/npc/stranger/stranger'); print('stranger')
    # dialogue portraits from the new art
    ui = f'{out}/ui'; os.makedirs(ui, exist_ok=True)
    for cid, s in NPC.items():
        auto_portrait(figure(dict(s, item=None), fa=(14, -30), ba=(-6, -8)), mask=False).save(f'{ui}/portrait_{cid}.png')
    auto_portrait(hero.pose(phase=0.8, staff=None).crop((20, 20, 84, 92)), mask=False).save(f'{ui}/portrait_traveler.png')
    st, sta = bosses.stranger('before'), bosses.stranger('after')
    auto_portrait(st.crop((2, 0, 34, 48)), mask=False).save(f'{ui}/portrait_stranger.png')
    tint(auto_portrait(sta.crop((2, 0, 34, 48)), mask=False), (23, 34, 51), 0.22).save(f'{ui}/portrait_stranger_after.png')
    print('portraits')
    # bosses, enemies and boss portraits now come from the v5 concept-art pipeline: rebuild them over the v4 versions
    import subprocess
    subprocess.run([sys.executable, os.path.join(os.path.dirname(HERE), 'v5', 'build5.py'), out], check=True)
