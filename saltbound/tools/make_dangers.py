"""Make the animals that bite, sting and scare: four sharks, a moray, a titan triggerfish, a stonefish and a stingray.
Each is a real kind with its own outline, fins and markings, at its true size. fish_kit.py and shark_kit.py do the work.

Usage:  python make_dangers.py <game folder> [name ...] [--look folder]
With --look it also draws each one it made: from the side, its head close up, from in front with the mouth open, from below and from behind.
"""
import math
import sys
import numpy as np
from shark_kit import (Dense, Shark, bite_scar, countershade, fin_paint, look, look_small, mouth_line, on_skin, pores, save, scar, shagreen, slits)
from fish_kit import INK, PECTORAL, PELVIC, TAIL, Fish, chance, curve, noise, smooth   # after shark_kit, which says how finely everything is painted

# The outline of one tooth, from its near side round to its far side. 1 is as wide as it is tall. They lean to the corner of the mouth.
COCKSCOMB = [(0.0, 0.0), (0.04, 0.34), (0.20, 0.70), (0.52, 1.0), (0.63, 0.98), (0.60, 0.66), (0.70, 0.56), (0.80, 0.52), (0.92, 0.36), (1.06, 0.0)]
SAW = [(-0.02, 0.0), (0.14, 0.32), (0.34, 0.70), (0.52, 1.0), (0.64, 0.70), (0.80, 0.32), (1.00, 0.0)]
SPIKE = [(0.08, 0.0), (0.30, 0.22), (0.41, 0.62), (0.50, 1.0), (0.59, 0.62), (0.70, 0.22), (0.92, 0.0)]


# ---------------------------------------------------------------- sharks

def tiger_shark():
    """Galeocerdo cuvier. A blunt, square head as wide as a door, a thick front that runs away to a long thin tail, and stripes."""
    f = Shark("tiger_shark", long=3.80, end=0.775, origin=0.44, snout=.029, corner=(.090, 68), arch=2.7, opens=46, lifts=15, gum=.0055, dense=.44,
              places=[0, .0025, .007, .013, .021, .031, .043, .056, .070, .080, .090, .100, .113, .128, .145, .164, .186, .212, .242, .275, .31, .35, .39, .43, .47, .51, .55, .59, .63, .665, .70, .73, .762, .80],
              top=[(0, .006), (.0025, .0135), (.007, .0195), (.013, .0245), (.021, .0295), (.031, .0345), (.05, .0420), (.08, .0520), (.12, .0650), (.17, .0790), (.23, .0890), (.30, .0920), (.38, .0850), (.46, .0720), (.54, .0560), (.62, .0415), (.69, .0290), (.735, .0225), (.765, .0165), (.80, .0040)],
              low=[(0, -.004), (.0025, -.0115), (.007, -.0165), (.013, -.0205), (.021, -.0245), (.031, -.0290), (.05, -.0370), (.08, -.0470), (.12, -.0570), (.17, -.0660), (.23, -.0720), (.31, -.0745), (.40, -.0690), (.49, -.0560), (.57, -.0420), (.65, -.0290), (.71, -.0205), (.745, -.0170), (.77, -.0120), (.80, -.0035)],
              wide=[(0, .014), (.0025, .0300), (.007, .0410), (.013, .0490), (.021, .0560), (.031, .0620), (.05, .0690), (.08, .0745), (.12, .0775), (.17, .0800), (.24, .0815), (.32, .0790), (.41, .0690), (.49, .0560), (.57, .0420), (.65, .0290), (.71, .0215), (.735, .0205), (.77, .0120), (.80, .0020)],
              belly=[(0, 2.4), (.08, 2.6), (.20, 2.3), (.5, 2.0)], back=[(0, 2.7), (.08, 2.5), (.2, 2.15), (.5, 1.85), (.70, 1.7)], middle=[(0, .5), (.06, .47), (.2, .45), (.6, .5)],
              moves=dict(sway=[.010, -.075, .175, .90], flutter=.25, shine=.22))
    f.eye(.060, .0205, .0076, pupil=.74, colour=(.34, .30, .20), ring=(.05, .05, .05), bulge=.40, forward=.25, up=.05, sides=14, brow=.30)
    for i, x in enumerate((.151, .1615, .172, .1825, .1925)):
        f.gill(x, 112 - i * 1.5, 72 + i * 2.0, lean=-.0015)
    f.bite(23, .0092, COCKSCOMB, upper=True, rows=2, sizes=[(0, .55), (.35, .9), (.8, 1.0), (1, .85)])
    f.bite(21, .0088, COCKSCOMB, upper=False, rows=2, sizes=[(0, .55), (.35, .9), (.8, 1.0), (1, .85)])
    f.foil("dorsal", root=[(.288, .086), (.395, .078)], tip=[(.392, .1770), (.3945, .1640), (.3935, .1420), (.3985, .1140), (.4190, .0830)], thick=.0085, cols=9, rows=6, size=(230, 170), curl=[(0, .11), (.4, .02), (1, 0)])
    f.foil("second", root=[(.655, .0320), (.695, .0265)], tip=[(.700, .0600), (.7015, .0510), (.7050, .0400), (.7240, .0255)], thick=.0040, cols=6, rows=3, size=(120, 86), curl=[(0, .10), (1, 0)])
    f.foil("anal", root=[(.662, -.0255), (.700, -.0205)], tip=[(.705, -.0590), (.7055, -.0480), (.7070, -.0350), (.7220, -.0230)], thick=.0038, cols=6, rows=3, size=(120, 86), curl=[(0, -.10), (1, 0)])
    f.foil("top lobe", root=[(.722, .0215), (.757, .0165), (.790, .0050)], tip=[(1.0, .1500), (.984, .1300), (.981, .1160), (.966, .1140), (.900, .0660), (.838, .0230), (.820, .0020)], thick=.0085, kind=TAIL, cols=11, rows=8, size=(330, 190), curl=[(0, .045), (.5, .02), (1, 0)])
    f.foil("low lobe", root=[(.738, -.0165), (.785, -.0055)], tip=[(.814, -.1000), (.818, -.0830), (.816, -.0540), (.819, -.0200), (.826, .0060)], thick=.0070, kind=TAIL, cols=7, rows=5, size=(170, 170), curl=[(0, -.08), (1, 0)])
    f.foil("side", root=[(.196, -.0330), (.260, -.0420)], tip=[(.318, -.1900), (.331, -.1800), (.329, -.1420), (.316, -.0940), (.306, -.0520)], thick=.0092, kind=PECTORAL, cols=9, rows=6, size=(280, 210), out=(66, 58), curl=[(0, .10), (.5, .03), (1, 0)])
    f.foil("belly", root=[(.505, -.0480), (.548, -.0420)], tip=[(.548, -.0950), (.556, -.0850), (.566, -.0640), (.590, -.0420)], thick=.0044, kind=PELVIC, cols=6, rows=3, size=(130, 100), out=(42, 40), curl=[(0, -.06), (1, 0)])

    def stripes(p):
        """Bars that hang from the back like water stains. They break up into spots lower down and fade towards the head."""
        dark = (.165, .185, .185)
        dice = np.random.default_rng(8)
        at = .172
        k = 0
        while at < .765:
            strong = smooth(.13, .33, at)
            half = float(f.top(at) - f.low(at)) * .5
            deep = (.95 + .35 * chance(k, 1)) * half
            top = float(f.top(at)) + .002
            wide = (.0100 + .0060 * chance(k, 2)) * (1.0 if at < .6 else .85)
            slant = .004 + .008 * dice.uniform(-1, 1)
            bend = .006 * dice.uniform(-1, 1)
            line = [(at, top), (at + slant * .4 + bend, top - deep * .35), (at + slant, top - deep * .7), (at + slant * 1.2 - bend, top - deep * 1.05)]
            p.stroke(line, wide * 1.35, dark, thin=(.9, 1.0, .75, .18), strength=.30 * strong)
            p.stroke(line, wide, dark, thin=(.9, 1.0, .75, .12), strength=(.42 + .45 * smooth(.25, .5, at)) * strong)
            if chance(k, 3) < .75:                                  # what has broken off below
                y = top - deep * (1.28 + .15 * chance(k, 4))
                p.stroke([(at + slant * 1.3, y), (at + slant * 1.3 + .001, y - .010 - .008 * chance(k, 5))], wide * .8, dark, thin=(.5, 1, .2), strength=.62 * strong)
            if chance(k, 6) < .6:                                   # and between them
                x, y = at + .013, top - deep * (.35 + .5 * chance(k, 7))
                p.stroke([(x, y), (x + .002, y - .008 - .008 * chance(k, 8))], wide * .62, dark, thin=(.4, 1, .2), strength=.55 * strong)
            at += .0245 + .0065 * chance(k, 9)
            k += 1

    def paint(p):
        back, side = (.310, .355, .350), (.455, .500, .480)
        if p.part == "body":
            countershade(f, p, back, side, (.905, .905, .860), [(0, -.006), (.05, -.012), (.10, -.018), (.17, -.026), (.25, -.030), (.40, -.026), (.55, -.020), (.66, -.0165), (.72, -.0150), (.80, -.010)], band=.026)
            stripes(p)
            shagreen(p, smooth(.12, .30, p.up))
            p.tone(1.10, smooth(.012, .030, p.x) * smooth(.10, .05, p.x) * smooth(.62, .80, p.up))
            p.hatch(smooth(.24, .02, p.up) * smooth(.14, .20, p.x), gap=.0062, turn=62, strength=.17, colour=(.42, .47, .46))
            mouth_line(f, p, furrow=.036, wide=.0040)
            slits(f, p)
            pores(f, p, seed=5, count=110, reach=.042)
            on_skin(p, lambda q: (q.shape([(.0135, f.round_at(.0135, 58)), (.0185, f.round_at(.0185, 66)), (.0235, f.round_at(.0235, 62)), (.0180, f.round_at(.018, 53))], INK, 0),
                                  q.stroke([(.010, f.round_at(.010, 60)), (.018, f.round_at(.018, 72)), (.028, f.round_at(.028, 63))], .0022)))
            p.stroke([(.10, .0180), (.20, .0200), (.35, .0160), (.55, .0080), (.76, .0010)], .0013, (.20, .24, .24), thin=(.4, 1, .6), strength=.45)
            for pts in ([(.262, .035), (.290, .022), (.312, .018)], [(.270, .026), (.296, .013), (.316, .009)], [(.278, .017), (.300, .004)]):
                scar(p, pts, .0026)
            bite_scar(p, .470, .010, r=.020, turn=.5)
            scar(p, [(.112, .030), (.124, .040), (.130, .055)], .0022)
        else:
            fin_paint(p, {"top lobe": (.36, .40, .39), "low lobe": (.42, .46, .45)}.get(p.part, (.40, .44, .43)), (.20, .23, .23))
            if p.part in ("side", "belly"):
                p.tone(.90, smooth(.75, .98, p.up))
            if p.part == "top lobe":                                # the bars run on up the tail
                for i in range(7):
                    p.fill((.185, .20, .20), p.soft(np.abs(p.along * .5 + p.up - .14 - i * .125) * .28 - .0075) * smooth(.75, .2, p.along) * .62)
                p.fill((.17, .18, .18), smooth(.93, .99, p.up) * .6)
    f.paint = paint
    return f


