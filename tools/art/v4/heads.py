"""Hand-drawn heads, facing right. Grid 12x12, stamped with its (5, 6) cell on the rig's head point.

legend: 0-4 skin (dark..light)   a-e hair   A-E headwear (hood/scarf/hat/helm/cap)
        k void/eye   w eye glint   r cheek/lip   m mouth (opens when talking)   p q s mask (dark..light)
        g glow (ember eye)   y z trim (gold dark/light)
"""

HEADS = {
    # short hair, adult (vedran, child scaled by rig)
    'hair': [
        "...bbbbb....",
        "..bcddccb...",
        ".bccccccbb..",
        ".bbcbbb344..",
        "abbbb234a4..",
        "abbb2233k3..",
        "abb12233234.",
        "abb1223333..",
        ".ab12233m3..",
        "..a112233...",
        "...11222....",
        "....111.....",
    ],
    # long hair tied in a bun at the back (tessa)
    'bun': [
        "....bbbb....",
        "bb.bcddcb...",
        "bdbccccccb..",
        "bcbbcbbb44..",
        ".bbbbb234a4.",
        ".abbb2233k3.",
        ".abb12233234",
        ".abb1223333.",
        ".abb12233m3.",
        ".aab112233..",
        ".aa.11222...",
        ".a...111....",
    ],
    # bald crown, long white beard (keeper, villager_old)
    'bald_beard': [
        "............",
        "...23444....",
        "..2344443...",
        ".123333443..",
        ".a12233aa3..",
        "aa1123k3k3..",
        "aa112233334.",
        ".a11dddd33..",
        "..1ddeedde..",
        "...cddeddc..",
        "...ccddcc...",
        "....cccc....",
    ],
    # abbot: swept grey hair, trimmed beard
    'abbot': [
        "...ccccc....",
        "..cdeeddc...",
        ".cddddddcc..",
        ".ccdccc344..",
        "bcccc234a4..",
        "bccc2233k3..",
        "bcc12233234.",
        "bcc1ddd333..",
        ".bc1ddmdd...",
        "..b1cdddc...",
        "...1ccdc....",
        "....11......",
    ],
    # flat cap with a visor, moustache (gash)
    'cap': [
        "............",
        "...BBCCB....",
        "..BCDDDCB...",
        ".BCCCCCCBBBB",
        "abBBBBB2aa..",
        "abbb2233k3..",
        "abb12233334.",
        "abb12aaaa3..",
        ".ab1223m33..",
        "..a112233...",
        "...11222....",
        "....111.....",
    ],
    # iron helm with a plume socket (court guard)
    'helm': [
        ".....yy.....",
        "....CDDC....",
        "...CDEEDC...",
        "..BCDDDDCB..",
        ".BBCCCCCCBB.",
        "..AAA233aa..",
        "..ab2233k3..",
        "..a12233334.",
        "..a1223333..",
        "..a12233m3..",
        "...112233...",
        "....1122....",
    ],
    # headscarf tied under the chin (villager woman, noema)
    'scarf': [
        "...BBBBB....",
        "..BCDDCCB...",
        ".BCCCCCCBB..",
        ".BBCBBB344..",
        "ABBBB234a4..",
        "ABBB2233k3..",
        "ABBB2233234.",
        "ABBBB223333.",
        ".ABBB233m3..",
        "..ABBB233...",
        "...AB222....",
        "....AB1.....",
    ],
    # wide straw hat (ivel)
    'hat': [
        "....BCCB....",
        "...BCDDCB...",
        "..BCCDDCCB..",
        "BBCCCCCCCCCB",
        ".AABBBBBBBA.",
        "abbb2233k3..",
        "abb12233234.",
        "abb1223333..",
        ".ab12233m3..",
        "..a112233...",
        "...11222....",
        "....111.....",
    ],
    # deep hood, face lost in shadow (hero, keeps the author's 'face hidden' rule)
    'hood': [
        "....BBC.....",
        "..BCDDCC....",
        ".BCCCCCCB...",
        "BBCCBBkkC...",
        "ABBBBkkkkC..",
        "ABBBkkkkkC..",
        "ABBBkkkkkC..",
        "ABBBBkkkkB..",
        ".ABBBkkkB...",
        ".AABBBBB....",
        "..AAABB.....",
        "...AA.......",
    ],
    # the Traveler's pointed hood: the peak falls back, the face stays in shadow
    'hood_peak': [
        "BB..........",
        ".BCBB.......",
        "..BCCDDCB...",
        "..BCCCDDCB..",
        ".ABBCBBkkC..",
        ".ABBBkkkkC..",
        "ABBBkkkkkC..",
        "ABBBkkkkkC..",
        "ABBBBkkkkB..",
        ".ABBBkkkB...",
        ".AABBBBB....",
        "..AAAB......",
    ],
    # hood with a blank mask (acolyte, scribe, bell bearer)
    'mask': [
        "....BBC.....",
        "..BCDDCC....",
        ".BCCCCCCB...",
        "BBCCBkqsC...",
        "ABBBkpqssC..",
        "ABBBkpqkss..",
        "ABBBkpqqss..",
        "ABBBkpqqsC..",
        ".ABBkppqq...",
        ".AABBkppB...",
        "..AAABB.....",
        "...AA.......",
    ],
    # wet tangled hair over a pale face (drowned)
    'drowned': [
        "...bbbbb....",
        "..bcddccb...",
        ".bccccccbb..",
        ".bbcbbbc34..",
        "abbbbb3ab4..",
        "abbbb23kk3..",
        "abbb1233b34.",
        "abbb12b333..",
        "abb.b22mm3..",
        "ab..b1233...",
        "b...b1222...",
        "b....b11....",
    ],
}

# portrait-free talking: which mouth cell opens, and to what
def talk_variant(rows):
    out = []
    for r in rows:
        out.append(r.replace('m', 'k'))
    # drop the jaw one pixel under the mouth
    for j, r in enumerate(out):
        if 'k' in r and j + 1 < len(out) and rows[j].find('m') >= 0:
            i = rows[j].find('m')
            nr = list(out[j + 1])
            if i < len(nr) and nr[i] in '0123':
                nr[i] = 'r'
            out[j + 1] = ''.join(nr)
            break
    return out
