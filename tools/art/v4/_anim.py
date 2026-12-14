import sys
from PIL import Image
from rig import figure, walk
from specs import NPC, FOES
S='C:/Temp/claude/s/775201913576/scratchpad/'
n=sys.argv[1]; s=(NPC.get(n) or FOES[n])
fr=[figure(s,**p) for p in walk(8,18,16)]
fr+= [figure(s,fa=(30,-50),ba=(-6,-8),mouth=True), figure(s,fa=(40,-70),ba=(-6,-8),nod=1)]
fw=s.get('fw',64)
sh=Image.new('RGBA',(fw*len(fr),72),(52,50,62,255))
for i,im in enumerate(fr): sh.alpha_composite(im,(i*fw,0))
sh.resize((sh.width*4,72*4),Image.NEAREST).save(S+'anim_'+n+'.png')