def whitetip():
    """Carcharhinus longimanus, the oceanic whitetip. Sailors called them sea dogs, because one would follow a ship for days.
    Bronze, with great round fins that look dipped in white paint, and side fins as long as oars."""
    f = Shark("shark", long=3.35, end=.805, origin=.4657, snout=.050, corner=(.104, 60), arch=2.0, opens=44, lifts=15, gum=.0050, dense=.44, size=(1024, 704),
              places=[0, .003, .008, .016, .028, .042, .056, .070, .082, .093, .104, .115, .128, .143, .160, .18, .202, .228, .258, .29, .325, .36, .40, .44, .48, .52, .56, .60, .64, .675, .705, .735, .768, .805],
              top=[(0, .003), (.003, .0105), (.008, .0155), (.016, .0205), (.028, .0262), (.045, .0330), (.075, .0432), (.11, .0555), (.15, .0680), (.20, .0800), (.26, .0890), (.32, .0920), (.39, .0870), (.46, .0745), (.54, .0575), (.62, .0410), (.69, .0290), (.735, .0225), (.77, .0160), (.805, .0040)],
              low=[(0, -.003), (.003, -.0085), (.008, -.0125), (.016, -.0160), (.028, -.0195), (.045, -.0240), (.075, -.0330), (.105, -.0425), (.14, -.0520), (.19, -.0620), (.25, -.0690), (.32, -.0705), (.40, -.0655), (.48, -.0540), (.56, -.0405), (.64, -.0285), (.70, -.0215), (.74, -.0180), (.775, -.0120), (.805, -.0035)],
              wide=[(0, .006), (.003, .0150), (.008, .0225), (.016, .0310), (.028, .0395), (.045, .0475), (.075, .0570), (.11, .0640), (.15, .0690), (.21, .0740), (.28, .0760), (.35, .0725), (.43, .0620), (.51, .0490), (.59, .0360), (.66, .0260), (.72, .0185), (.765, .0115), (.805, .0020)],
              belly=[(0, 2.1), (.08, 2.35), (.2, 2.2), (.5, 2.0)], back=[(0, 2.2), (.08, 2.2), (.2, 2.05), (.5, 1.85), (.7, 1.75)], middle=[(0, .48), (.08, .46), (.2, .45), (.6, .5)],
              moves=dict(sway=[.010, -.075, .175, .90], flutter=.25, shine=.25))
    f.eye(.0735, .0125, .0058, pupil=.72, colour=(.80, .72, .40), ring=(.10, .09, .06), slit=.42, bulge=.42, forward=.22, up=.04, sides=14, brow=.26)
    for i, x in enumerate((.166, .1770, .188, .1985, .2085)):
        f.gill(x, 113 - i * 1.5, 70 + i * 2.0, lean=-.0015)
    f.bite(25, .0088, SAW, upper=True, rows=2, sizes=[(0, .5), (.3, .85), (.75, 1.0), (1, .85)])
    f.bite(23, .0082, SPIKE, upper=False, rows=2, sizes=[(0, .5), (.3, .85), (.75, 1.0), (1, .9)])
    f.foil("dorsal", root=[(.300, .0890), (.412, .0800)], tip=[(.392, .2055), (.408, .2190), (.4240, .2224), (.4370, .2140), (.4405, .1920), (.4350, .1540), (.4360, .1180), (.4560, .0830)], thick=.0090, cols=13, rows=7, size=(250, 190), curl=[(0, .07), (.3, .01), (1, 0)])
    f.foil("second", root=[(.670, .0310), (.712, .0245)], tip=[(.713, .0620), (.7190, .0600), (.7200, .0480), (.7215, .0370), (.7430, .0255)], thick=.0042, cols=7, rows=3, size=(110, 80), curl=[(0, .10), (1, 0)])
    f.foil("anal", root=[(.666, -.0245), (.705, -.0200)], tip=[(.712, -.0590), (.7185, -.0570), (.7195, -.0440), (.7210, -.0330), (.7400, -.0215)], thick=.0040, cols=7, rows=3, size=(110, 80), curl=[(0, -.10), (1, 0)])
    f.foil("top lobe", root=[(.728, .0215), (.763, .0165), (.795, .0050)], tip=[(.985, .1640), (.996, .1665), (1.0, .1570), (.984, .1350), (.970, .1290), (.905, .0780), (.848, .0300), (.828, .0020)], thick=.0085, kind=TAIL, cols=12, rows=8, size=(330, 180), curl=[(0, .045), (.5, .02), (1, 0)])
    f.foil("low lobe", root=[(.742, -.0170), (.790, -.0055)], tip=[(.808, -.1090), (.820, -.1165), (.832, -.1090), (.831, -.0700), (.826, -.0270), (.834, .0060)], thick=.0070, kind=TAIL, cols=9, rows=5, size=(170, 160), curl=[(0, -.07), (1, 0)])
    f.foil("side", root=[(.205, -.0290), (.270, -.0400)], tip=[(.322, -.2420), (.338, -.2660), (.356, -.2700), (.3700, -.2560), (.3690, -.2160), (.3450, -.1400), (.3200, -.0840), (.3140, -.0520)], thick=.0088, kind=PECTORAL, cols=12, rows=8, size=(330, 210), out=(76, 70), curl=[(0, .07), (.4, .02), (1, 0)])
    f.foil("belly", root=[(.512, -.0480), (.556, -.0420)], tip=[(.558, -.0990), (.5680, -.0980), (.5740, -.0780), (.5970, -.0420)], thick=.0044, kind=PELVIC, cols=7, rows=3, size=(120, 90), out=(42, 40), curl=[(0, -.06), (1, 0)])

    def paint(p):
        back, side = (.345, .315, .255), (.470, .435, .360)
        if p.part == "body":
            countershade(f, p, back, side, (.915, .900, .840), [(0, -.002), (.05, -.006), (.10, -.014), (.17, -.026), (.25, -.034), (.40, -.030), (.55, -.022), (.66, -.0175), (.73, -.0165), (.805, -.010)], band=.022)
            for i, x in enumerate((.615, .640, .662)):              # a pale saddle in front of the second fin
                p.tone(1.10, smooth(.024, .0, np.abs(p.x - x)) * smooth(.55, .85, p.up) * .7)
            shagreen(p, smooth(.12, .30, p.up))
            p.tone(1.12, smooth(.010, .026, p.x) * smooth(.10, .05, p.x) * smooth(.62, .82, p.up))
            p.hatch(smooth(.24, .02, p.up) * smooth(.14, .20, p.x), gap=.0062, turn=62, strength=.17, colour=(.48, .45, .38))
            mouth_line(f, p, furrow=.010, wide=.0036)
            slits(f, p)
            pores(f, p, seed=7, count=110, reach=.055)
            on_skin(p, lambda q: (q.shape([(.0270, f.round_at(.027, 52)), (.0320, f.round_at(.032, 60)), (.0350, f.round_at(.035, 55)), (.0310, f.round_at(.031, 47))], INK, 0),
                                  q.stroke([(.024, f.round_at(.024, 54)), (.030, f.round_at(.030, 65)), (.038, f.round_at(.038, 58))], .0020)))
            p.stroke([(.11, .0150), (.20, .0170), (.35, .0130), (.55, .0060), (.78, .0010)], .0012, (.20, .18, .13), thin=(.4, 1, .6), strength=.45)
            for pts in ([(.232, .052), (.252, .040), (.268, .036)], [(.238, .043), (.258, .031), (.274, .028)], [(.246, .034), (.262, .024)]):
                scar(p, pts, .0024)
            scar(p, [(.128, .020), (.141, .032), (.146, .046)], .0022)
            bite_scar(p, .520, .012, r=.017, turn=-.3)
            dice = np.random.default_rng(4)
            p.dots([(dice.uniform(.2, .72), dice.uniform(-.01, .06), dice.uniform(.0014, .0034)) for _ in range(46)], .002, (.24, .215, .17))
        else:
            fin_paint(p, {"top lobe": (.42, .385, .315), "low lobe": (.44, .405, .335)}.get(p.part, (.43, .395, .325)), (.22, .20, .16))
            mottle = .5 * noise(p.x, p.y + p.out, .022, 41) + .35 * noise(p.x, p.y + p.out, .009, 42) + .25 * noise(p.x, p.y + p.out, .0045, 43)
            white = (.955, .945, .915)
            if p.part == "dorsal":
                at = (p.y - .168) / .030
            elif p.part == "side":
                at = (p.up - .74) / .13
            elif p.part == "top lobe":
                at = (p.up - .80) / .08
            elif p.part == "low lobe":
                at = (p.up - .76) / .10
            else:                                                   # the small fins have dark ends
                p.fill((.13, .12, .10), p.soft((.62 + .10 * mottle - p.up) * .05))
                p.fill(white, p.soft((.90 + .10 * mottle - p.up) * .05))
                return
            p.fill((.17, .155, .125), smooth(-1.3, -.2, at + mottle) * smooth(1.2, .1, at + mottle) * .55)
            p.fill(white, p.soft(-(at + mottle * 1.15) * .010))
            speck = noise(p.x, p.y + p.out, .0060, 44) - .52 + .10 * at
            p.fill((.30, .275, .225), p.soft((.0 - speck) * .010) * smooth(2.4, .4, at) * (at > 0))
            p.tone(.86, smooth(.88, 1.0, p.along) * (at > 0) * .8)
    f.paint = paint
    return f


