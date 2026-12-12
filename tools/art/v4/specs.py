"""Who is who: NPC and humanoid-enemy specs for the v4 rig (colours keep each character's identity)."""

NPC = {
    'keeper': dict(coat=('B1', 'B2', 'B4'), robe=2, headgrid='bald_beard', skin=('S1', 'S2', 'S3'), hair=('L', 'W'), stoop=14, height=0.95,
                   belt='Y1', extras=['wide_sleeves'], item='cane', boots=('M0', 'M1')),
    'tessa': dict(coat=('R0', 'R1', 'R3'), legs=('M0', 'M1'), robe=1, headgrid='bun', hair=('R1', 'R2'),
                  extras=['apron'], apron='A2', belt='A1', item='lantern', height=0.95, bulk=5),
    'abbot': dict(coat=('R0', 'R2', 'R3'), robe=2, headgrid='abbot', hair=('l', 'L'), height=1.05, bulk=7,
                  extras=['stole', 'wide_sleeves'], hem='Y1', item='book'),
    'vedran': dict(coat=('V1', 'V2', 'V4'), legs=('D', 'G'), robe=1, headgrid='hair', hair=('D', 'G'), height=1.0, bulk=5,
                   extras=['cape', 'satchel'], cape='V1', item='notes'),
    'gash': dict(coat=('B1', 'B2', 'B4'), legs=('M0', 'M1'), robe=0, headgrid='cap', capc=('M1', 'M2'), hair=('M1', 'M2'),
                 height=0.92, bulk=8, extras=['apron'], apron='A2', belt='A0', item='oilcan'),
    'court_guard': dict(coat=('R0', 'R1', 'R3'), legs=('D', 'G'), boots=('K', 'D'), robe=1, headgrid='helm', helmc=('g', 'l'), hair=('D', 'G'),
                        height=1.05, bulk=7, mantle='l', belt='Y0', extras=['sash'], sash='Y1', item='halberd', gloves='G', hw_spread=0.2),
    'villager_woman': dict(coat=('B1', 'B2', 'B4'), robe=2, headgrid='scarf', scarfc=('R1', 'R2'), height=0.92, bulk=5, belt='M2',
                           extras=['apron'], apron='W', item='basket'),
    'villager_child': dict(coat=('A0', 'A1', 'A3'), legs=('M0', 'M1'), robe=0, headgrid='hair', hair=('R1', 'R2'), height=0.62, bulk=4, belt='M1'),
    'villager_old': dict(coat=('M1', 'M2', 'M4'), legs=('M0', 'M1'), robe=1, headgrid='bald_beard', hair=('l', 'L'), stoop=18, height=0.9, bulk=6, item='cane'),
    'noema': dict(coat=('B1', 'B2', 'B3'), robe=2, headgrid='scarf', scarfc=('g', 'l'), height=0.95, bulk=5, belt='A1',
                  extras=['wide_sleeves'], item='magnifier'),
    'ivel': dict(coat=('V1', 'V3', 'V4'), robe=2, headgrid='hat', hatc=('Y1', 'Y2'), hair=('l', 'L'), height=0.95, bulk=6, belt='A1',
                 extras=['apron'], apron='A2', item='shears', flare=6),
}

FOES = {
    'acolyte': dict(coat=('B0', 'B1', 'B3'), robe=2, headgrid='mask', hoodc=('B1', 'B2'), maskc='W', height=1.0, bulk=6,
                    extras=['wide_sleeves'], hem='Y0', belt='Y0', item='censer', flare=6, fw=96),
    'drowned': dict(coat=('B0', 'V1', 'V3'), legs=('B1', 'B2'), robe=1, headgrid='drowned', hair=('V1', 'V2'),
                    skin=('B3', 'B4', 'B5'), stoop=26, height=0.95, bulk=5, extras=['cape'], cape='V1', item='hook', boots=('B1', 'B2'), fw=96),
    'bell_bearer': dict(coat=('M0', 'M1', 'M3'), legs=('D', 'G'), robe=1, headgrid='mask', hoodc=('M0', 'M1'), maskc='Y2', stoop=22,
                        height=1.15, bulk=9, belt='K', item='bell', gloves='G', fw=96),
    'scribe': dict(coat=('Y0', 'Y1', 'Y2'), legs=('D', 'G'), robe=2, headgrid='mask', hoodc=('H1', 'H3'), maskc='W',
                   height=0.98, bulk=5, stoop=10, extras=['wide_sleeves'], hem='K', belt='R2', item='quill', fw=96),
}
