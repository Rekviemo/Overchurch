import json,sys
from PIL import Image
from rig import figure
from specs import NPC, FOES
S='C:/Temp/claude/s/775201913576/scratchpad/'
R='C:/Users/Дмитрий/Desktop/приложухи/Overchuch/assets/sprites/'
items=list(NPC.items())+list(FOES.items())
fr=[]
for n,s in items:
    new=figure(s, fa=(14,-30), ba=(-6,-8))
    kind='npc' if n in NPC else 'enemies'
    old=Image.open(f'{R}{kind}/{n}/{n}.png').convert('RGBA')
    j=json.load(open(f'{R}{kind}/{n}/{n}.json'))
    old=old.crop((0,0,j['frame_w'],j['frame_h']))
    fr.append((old.crop((0,0,64,72)),new.crop((0,0,64,72))))
W=64*len(fr); sh=Image.new('RGBA',(W,72*2),(52,50,62,255))
for i,(o,n) in enumerate(fr): sh.alpha_composite(o,(i*64,0)); sh.alpha_composite(n,(i*64,72))
sh.resize((W*3,144*3),Image.NEAREST).save(S+'t1.png')