def bull_shark():
    """Carcharhinus leucas. Short, wide and heavy, with a blunt round snout, tiny eyes and big plain fins. No marks at all."""
    f = Shark("bull_shark", long=2.60, end=.808, origin=.44, snout=.041, corner=(.097, 64), arch=2.4, opens=46, lifts=15, gum=.0055, dense=.44,
              places=[0, .003, .008, .016, .027, .039, .052, .065, .077, .087, .097, .108, .121, .136, .154, .175, .20, .228, .26, .295, .33, .37, .41, .45, .49, .53, .57, .61, .645, .68, .71, .74, .772, .808],
              top=[(0, .005), (.003, .0150), (.008, .0215), (.016, .0280), (.028, .0345), (.045, .0420), (.075, .0540), (.11, .0680), (.15, .0825), (.20, .0960), (.26, .1050), (.32, .1070), (.39, .1000), (.46, .0850), (.54, .0650), (.62, .0460), (.69, .0320), (.735, .0250), (.775, .0165), (.808, .0045)],
              low=[(0, -.004), (.003, -.0120), (.008, -.0170), (.016, -.0215), (.028, -.0265), (.045, -.0330), (.075, -.0460), (.105, -.0575), (.14, -.0690), (.19, -.0810), (.25, -.0890), (.32, -.0910), (.40, -.0845), (.48, -.0690), (.56, -.0510), (.64, -.0345), (.70, -.0245), (.745, -.0200), (.78, -.0130), (.808, -.0040)],
              wide=[(0, .012), (.003, .0270), (.008, .0380), (.016, .0475), (.028, .0560), (.045, .0640), (.075, .0725), (.11, .0780), (.16, .0825), (.22, .0860), (.29, .0860), (.36, .0800), (.44, .0670), (.52, .0520), (.60, .0375), (.67, .0265), (.73, .0185), (.77, .0115), (.808, .0020)],
              belly=[(0, 2.2), (.08, 2.4), (.2, 2.25), (.5, 2.0)], back=[(0, 2.3), (.08, 2.3), (.2, 2.1), (.5, 1.9), (.7, 1.8)], middle=[(0, .48), (.08, .45), (.2, .45), (.6, .5)],
              moves=dict(sway=[.012, -.080, .180, .85], flutter=.2, shine=.22))
    f.eye(.0625, .0165, .0050, pupil=.62, colour=(.80, .77, .58), ring=(.10, .10, .08), slit=.50, bulge=.42, forward=.25, up=.04, sides=12, brow=.30)
    for i, x in enumerate((.171, .1835, .196, .2080, .2195)):
        f.gill(x, 114 - i * 1.5, 66 + i * 2.0, lean=-.0018, lift=.0050)
    f.bite(23, .0105, SAW, upper=True, rows=2, sizes=[(0, .5), (.3, .85), (.75, 1.0), (1, .9)])
    f.bite(21, .0095, SPIKE, upper=False, rows=2, sizes=[(0, .5), (.3, .85), (.75, 1.0), (1, .9)])
    f.foil("dorsal", root=[(.284, .1030), (.398, .0950)], tip=[(.410, .2200), (.4140, .2060), (.4070, .1720), (.4090, .1350), (.4310, .0970)], thick=.0100, cols=9, rows=6, size=(230, 170), curl=[(0, .09), (.4, .02), (1, 0)])
    f.foil("second", root=[(.664, .0365), (.714, .0275)], tip=[(.724, .0800), (.7270, .0690), (.7270, .0520), (.7510, .0290)], thick=.0050, cols=6, rows=3, size=(120, 86), curl=[(0, .10), (1, 0)])
    f.foil("anal", root=[(.666, -.0300), (.712, -.0230)], tip=[(.726, -.0720), (.7290, -.0600), (.7285, -.0450), (.7490, -.0250)], thick=.0046, cols=6, rows=3, size=(120, 86), curl=[(0, -.10), (1, 0)])
    f.foil("top lobe", root=[(.735, .0235), (.770, .0170), (.798, .0050)], tip=[(1.0, .1680), (.983, .1440), (.9790, .1300), (.9620, .1270), (.9000, .0780), (.8500, .0300), (.8320, .0020)], thick=.0100, kind=TAIL, cols=11, rows=8, size=(320, 190), curl=[(0, .045), (.5, .02), (1, 0)])
    f.foil("low lobe", root=[(.750, -.0185), (.793, -.0055)], tip=[(.828, -.1160), (.8340, -.0980), (.8310, -.0620), (.8290, -.0230), (.8370, .0060)], thick=.0080, kind=TAIL, cols=7, rows=5, size=(170, 170), curl=[(0, -.08), (1, 0)])
    f.foil("side", root=[(.213, -.0450), (.285, -.0560)], tip=[(.340, -.2300), (.3530, -.2190), (.3500, -.1720), (.3360, -.1180), (.3270, -.0720)], thick=.0105, kind=PECTORAL, cols=9, rows=6, size=(290, 210), out=(66, 58), curl=[(0, .09), (.5, .03), (1, 0)])
    f.foil("belly", root=[(.520, -.0620), (.570, -.0520)], tip=[(.580, -.1150), (.5890, -.1040), (.5930, -.0800), (.6160, -.0520)], thick=.0050, kind=PELVIC, cols=6, rows=3, size=(130, 100), out=(42, 40), curl=[(0, -.06), (1, 0)])

    def paint(p):
        back, side = (.300, .325, .330), (.470, .495, .490)
        if p.part == "body":
            countershade(f, p, back, side, (.930, .925, .890), [(0, .000), (.05, -.004), (.10, -.012), (.17, -.022), (.25, -.030), (.40, -.030), (.55, -.024), (.66, -.0190), (.73, -.0180), (.808, -.011)], band=.030)
            shagreen(p, smooth(.12, .30, p.up))
            p.fill((.62, .64, .63), smooth(.010, .0, np.abs(p.y - .006 - .018 * smooth(.3, .6, p.x) * 0 + .008 * noise(p.x, p.y, .05, 51)) - .004) * smooth(.36, .46, p.x) * smooth(.66, .56, p.x) * .40)   # the faint pale streak along the flank
            p.tone(1.12, smooth(.010, .026, p.x) * smooth(.10, .05, p.x) * smooth(.62, .82, p.up))
            p.hatch(smooth(.26, .02, p.up) * smooth(.14, .20, p.x), gap=.0070, turn=62, strength=.17, colour=(.45, .49, .49))
            mouth_line(f, p, furrow=.009, wide=.0042)
            slits(f, p)
            pores(f, p, seed=9, count=110, reach=.050)
            on_skin(p, lambda q: (q.shape([(.0190, f.round_at(.019, 54)), (.0245, f.round_at(.0245, 62)), (.0290, f.round_at(.029, 58)), (.0240, f.round_at(.024, 49))], INK, 0),
                                  q.stroke([(.016, f.round_at(.016, 56)), (.0235, f.round_at(.0235, 68)), (.0330, f.round_at(.033, 60))], .0024)))
            p.stroke([(.11, .0200), (.20, .0220), (.35, .0170), (.55, .0080), (.78, .0010)], .0013, (.18, .20, .20), thin=(.4, 1, .6), strength=.45)
            for pts in ([(.300, .060), (.330, .046), (.352, .043)], [(.306, .049), (.336, .035), (.360, .033)], [(.314, .039), (.340, .026)], [(.150, .050), (.158, .066), (.157, .080)], [(.44, .020), (.47, .034)]):
                scar(p, pts, .0030)
            bite_scar(p, .555, .010, r=.022, turn=.9)
        else:
            fin_paint(p, {"top lobe": (.35, .375, .375), "low lobe": (.40, .425, .425)}.get(p.part, (.375, .40, .40)), (.19, .21, .21))
            p.fill((.17, .185, .19), smooth(.70, .98, p.up + .05 * noise(p.x, p.y, .03, 45)) * .62)
    f.paint = paint
    return f


