# Пересборка шрифтов OVERCHURCH из исходников google/fonts/ofl: статические начертания + подмножество.
# python3 tools/fonts/build_fonts.py <ofl_dir> assets/fonts   (нужен fontTools; значки DejaVu собираются отдельно)
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset
src, out = sys.argv[1], sys.argv[2]
specs = [
 ("oranienbaum/Oranienbaum-Regular.ttf", None, "Oranienbaum-Regular.ttf"),
 ("cormorantgaramond/CormorantGaramond[wght].ttf", {"wght":500}, "CormorantGaramond-Medium.ttf"),
 ("cormorantgaramond/CormorantGaramond[wght].ttf", {"wght":700}, "CormorantGaramond-Bold.ttf"),
 ("cormorantgaramond/CormorantGaramond-Italic[wght].ttf", {"wght":500}, "CormorantGaramond-MediumItalic.ttf"),
 ("cormorantgaramond/CormorantGaramond-Italic[wght].ttf", {"wght":600}, "CormorantGaramond-SemiBoldItalic.ttf"),
 ("literata/Literata[opsz,wght].ttf", {"opsz":12,"wght":400}, "Literata-Regular.ttf"),
 ("literata/Literata[opsz,wght].ttf", {"opsz":12,"wght":600}, "Literata-SemiBold.ttf"),
 ("literata/Literata-Italic[opsz,wght].ttf", {"opsz":12,"wght":400}, "Literata-Italic.ttf"),
 ("ponomar/Ponomar-Regular.ttf", None, "Ponomar-Regular.ttf"),
 ("golostext/GolosText[wght].ttf", {"wght":400}, "GolosText-Regular.ttf"),
 ("golostext/GolosText[wght].ttf", {"wght":600}, "GolosText-SemiBold.ttf"),
]
uni = list(range(0x20,0x7F))+list(range(0xA0,0x100))+list(range(0x400,0x460))+list(range(0x2010,0x2040))+[0x2116,0x2212,0x2190,0x2191,0x2192,0x2193,0x25B2,0x25BC,0x2713,0x0301,0x2022,0x2026,0x203A,0x2039]
for s, axes, name in specs:
    f = TTFont(f"{src}/{s}")
    if axes: f = instancer.instantiateVariableFont(f, axes, updateFontNames=False)
    o = subset.Options(); o.layout_features=["kern","liga","clig","calt","onum","lnum","ccmp","locl","mark","mkmk"]; o.name_IDs=["*"]; o.notdef_outline=True; o.hinting=True
    sb = subset.Subsetter(o); sb.populate(unicodes=uni); sb.subset(f)
    f.save(f"{out}/{name}")
    cm=f.getBestCmap(); print(name, len(cm), "noarrows" if 0x2190 not in cm else "", "no✓" if 0x2713 not in cm else "", "no▲" if 0x25B2 not in cm else "", "no−" if 0x2212 not in cm else "", "no•" if 0x2022 not in cm else "")