def hammerhead():
    """Sphyrna mokarran, the great hammerhead. A head like a plank, a metre across, with an eye at each end, and a back fin like a sickle."""
    def plank(q):
        """The wings of the head are thin at the back, notched in the middle of the front and near the nostrils, and swept back a little."""
        o = np.abs(q[:, 2])
        w = smooth(.040, .066, o) * (q[:, 0] < .0795)
        c = np.clip(q[:, 0] / .055, 0, 1)
        thin = 1.10 - .70 * c ** 1.5
        q[:, 1] = q[:, 1] * (1 + (thin - 1) * w)
        front = smooth(.050, .0, q[:, 0])
        dent = .0075 * np.exp(-(o / .011) ** 2) - .0035 * np.exp(-((o - .040) / .020) ** 2) + .0048 * np.exp(-((o - .097) / .0065) ** 2) + .0085 * smooth(.098, .126, o) ** 1.5
        q[:, 0] = q[:, 0] + dent * front + .0090 * smooth(.070, .125, o) * w * (1 - front)
        return q
    f = Shark("hammerhead", long=4.00, end=.79, origin=.42, snout=.0610, corner=(.0860, 42), arch=2.0, opens=44, lifts=10, gum=.0042, dense=.46, warp=plank, nl=6, nu=11,
              places=[0, .003, .008, .015, .024, .034, .043, .050, .056, .062, .070, .078, .086, .096, .110, .128, .150, .176, .206, .24, .275, .31, .35, .39, .43, .47, .51, .55, .59, .63, .665, .70, .74, .79],
              top=[(0, .0030), (.003, .0080), (.008, .0115), (.015, .0145), (.024, .0170), (.034, .0190), (.044, .0215), (.052, .0245), (.066, .0310), (.0835, .0385), (.11, .0490), (.145, .0620), (.19, .0740), (.24, .0800), (.30, .0790), (.37, .0700), (.45, .0570), (.53, .0430), (.60, .0320), (.655, .0240), (.695, .0190), (.735, .0125), (.79, .0035)],
              low=[(0, -.0030), (.003, -.0075), (.008, -.0105), (.015, -.0130), (.024, -.0150), (.034, -.0165), (.044, -.0180), (.052, -.0200), (.066, -.0245), (.0835, -.0310), (.11, -.0400), (.145, -.0490), (.19, -.0570), (.25, -.0610), (.32, -.0600), (.40, -.0530), (.48, -.0430), (.56, -.0320), (.62, -.0235), (.67, -.0180), (.705, -.0150), (.74, -.0100), (.79, -.0030)],
              wide=[(0, .1180), (.003, .1225), (.008, .1245), (.015, .1250), (.024, .1250), (.034, .1240), (.043, .1200), (.050, .1090), (.056, .0880), (.062, .0690), (.070, .0555), (.0835, .0490), (.10, .0480), (.13, .0540), (.17, .0610), (.22, .0650), (.28, .0640), (.35, .0580), (.43, .0480), (.51, .0370), (.59, .0265), (.66, .0185), (.70, .0140), (.74, .0085), (.79, .0018)],
              belly=[(0, 3.4), (.045, 3.0), (.075, 2.3), (.2, 2.15), (.5, 2.0)], back=[(0, 3.4), (.045, 2.8), (.075, 2.1), (.2, 1.95), (.5, 1.8)], middle=[(0, .5), (.1, .46), (.2, .44), (.6, .5)],
              moves=dict(sway=[.012, -.085, .190, .95], flutter=.3, shine=.24))
    f.eye(.0230, .0010, .0066, pupil=.60, colour=(.72, .62, .34), ring=(.09, .08, .05), bulge=.55, forward=.10, up=.0, sides=14)
    for i, x in enumerate((.148, .1580, .168, .1775, .1865)):
        f.gill(x, 111 - i * 1.5, 72 + i * 2.0, lean=-.0013, lift=.0036)
    f.bite(19, .0062, SAW, upper=True, rows=2, sizes=[(0, .55), (.3, .9), (.75, 1.0), (1, .9)])
    f.bite(17, .0058, SPIKE, upper=False, rows=2, sizes=[(0, .55), (.3, .9), (.75, 1.0), (1, .9)])
    f.foil("dorsal", root=[(.226, .0770), (.318, .0760)], tip=[(.338, .2360), (.3390, .2180), (.3300, .1750), (.3260, .1350), (.3310, .1000), (.3460, .0740)], thick=.0095, cols=10, rows=8, size=(230, 200), curl=[(0, .13), (.4, .05), (1, 0)])
    f.foil("second", root=[(.598, .0320), (.640, .0260)], tip=[(.660, .0830), (.6620, .0710), (.6570, .0500), (.6610, .0360), (.6880, .0240)], thick=.0044, cols=7, rows=4, size=(120, 90), curl=[(0, .12), (1, 0)])
    f.foil("anal", root=[(.586, -.0275), (.640, -.0205)], tip=[(.652, -.0760), (.6540, -.0620), (.6460, -.0420), (.6540, -.0300), (.6760, -.0190)], thick=.0042, cols=7, rows=4, size=(120, 90), curl=[(0, -.12), (1, 0)])
    f.foil("top lobe", root=[(.688, .0180), (.724, .0135), (.772, .0040)], tip=[(1.0, .1640), (.985, .1430), (.9820, .1300), (.9660, .1270), (.8900, .0700), (.8280, .0230), (.8080, .0010)], thick=.0080, kind=TAIL, cols=11, rows=8, size=(330, 180), curl=[(0, .05), (.5, .02), (1, 0)])
    f.foil("low lobe", root=[(.704, -.0145), (.766, -.0045)], tip=[(.788, -.1160), (.7930, -.0970), (.7880, -.0600), (.7930, -.0220), (.8050, .0040)], thick=.0068, kind=TAIL, cols=7, rows=6, size=(170, 170), curl=[(0, -.10), (1, 0)])
    f.foil("side", root=[(.190, -.0330), (.248, -.0430)], tip=[(.300, -.1880), (.3080, -.1740), (.3000, -.1280), (.2880, -.0860), (.2820, -.0520)], thick=.0085, kind=PECTORAL, cols=9, rows=6, size=(280, 190), out=(60, 54), curl=[(0, .10), (.5, .03), (1, 0)])
    f.foil("belly", root=[(.460, -.0440), (.505, -.0380)], tip=[(.524, -.1060), (.5270, -.0920), (.5190, -.0680), (.5250, -.0480), (.5420, -.0360)], thick=.0042, kind=PELVIC, cols=7, rows=4, size=(130, 100), out=(40, 38), curl=[(0, -.08), (1, 0)])

    def paint(p):
        back, side = (.345, .335, .290), (.490, .480, .425)
        if p.part == "body":
            countershade(f, p, back, side, (.930, .925, .885), [(0, -.0010), (.03, -.0020), (.055, -.006), (.10, -.010), (.17, -.020), (.25, -.026), (.40, -.024), (.55, -.018), (.64, -.0150), (.71, -.0130), (.79, -.008)], band=.016)
            head = smooth(.085, .055, p.x)
            shagreen(p, smooth(.12, .30, p.up))
            p.tone(1.10, head * smooth(.55, .8, p.up) * smooth(.0, .012, p.x))
            p.hatch(smooth(.24, .02, p.up) * smooth(.14, .20, p.x), gap=.0060, turn=62, strength=.17, colour=(.48, .47, .41))
            mouth_line(f, p, furrow=.0, wide=.0030)
            slits(f, p)
            dice = np.random.default_rng(11)
            under = [(dice.uniform(.004, .050), dice.uniform(-.115, -.018), dice.uniform(.0006, .0013)) for _ in range(170)]
            p.dots(under, .001, (.42, .41, .37))
            on_skin(p, lambda q: (q.stroke([(.0035, -.020), (.0065, -.031), (.0050, -.040)], .0036, thin=(.5, 1, .4)),   # the nostril, by the notch near each end
                                  q.stroke([(.0050, -.040), (.0060, -.060), (.0055, -.084)], .0016, (.55, .53, .47), thin=(1, .8, .1))))
            for pts in ([(.262, .050), (.284, .038), (.300, .035)], [(.267, .041), (.290, .029), (.306, .027)], [(.40, .012), (.425, .026)]):
                scar(p, pts, .0022)
            p.stroke([(.11, .0110), (.20, .0140), (.35, .0110), (.55, .0050), (.76, .0008)], .0011, (.21, .20, .16), thin=(.4, 1, .6), strength=.45)
        else:
            fin_paint(p, {"top lobe": (.415, .405, .355), "low lobe": (.44, .43, .38)}.get(p.part, (.43, .42, .37)), (.23, .22, .185))
            p.tone(.88, smooth(.80, 1.0, p.up))
    f.paint = paint
    return f


# ---------------------------------------------------------------- the ones that live on the reef and in the sand

def blotches(p, size, full, seed, across=0.82, wob=0.12):
    """Spots of all sizes, never touching, as on a leopard. Gives how far each dot is outside the nearest one."""
    a = p.x / size + .5 * noise(p.x, p.round, size * 3, seed + 5)
    b = p.round / (size * across)
    best = np.full(p.x.shape, 9.0)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            k, l = np.floor(a) + i, np.floor(b) + j
            x = k + .5 + .62 * (chance(k, l, seed) - .5)
            y = l + .5 + .62 * (chance(k, l, seed + 1) - .5)
            r = full * (.45 + .75 * chance(k, l, seed + 2))
            t = chance(k, l, seed + 3) * math.pi
            dx, dy = a - x, b - y
            u, v = dx * np.cos(t) + dy * np.sin(t), dy * np.cos(t) - dx * np.sin(t)
            best = np.minimum(best, np.hypot(u * .82, v * 1.18) - r)
    return (best + wob * noise(p.x, p.round, size * .45, seed + 4)) * size


def moray():
    """Gymnothorax javanicus, the giant moray: as thick as a thigh, tan with leopard spots, and a mouth that is never quite shut."""
    f = Dense("moray", long=1.80, end=1.0, belly=2.0, back=1.9, middle=.5, rings=38, around=(4, 6), size=(1024, 512), body_high=296, bunch=1.45,
              top=[(0, .0045), (.005, .0125), (.014, .0170), (.028, .0205), (.040, .0262), (.056, .0365), (.076, .0465), (.100, .0520), (.14, .0525), (.22, .0505), (.35, .0480), (.52, .0420), (.70, .0320), (.85, .0205), (.95, .0095), (1.0, .0015)],
              low=[(0, -.0075), (.005, -.0135), (.014, -.0168), (.030, -.0208), (.050, -.0275), (.072, -.0370), (.098, -.0450), (.13, -.0480), (.20, -.0465), (.35, -.0445), (.55, -.0385), (.75, -.0275), (.9, -.0150), (1.0, -.0015)],
              wide=[(0, .0060), (.005, .0115), (.014, .0158), (.028, .0200), (.045, .0262), (.066, .0345), (.092, .0405), (.13, .0420), (.20, .0390), (.35, .0345), (.55, .0280), (.75, .0190), (.9, .0095), (1.0, .0012)],
              moves=dict(sway=[.0, -.05, .12, 1.6], shine=.30))
    f.shader = "eel"
    f.eye(.0250, .0098, .0043, pupil=.50, colour=(.72, .80, .82), ring=(.16, .16, .13), bulge=.50, sides=14, forward=.30, up=.18, brow=.30)
    f.mouth(corner=(.0580, -.0035), tip=.0010, throat=.060, opens=38, lifts=12, lips=.0024, lip_colour=(.60, .50, .34), inside=(.80, .60, .58), high=.55, sag=.0010)
    f.teeth(12, .0080, True, .16, .98, lean=.45, sizes=[(.1, .45), (.5, .85), (.80, 1.25), (1, 1.0)], inset=.92, wide=.24)
    f.teeth(11, .0072, False, .18, .97, lean=.35, sizes=[(.1, .45), (.5, .85), (.86, 1.3), (1, 1.1)], inset=.80, wide=.24)
    f.fin("back", root=[(.086, .0480), (.14, .0515), (.35, .0465), (.70, .0310), (.985, .0030)], tip=[(.100, .0520), (.15, .0735), (.36, .0730), (.72, .0560), (1.012, .0040)], cols=26, rows=1, size=(1000, 64))
    f.fin("under", root=[(.46, -.0400), (.70, -.0300), (.985, -.0030)], tip=[(.475, -.0430), (.72, -.0470), (1.012, -.0040)], cols=14, rows=1, size=(420, 40))

    def paint(p):
        tan, dark = (.640, .520, .315), (.120, .090, .065)
        if p.part == "body":
            head = smooth(.115, .055, p.x)
            p.fill(tan)
            p.fill((.500, .455, .245), head * smooth(.35, .75, p.up))      # an olive crown
            p.fill((.780, .690, .500), smooth(.34, .10, p.up) * .75)
            shade_by = 1 + .10 * noise(p.x, p.round, .030, 61) + .06 * noise(p.x, p.round, .009, 62)
            p.rgb = np.clip(p.rgb * shade_by[..., None], 0, 1)
            net = blotches(p, .0225, .43, 71)
            body = smooth(.085, .125, p.x)
            p.fill((.330, .245, .140), p.soft(net - .0016) * body * .75)
            p.fill(dark, p.soft(net) * body)
            fine = blotches(p, .0085, .30, 75)
            p.fill((.215, .175, .095), p.soft(fine) * (1 - body) * smooth(.16, .40, p.up) * .90)
            small = blotches(p, .0135, .24, 79)
            p.fill(dark, p.soft(small) * body * smooth(.004, .010, net) * .75)
            for i in range(9):                                      # folds of skin on the throat
                x = .058 + i * .0064
                p.stroke([(x, -.030 - .3 * (x - .05)), (x + .0035, -.016), (x + .002, -.007 + .002 * chance(i, 1))], .0013, (.30, .22, .13), thin=(.2, 1, .2), strength=.75)
            p.shape([(.1130, -.0100), (.1180, -.0010), (.1235, -.0045), (.1225, -.0145), (.1165, -.0185)], (.030, .022, .018), .0)   # the gill hole
            p.stroke([(.1105, -.0110), (.1165, .0025), (.1250, -.0010)], .0022, (.80, .70, .50), thin=(.2, 1, .2), strength=.7)
            p.shape([(.0035, .0035), (.0055, .0052), (.0070, .0040), (.0050, .0024)], INK, 0)     # nostrils
            p.stroke([(.0145, .0128), (.0175, .0150), (.0205, .0140)], .0018)
            p.stroke([(.032, .0150), (.046, .0190), (.060, .0270)], .0016, (.25, .20, .11), thin=(.1, 1, .1), strength=.7)
            p.stroke([(.033, .0040), (.048, .0045), (.062, .0085)], .0016, (.25, .20, .11), thin=(.1, 1, .1), strength=.6)
            p.stroke([(.0600, -.0040), (.0640, -.0030), (.0672, -.0060)], .0022, thin=(1, .8, .1))
            p.hatch(smooth(.22, .02, p.up), gap=.0040, turn=62, strength=.35, colour=(.42, .33, .19))
        else:
            p.fill((.560, .450, .265))
            row = np.floor(p.along * 74)
            p.fill(dark, p.soft((np.hypot((p.along * 74 - row - .5) * .9, (p.up - .38 - .3 * (chance(row, 1) - .5)) * 2.4) - .26 - .20 * chance(row, 2)) * .010))
            p.rim((.80, .72, .52), .0022)
            p.rays(120 if p.part == "back" else 60, wide=.0011, strength=.28, split=1.0, dark=.08)
            p.root(wide=.008, strength=.5)
    f.paint = paint
    return f


def triggerfish():
    """Balistoides viridescens, the titan triggerfish: a moustache, a spine it can lock upright, and a temper."""
    f = Dense("triggerfish", long=.60, end=.842, belly=1.75, back=1.7, middle=.5, rings=22, around=(5, 7), size=(1024, 640), body_high=370, bunch=1.15,
              top=[(0, .0135), (.008, .0270), (.03, .0430), (.07, .0670), (.12, .1000), (.18, .1390), (.25, .1770), (.32, .2030), (.40, .2170), (.48, .2130), (.56, .1900), (.64, .1490), (.71, .1050), (.77, .0670), (.81, .0510), (.842, .0480)],
              low=[(0, -.0135), (.008, -.0270), (.03, -.0450), (.07, -.0730), (.13, -.1150), (.20, -.1620), (.28, -.2070), (.36, -.2370), (.44, -.2440), (.52, -.2230), (.60, -.1790), (.67, -.1310), (.73, -.0890), (.78, -.0600), (.81, -.0500), (.842, -.0470)],
              wide=[(0, .0140), (.008, .0240), (.03, .0350), (.08, .0490), (.16, .0660), (.26, .0800), (.38, .0850), (.50, .0760), (.60, .0580), (.70, .0380), (.77, .0260), (.842, .0130)],
              moves=dict(sway=[.004, -.030, .095, .60], row=.35, beat=1.0, flutter=2.4, shine=.22))
    f.dense = .22
    f.shader = "fish"
    f.eye(.248, .0960, .0265, pupil=.52, colour=(.86, .62, .22), ring=(.10, .08, .05), bulge=.42, sides=16, forward=.10, up=.12, brow=.16)
    f.mouth(corner=(.0500, -.0080), tip=.0, throat=.05, opens=34, lifts=7, lips=.0125, lip_colour=(.83, .70, .40), inside=(.36, .12, .10), high=.45, sag=.0)
    f.teeth(4, .0260, True, .55, .98, sizes=[(.5, .7), (1, 1.1)], inset=.80, wide=.50)
    f.teeth(4, .0240, False, .55, .98, sizes=[(.5, .7), (1, 1.1)], inset=.74, wide=.50)
    f.fin("back", root=[(.492, .2080), (.600, .1720), (.722, .0960)], tip=[(.535, .3200), (.575, .3160), (.660, .2420), (.752, .1180)], cols=16, rows=2, size=(250, 120))
    f.fin("under", root=[(.505, -.2260), (.600, -.1790), (.722, -.0950)], tip=[(.548, -.3260), (.585, -.3180), (.664, -.2420), (.752, -.1160)], cols=15, rows=2, size=(250, 120))
    f.fin("tail", root=[(.835, .0480), (.838, 0), (.835, -.0470)], tip=[(1.0, .1220), (.978, .0750), (.976, 0), (.978, -.0730), (1.0, -.1200)], kind=TAIL, cols=14, rows=3, size=(180, 200), curl=[(0, -.06), (.5, 0), (1, .06)])
    f.fin("side", root=[(.330, -.0020), (.337, -.0560)], tip=[(.420, .0380), (.442, .0060), (.436, -.0360), (.402, -.0680)], kind=PECTORAL, cols=9, rows=2, out=(42, 30), size=(150, 110))
    f.fin("keel", root=[(.405, -.2360), (.500, -.2230)], tip=[(.445, -.2900), (.505, -.2290)], cols=6, rows=1, size=(110, 56))

    def paint(p):
        ochre = (.800, .600, .240)
        if p.part == "body":
            head = smooth(.345, .285, p.x + .10 * np.abs(p.y))
            p.fill((.500, .465, .240))
            p.fill((.330, .350, .235), smooth(.05, .20, p.y + .03 * noise(p.x, p.y, .08, 81)) * (1 - head))
            p.fill((.640, .555, .280), smooth(-.05, -.19, p.y + .03 * noise(p.x, p.y, .08, 82)) * (1 - head))
            p.scales(.0390, .62, (1 - head) * smooth(.84, .78, p.x), wide=.0034, light=.22, dark=.38, tall=1.25, gaps=.2, colour=(.075, .075, .050))
            p.fill((.86, .80, .56), smooth(.735, .770, p.x) * .72)          # a pale stalk to the tail, with rows of little spines
            for r in range(5):
                for k in range(6):
                    p.dots([(.742 + k * .0150, -.034 + r * .0165, .0060)], .006, INK)
            p.fill(ochre, head * smooth(.055, -.02, p.y + .02 * noise(p.x, p.y, .05, 83)))
            p.fill((.435, .430, .225), head * smooth(.02, .09, p.y + .02 * noise(p.x, p.y, .05, 84)))
            p.fill((.900, .800, .500), head * smooth(-.10, -.19, p.y) * .8)
            dark = (.105, .110, .085)                                # the band that runs over the eyes and down to the side fin
            p.stroke([(.300, .200), (.262, .130), (.262, .070), (.300, .0), (.335, -.045)], .060, dark, thin=(.8, 1.0, .9, .95, .6), strength=.93)
            p.stroke([(.205, .150), (.226, .100), (.262, .055)], .010, (.86, .80, .50), thin=(.5, 1, .3), strength=.85)
            p.stroke([(.235, .165), (.249, .125)], .008, (.86, .80, .50), thin=(.3, 1, .3), strength=.7)
            p.stroke([(.022, .0265), (.060, .0140), (.105, -.0060), (.165, -.0400)], .0170, dark, thin=(.6, 1.0, .75, .1), strength=.95)   # the moustache
            p.stroke([(.030, -.0390), (.075, -.0480), (.130, -.0700)], .0060, (.50, .36, .14), thin=(.3, 1, .1), strength=.8)
            for i in range(5):                                       # lines on the cheek
                y = -.030 - i * .026
                p.stroke([(.120 + i * .012, y), (.180 + i * .010, y - .018), (.250, y - .028)], .0042, (.52, .36, .14), thin=(.1, 1, .1), strength=.72)
            p.stroke([(.170, .0980), (.196, .0930), (.214, .0910)], .0080, INK, thin=(.2, 1, .4))   # the groove in front of the eye
            p.gill([(.332, .0400), (.322, .0160), (.318, -.0080)], wide=.0090)
            p.shape([(.300, .2010), (.338, .2085), (.400, .2175), (.398, .2050), (.330, .1930)], (.060, .065, .055), 0)   # where the spine folds away
            p.hatch(smooth(.24, .04, p.up), gap=.0140, turn=62, strength=.40, colour=(.33, .28, .12))
        elif p.part == "keel":
            p.fill((.640, .500, .240))
            p.rays(7, wide=.0050, strength=.8, split=1.0)
        else:
            p.fill({"tail": (.700, .620, .330), "side": (.800, .690, .380)}.get(p.part, (.840, .660, .280)))
            p.rays({"back": 22, "under": 20, "tail": 16, "side": 12}[p.part], wide=.0040, strength=.62, split=.62, dark=.12, colour=(.30, .22, .08))
            p.rim((.050, .050, .042), {"tail": .030, "side": .008}.get(p.part, .026))
            if p.part == "tail":
                p.fill((.16, .16, .11), smooth(.40, .02, p.up) * .6)
            p.root(wide=.018)
    f.paint = paint
    return f


def trigger_spine():
    """The triggerfish's back spine, on its own so that it can stand up and fold away. It turns about its own origin."""
    f = Fish("trigger_spine", long=.60, end=.03, rings=3, around=(1, 1), size=(128, 128), body_high=16, top=[(0, .0), (.03, .0)], low=[(0, -.001), (.03, -.001)], wide=[(0, .001), (.03, .001)],
             moves=dict(shine=.15))
    f.origin = .0
    f.shader = "fish"
    f.fin("spines", root=[(0, 0), (.060, .004), (.100, .003)], tip=[(.012, .105), (.050, .072), (.100, .012)], cols=0, spines=3, notch=.24, ribbon=.10, rows=2, size=(120, 44))

    def build(old=f.build):
        old()
        f.V[:, 2] += .5 * f.long
        n = len(f.V)
        f.V, f.N, f.T, f.C = (np.concatenate([q, q]) for q in (f.V, f.N, f.T, f.C))
        f.V[:, 0] += np.repeat([.0028, -.0028], n) * (1 - np.clip(f.V[:, 1] / .06, 0, 1))
        f.F = np.concatenate([f.F, f.F + n])
    f.build = build

    def paint(p):
        p.fill((.20, .20, .13))
        if p.part == "spines":
            p.fill((.66, .55, .28), smooth(.60, .15, p.up) * .6)
            p.rays(3, wide=.016, strength=.95, split=1.0, dark=0, colour=(.05, .05, .04))
            p.rim(INK, .006)
    f.paint = paint
    return f


def stonefish():
    """Synanceia verrucosa, the reef stonefish. A warty lump with a mouth that opens straight up, and thirteen poisoned needles in its back."""
    f = Fish("stonefish", long=.32, end=.86, belly=2.8, back=2.0, middle=.34, rings=30, around=(4, 11), size=(1024, 512), body_high=300, bunch=1.0,
             top=[(0, .085), (.02, .135), (.06, .180), (.12, .205), (.19, .200), (.26, .235), (.36, .262), (.46, .245), (.58, .185), (.70, .120), (.80, .085), (.86, .070)],
             low=[(0, -.030), (.02, -.070), (.06, -.105), (.14, -.128), (.30, -.135), (.50, -.130), (.66, -.105), (.78, -.070), (.86, -.045)],
             wide=[(0, .075), (.02, .125), (.06, .180), (.12, .225), (.20, .245), (.32, .235), (.45, .195), (.58, .135), (.70, .080), (.80, .048), (.86, .034)],
             moves=dict(sway=[.0, .0, .02, .5], flutter=.30, shine=.10))
    f.shader = "fish"
    f.eye(.135, .1890, .0170, pupil=.42, colour=(.62, .44, .24), ring=(.14, .10, .08), bulge=.55, sides=10, forward=.15, up=.75)
    f.fin("needles", root=[(.225, .205), (.36, .245), (.50, .215), (.645, .135)], tip=[(.232, .272), (.415, .318), (.580, .285), (.715, .172)], cols=0, spines=13, notch=.52, ribbon=.16, rows=2, size=(360, 90))
    f.fin("back", root=[(.660, .130), (.785, .080)], tip=[(.715, .205), (.780, .190), (.835, .110)], cols=9, rows=1, size=(110, 70))
    f.fin("tail", root=[(.850, .070), (.855, .010), (.850, -.045)], tip=[(.975, .115), (1.0, .012), (.970, -.090)], kind=TAIL, cols=10, rows=2, size=(140, 120))
    f.fin("side", root=[(.225, .010), (.300, -.050), (.360, -.105)], tip=[(.330, .195), (.470, .110), (.560, -.040), (.500, -.150)], kind=PECTORAL, cols=15, rows=3, out=(62, 88), bow=.02, size=(320, 150))

    def build(old=f.build):
        old()
        dice = np.random.default_rng(17)
        L = f.long
        skin = f.C[:, 1] < .05
        warts = [(dice.uniform(-.24, .24) * L, dice.uniform(-.08, .26) * L, (dice.uniform(0, .8) - .5) * L, dice.uniform(.016, .042) * L) for _ in range(150)]
        lift = .013 * L * (noise(f.V[:, 2] / L + f.V[:, 0] / L * 1.7, f.V[:, 1] / L * 1.3 + f.V[:, 0] / L, .055, 91) + .6 * noise(f.V[:, 2] / L - f.V[:, 0] / L, f.V[:, 1] / L + 1.9 * f.V[:, 0] / L, .021, 92))
        for x, y, z, r in warts:
            d = np.linalg.norm(f.V - [x, y, z], axis=1) / r
            lift += .34 * r * np.clip(1 - d, 0, 1) ** .7
        f.V = f.V + f.N * (lift * skin)[:, None]
        fn = np.cross(f.V[f.F[:, 1]] - f.V[f.F[:, 0]], f.V[f.F[:, 2]] - f.V[f.F[:, 0]])
        _, same = np.unique(np.round(f.V / L, 5), axis=0, return_inverse=True)
        same = same.ravel()
        total = np.zeros((same.max() + 1, 3))
        for k in range(3):
            np.add.at(total, same[f.F[:, k]], fn)
        n = total[same] / np.maximum(np.linalg.norm(total[same], axis=1, keepdims=True), 1e-12)
        f.N = np.where(skin[:, None], n, f.N)
    f.build = build

    def paint(p):
        a, b = p.x, (p.round if p.round is not None else p.y)
        p.fill((.400, .335, .310))
        big = noise(a, b, .110, 101) + .5 * noise(a, b, .045, 102)
        p.fill((.300, .235, .255), smooth(.0, .5, big))              # purple brown
        p.fill((.520, .455, .370), smooth(.05, .55, noise(a, b, .085, 103)) * .8)
        p.fill((.700, .420, .190), smooth(.42, .72, noise(a, b, .060, 104) + .3 * noise(a, b, .018, 105)) * .55)   # rust and yellow, like crusts of sponge
        p.fill((.800, .660, .300), smooth(.60, .82, noise(a, b, .042, 106) + .3 * noise(a, b, .014, 107)) * .42)
        p.fill((.680, .400, .430), smooth(.62, .85, noise(a, b, .050, 108) + .3 * noise(a, b, .015, 109)) * .45)   # and pink weed
        p.fill((.380, .420, .270), smooth(.50, .80, noise(a, b, .070, 110) + .3 * noise(a, b, .016, 111)) * .55)
        grit = noise(a, b, .0085, 112)
        p.rgb = np.clip(p.rgb * (1 + .17 * grit + .10 * noise(a, b, .0034, 113))[..., None], 0, 1)
        if p.part == "body":
            q = blotches(p, .046, .34, 121)                          # warts: light on top, dark round the foot
            p.tone(1.34, p.soft(q + .008))
            p.fill(INK, p.soft(np.abs(q - .0015) - .0021) * smooth(-.1, .5, noise(a, b, .03, 122)) * .85)
            q = blotches(p, .021, .30, 125)
            p.tone(1.22, p.soft(q))
            p.fill(INK, p.soft(np.abs(q) - .0010) * .5)
            p.stroke([(.052, -.045), (.030, .020), (.018, .075), (.012, .098)], .0170, thin=(.1, .9, 1.0, .9))   # the mouth, straight up and down
            p.stroke([(.070, -.030), (.052, .035), (.044, .095)], .0070, (.78, .66, .52), thin=(.1, 1, .4), strength=.75)
            for i in range(7):                                       # a fringe along the lip
                y = -.030 + i * .019
                p.stroke([(.040 - i * .003, y), (.022 - i * .002, y + .004)], .0060, (.80, .68, .52), thin=(1, .3), strength=.8)
            p.stroke([(.190, .080), (.225, .030), (.235, -.040)], .0100, thin=(.1, 1, .1), strength=.8)
            p.stroke([(.075, .150), (.110, .155), (.140, .150)], .0060, thin=(.1, 1, .1))
            p.fill((.70, .62, .50), smooth(.16, .04, p.up) * .7)
        else:
            if p.part == "needles":
                p.rays(12, wide=.0120, strength=.55, split=1.0, dark=.15)
                p.fill((.87, .80, .66), smooth(.80, .95, p.up) * .85)
            else:
                p.rays({"side": 15, "tail": 10, "back": 9}[p.part], wide=.0100, strength=.8, split=.6, dark=.22)
                wave = np.mod(p.up * 3.0 + .25 * noise(a, b, .05, 131), 1)
                p.fill((.660, .540, .360), smooth(.70, .85, wave) * .5)
                p.rim((.80, .72, .58), .008)
            p.root(wide=.03, strength=.6)
    f.paint = paint
    return f


def pilot_fish():
    """Naucrates ductor. Striped little fish that swim under a whitetip's chin, eat its scraps and are never eaten."""
    f = Fish("pilot_fish", long=.30, end=.80, belly=2.0, back=2.0, middle=.5, rings=11, around=(3, 3), size=(256, 224), body_high=112, bunch=1.2,
             top=[(0, .004), (.02, .028), (.08, .062), (.18, .096), (.32, .112), (.48, .102), (.62, .072), (.73, .036), (.80, .022)],
             low=[(0, -.006), (.02, -.030), (.08, -.064), (.18, -.098), (.32, -.114), (.48, -.100), (.62, -.068), (.73, -.034), (.80, -.021)],
             wide=[(0, .006), (.02, .022), (.08, .042), (.20, .060), (.34, .064), (.50, .052), (.64, .032), (.75, .018), (.80, .010)],
             moves=dict(sway=[.010, -.060, .150, 1.0], beat=1.6, flutter=.8, shine=.45, silver=.5))
    f.shader = "fish"
    f.eye(.085, .0180, .0160, pupil=.62, colour=(.90, .88, .74), ring=(.15, .15, .14), bulge=.35, sides=8)
    f.fin("back", root=[(.360, .108), (.690, .046)], tip=[(.420, .182), (.500, .140), (.730, .070)], cols=6, rows=1, size=(80, 40))
    f.fin("under", root=[(.460, -.100), (.690, -.044)], tip=[(.520, -.160), (.580, -.118), (.730, -.066)], cols=5, rows=1, size=(60, 40))
    f.fin("tail", root=[(.792, .022), (.795, 0), (.792, -.021)], tip=[(1.0, .150), (.880, .030), (.862, 0), (.880, -.030), (1.0, -.150)], kind=TAIL, cols=8, rows=2, size=(70, 76))
    f.fin("side", root=[(.225, -.010), (.232, -.040)], tip=[(.330, -.006), (.300, -.060)], kind=PECTORAL, cols=3, rows=1, size=(40, 36))

    def paint(p):
        if p.part == "body":
            p.fill((.400, .520, .600))
            p.fill((.800, .860, .870), smooth(.52, .34, p.up))
            for x in (.085, .215, .345, .475, .600, .715):
                p.fill((.070, .095, .150), p.soft(np.abs(p.x - x - .10 * p.y * (1 if x < .3 else -.3) - .006 * noise(p.x, p.y, .06, 141)) - .031) * .96)
            p.stroke([(.004, -.004), (.030, -.010), (.050, -.018)], .008)
            p.gill([(.150, .060), (.178, .010), (.160, -.060)], wide=.010)
        elif p.part == "tail":
            p.fill((.300, .380, .430))
            p.rays(9, wide=.005, strength=.6)
            p.fill((.93, .94, .92), smooth(.125, .135, np.abs(p.y)))
        else:
            p.fill((.180, .230, .300))
            p.rays(8, wide=.005, strength=.6)
            p.rim((.90, .92, .90), .008)
    f.paint = paint
    return f


# ---------------------------------------------------------------- the stingray, which is no fish shape at all

class Ray(Fish):
    """A disc and a tail. In metres: s runs from the snout at 0 to the back of the disc at DISC, and o is out to the side."""
    DISC, TAIL, HALF = .80, 1.00, .40

    def __init__(self):
        super().__init__("stingray", long=1.80, end=1.0, top=[(0, .01), (1, .01)], low=[(0, -.01), (1, -.01)], wide=[(0, .01), (1, .01)], size=(1024, 640), moves=dict(shine=.25, flutter=1.0))
        self.shader, self.origin = "ray", .0
        self.half = curve([(0, .035), (.015, .085), (.05, .150), (.12, .232), (.22, .312), (.34, .368), (.46, .396), (.56, .398), (.66, .376), (.75, .330), (.83, .262), (.90, .180), (.96, .105), (1.0, .055)])
        self.thick = curve([(0, .008), (.06, .030), (.16, .058), (.30, .082), (.46, .080), (.64, .062), (.82, .044), (1.0, .036)])

    def top_at(self, t, q):
        """The height of the back at t along the disc, q out to the side: 0 is the middle and 1 the rim."""
        q = np.abs(q)
        y = self.thick(t) * (np.clip(1 - (q / .46) ** 2, 0, 1) ** 1.3 * .55 + (1 - q ** 1.7) * .45) + .004
        o = q * self.half(t)
        eye = np.hypot((t * self.DISC - .150) / .050, (o - .056) / .034)
        return y + .030 * np.exp(-eye ** 2 * 1.5)

    def pack(self):
        self.spots_for = {"back": (0, 0, 512, 512), "belly": (512, 0, 512, 512), "tail": (0, 512, 1024, 72), "eye": (0, 584, 56, 56), "sting": (60, 584, 60, 40), "keel": (130, 584, 400, 50)}

    def flat(self, s, o):
        return .5 + o / (2.06 * self.HALF), s / (self.DISC * 1.02) * .985 + .0075

    def build(self):
        self.pack()
        L = self.long
        rows, cols = 22, 23
        ts = np.linspace(0, 1, rows) ** .92
        qs = np.sin(np.linspace(-1, 1, cols) * math.pi / 2)
        for under in (False, True):
            pts, uv, col = [], [], []
            for t in ts:
                for q in qs:
                    o = q * float(self.half(t))
                    y = float(self.top_at(t, q)) if not under else -.012 * (1 - q * q) + .002
                    if abs(q) > .999:
                        y = .003
                    pts.append((t * self.DISC / L, y / L, o / L))
                    uv.append(self.on("belly" if under else "back", *self.flat(t * self.DISC, o)))
                    col.append((abs(o) / self.HALF, .1 if under else 0.0, 0.0))
            self.add(pts, uv, col, self.grid(rows, cols), (0, -1 if under else 1, 0), group="under" if under else "disc")
        n = 30                                                      # the tail, thick at the root
        s = np.linspace(-.10, self.TAIL, n)
        fat = np.interp(s, [-.10, 0, .12, .35, .60, 1.0], [.030, .034, .027, .017, .0095, .0022])
        line = [((self.DISC + k) / L, (.018 - .006 * smooth(0, .3, k)) / L, 0.0) for k in s]
        self.tube(line, fat / L, "tail", 0.0, .5, sides=8, reds=None)
        self.c[-1][:, 2] = np.repeat(np.clip(s / self.TAIL, 0, 1), 9)
        pts, uv, col = [], [], []                                   # a keel of skin under the end of it
        ks = np.linspace(.42, .98, 14)
        for i, k in enumerate(ks):
            deep = .034 * math.sin(math.pi * min((k - .42) / .50, 1) * .5) ** .6 * (1 - float(smooth(.80, .98, k))) + .002
            for y in (0.0, -deep):
                pts.append(((self.DISC + k) / L, (.010 + y) / L, 0.0))
                uv.append(self.on("keel", i / 13, 0.0 if y == 0 else 1.0))
                col.append((0, .5, k / self.TAIL))
        self.add(pts, uv, col, self.grid(14, 2), (1, 0, 0))
        for at, long in ((.36, .115), (.30, .090)):                 # two stings that lie along the top of the tail
            y = .014 + float(np.interp(at, s, fat))
            pts = [(self.DISC + at, y - .004, -.006), (self.DISC + at, y - .004, .006), (self.DISC + at + .012, y + .008, 0), (self.DISC + at + long, y + .012, 0)]
            self.add([(a / L, b / L, c / L) for a, b, c in pts], [self.on("sting", *q) for q in ((0, 0), (0, 1), (.1, .5), (1, .5))], [(0, .4, min((a - self.DISC) / self.TAIL, 1)) for a, _, _ in pts],
                     [(0, 2, 3), (1, 3, 2), (0, 3, 1), (0, 1, 2)], normals=self.about(pts))
        for side in (1, -1):                                        # the eyes, on top of the bumps
            here = np.array([.150, float(self.top_at(.150 / self.DISC, .056 / float(self.half(.150 / self.DISC)))) - .006, .060])
            face = np.array([-.25, .55, .85])
            face /= np.linalg.norm(face)
            a = np.cross([0, 1.0, 0], face)
            a /= np.linalg.norm(a)
            b = np.cross(face, a)
            pts, uv, nor = [here + face * .0105], [self.on("eye", .5, .5)], [face]
            for r, h in ((.0080, .0085), (.0145, .0030), (.0165, -.0050)):
                for k in range(12):
                    w = math.cos(k * math.pi / 6) * a + math.sin(k * math.pi / 6) * b
                    pts.append(here + w * r + face * h)
                    uv.append(self.on("eye", .5 - .5 * math.cos(k * math.pi / 6) * r / .0165, .5 - .5 * math.sin(k * math.pi / 6) * r / .0165))
                    nor.append(face + w * r / .0165)
            f = [(0, 1 + k, 1 + (k + 1) % 12) for k in range(12)]
            for i in range(2):
                for k in range(12):
                    p, q = 1 + i * 12 + k, 1 + i * 12 + (k + 1) % 12
                    f += [(p, p + 12, q + 12), (p, q + 12, q)]
            self.add([(p[0] / L, p[1] / L, side * p[2] / L) for p in pts], uv, [(.15, 1.0, 0)] * len(pts), f, (side, 1, 0), normals=np.array([np.array([q[2] * side, q[1], q[0]]) / np.linalg.norm(q) for q in nor]))
            hips = [(.70, .075), (.755, .160), (.850, .170), (.905, .115), (.860, .040)]     # the little back fins
            pts = [(a / L, .006 / L, side * b / L) for a, b in hips]
            self.add(pts, [self.on("back", *self.flat(min(a, .79), side * b)) for a, b in hips], [(.2, 0.0, 0)] * 5, [(0, 1, 2), (0, 2, 3), (0, 3, 4)], (0, 1, 0), group="hip%d" % side)
        self.finish()
        self.V[:, 2] += (.5 - .235) * L                             # the origin is .42 m behind its snout
        self.origin = .235

    def picture(self):
        import fish_kit
        from fish_kit import Spots
        w, h = self.size
        k = fish_kit.SS
        art = np.zeros((h * k, w * k, 3)) + .4

        def put(patch, rgb):
            x, y, pw, ph = self.spots_for[patch]
            art[y * k:(y + ph) * k, x * k:(x + pw) * k] = rgb
        dice = np.random.default_rng(23)
        blue = (.130, .480, .900)
        for part in ("back", "belly"):
            u, v = self.table(part)
            o, s = (u - .5) * 2.06 * self.HALF, (v - .0075) / .985 * self.DISC * 1.02
            half = np.interp(np.clip(s / self.DISC, 0, 1), np.linspace(0, 1, 200), self.half(np.linspace(0, 1, 200)))
            rim = half - np.abs(o)
            p = Spots(part, s, o, o, o, np.ones(u.shape), None, .0018)
            if part == "back":
                p.fill((.560, .470, .235))
                p.fill((.660, .575, .310), smooth(.10, .01, rim))
                p.fill((.440, .355, .170), np.exp(-(o / .085) ** 2) * smooth(.05, .2, s) * .70)
                p.rgb = np.clip(p.rgb * (1 + .13 * noise(s, o, .070, 151) + .08 * noise(s, o, .018, 152) + .05 * noise(s, o, .006, 153))[..., None], 0, 1)
                spots = []
                for _ in range(2600):
                    x, y = dice.uniform(.05, .79), dice.uniform(-.39, .39)
                    room = float(self.half(x / self.DISC)) - abs(y)
                    if room < .022 or (abs(x - .15) < .035 and abs(abs(y) - .056) < .030):
                        continue
                    r = (.0085 + .0150 * dice.uniform() ** 1.6) * (.55 + .45 * min(room / .12, 1))
                    if all(math.hypot(x - a, y - b) > (r + q) * 1.0 + .010 for a, b, q in spots):
                        spots.append((x, y, r))
                p.dots([(x, y, 2 * r + .011) for x, y, r in spots], .01, (.300, .250, .130), flesh=False)
                p.dots([(x, y, 2 * r) for x, y, r in spots], .01, blue, flesh=False)
                p.dots([(x - r * .25, y - r * .25, r * .8) for x, y, r in spots], .01, (.330, .680, .990), flesh=False)
                p.fill(blue, p.soft(np.abs(rim - .006) - .0032) * .85)
                for m in (1, -1):                                   # the breathing holes behind the eyes
                    p.shape([(.168, m * .066), (.186, m * .078), (.206, m * .074), (.198, m * .058), (.178, m * .054)], INK, 0)
                    p.stroke([(.140, m * .092), (.165, m * .094), (.205, m * .088)], .005, (.80, .72, .42), thin=(.2, 1, .2), strength=.8)
                    p.stroke([(.120, m * .034), (.150, m * .030), (.185, m * .036)], .005, thin=(.1, 1, .1), strength=.7)
                for i in range(26):                                 # pen strokes that run out to the rim like the bones of the wings
                    for m in (1, -1):
                        x = .06 + i * .0275
                        y = float(self.half(x / self.DISC))
                        p.stroke([(x + .02 * (1 - i / 13), m * y * .70), (x + .004 * (1 - i / 13), m * y * .93)], .0026, (.30, .24, .12), thin=(.1, 1, .2), strength=.60)
            else:
                p.fill((.930, .915, .870))
                p.fill((.700, .660, .540), smooth(.060, .012, rim) * .75)
                p.rgb = np.clip(p.rgb * (1 + .05 * noise(s, o, .05, 161))[..., None], 0, 1)
                p.stroke([(.112, -.050), (.122, -.022), (.118, 0), (.122, .022), (.112, .050)], .0110, (.42, .22, .20), thin=(.4, 1, 1, 1, .4))
                p.stroke([(.100, -.052), (.106, 0), (.100, .052)], .0050, thin=(.3, 1, .3))
                for m in (1, -1):
                    p.shape([(.078, m * .036), (.090, m * .052), (.098, m * .044), (.090, m * .030)], INK, 0)
                    for i in range(5):
                        p.stroke([(.205 + i * .032, m * (.088 - i * .006)), (.213 + i * .032, m * (.112 - i * .008)), (.207 + i * .032, m * (.134 - i * .010))], .0070, thin=(.2, 1, .2))
                p.stroke([(.700, .0), (.715, .001), (.735, .0)], .010, (.60, .45, .40))
            p.fill(INK, p.soft(np.abs(rim) - .0022))
            put(part, p.rgb)
        u, v = self.table("tail")                                    # two blue stripes, and white below. v runs round it from the top
        c = np.zeros(u.shape + (3,)) + np.array([.500, .410, .205])
        side = np.abs(np.mod(v + .5, 1) - .5)                       # 0 on top and .5 underneath
        c = np.where((side > .36)[..., None], np.array([.88, .85, .76]), c)
        stripe = np.abs(side - .19) < .055 * smooth(1.02, .80, u)
        c = np.where((np.abs(side - .19) < .085)[..., None], np.array([.250, .205, .105]), c)
        c = np.where(stripe[..., None], np.array(blue), c)
        c = c * (1 + .10 * np.sin(u * 240 + 3 * np.sin(v * 9)) * (side < .1))[..., None]
        c = np.where((u > .86)[..., None], c * .5 + np.array([.10, .26, .45]) * .5, c)
        put("tail", c)
        u, v = self.table("sting")
        put("sting", np.zeros(u.shape + (3,)) + np.array([.90, .86, .74]) * (1 - .5 * (np.mod(u * 12, 1) < .25))[..., None])
        u, v = self.table("keel")
        put("keel", np.where((v > .75)[..., None], np.array([.16, .42, .74]), np.array([.36, .30, .17])) * (1 - .3 * (np.mod(u * 40, 1) < .18))[..., None])
        self.iris = dict(colour=(.90, .72, .26), pupil=.58, ring=(.18, .14, .06), slit=.36, brow=0)
        put("eye", self.eye_picture())
        art = art.reshape(h, k, w, k, 3).mean((1, 3))
        return np.clip(art, 0, 1)


def stingray():
    """Taeniura lymma, the blue spotted ribbontail ray, grown to the size of a dinner table."""
    return Ray()


ALL = [whitetip, tiger_shark, hammerhead, bull_shark, moray, triggerfish, trigger_spine, stonefish, pilot_fish, stingray]


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    folder = sys.argv[sys.argv.index("--look") + 1] if "--look" in sys.argv else None
    names = [a for a in args[1:] if a != folder]
    for make in ALL:
        if not names or make.__name__ in names:
            animal = make()
            art = save(animal, args[0])
            if folder:
                (look if isinstance(animal, Shark) else look_small)(animal, art, f"{folder}/{animal.name}.png")
