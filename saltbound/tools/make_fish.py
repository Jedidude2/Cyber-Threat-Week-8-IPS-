"""Make the fish people collect: twelve real kinds, each with its own outline, fins and markings. fish_kit.py does the work.

Usage:  python make_fish.py <game folder> [name ...] [--look picture.png]
With --look it also draws the ones it made from the side, from the front quarter with the mouth open, from the front and from above.
"""
import sys
import numpy as np
from fish_kit import EYE, FIN, INK, PECTORAL, PELVIC, SPINE, TAIL, Fish, chance, look, maze, near_line, noise, path, save, smooth, tile


def body_tones(p, back, side, belly, high=0.72, low=0.24, wob=0.05):
    """Dark on top and pale below, in flat steps with a wandering edge."""
    w = wob * noise(p.x, p.y, 0.07, 11) + wob * 0.4 * noise(p.x, p.y, 0.022, 12)
    p.fill(side)
    p.fill(back, smooth(high - 0.012, high + 0.012, p.up + w))
    p.fill(belly, 1 - smooth(low - 0.012, low + 0.012, p.up + w))


def gloss(p, at=0.80, wide=0.030, strength=0.30):
    """A broken streak of light along the back, which makes the skin look wet."""
    d = np.abs(p.up - at - .03 * noise(p.x, p.y, .11, 15)) - wide * smooth(.05, .25, p.x) * smooth(.92, .6, p.x / .85)
    p.tone(1 + strength, (d < 0) * (noise(p.x, p.y, .045, 16) > -.25) * 1.0)


def fan(p, near, far, count, rays=(0.30, 0.10, 0.05), wide=.0030, strength=.65, split=.55, mid=.5, root=.5):
    """An ordinary fin: one colour at the root and another at the rim, with rays."""
    p.fill(near)
    p.fill(far, smooth(mid - .10, mid + .10, p.up + .06 * noise(p.x, p.y, .05, 17)))
    p.rays(count, wide=wide, strength=strength, colour=rays, split=split)
    p.root(wide=.022, strength=root)


def scatter(count, seed, box, apart):
    """Places for spots, never too close to each other: (x, round) inside a box."""
    dice, out = np.random.default_rng(seed), []
    for _ in range(count * 40):
        q = dice.uniform((box[0], box[2]), (box[1], box[3]))
        if all((q[0] - a) ** 2 + (q[1] - b) ** 2 > apart ** 2 for a, b in out):
            out.append(tuple(q))
            if len(out) == count:
                break
    return out


# ---------------------------------------------------------------- small ones, for the tank

def clownfish():
    f = Fish("clownfish", long=0.14, end=0.82, belly=2.0, back=1.9, middle=0.52, rings=16,
             top=[(0, .002), (.008, .028), (.03, .064), (.08, .108), (.15, .144), (.25, .170), (.35, .174), (.47, .167), (.60, .136), (.70, .097), (.78, .070), (.82, .067)],
             low=[(0, -.012), (.008, -.034), (.03, -.060), (.08, -.098), (.15, -.134), (.26, -.162), (.38, -.166), (.50, -.153), (.62, -.115), (.72, -.080), (.79, -.066), (.82, -.064)],
             wide=[(0, .010), (.01, .022), (.04, .042), (.10, .063), (.20, .078), (.30, .080), (.45, .068), (.60, .045), (.70, .028), (.78, .015), (.82, .008)],
             moves=dict(sway=[.020, -.060, .150, 0.85], row=1.0, beat=1.25, flutter=1.2, shine=.25))
    f.eye(.108, .042, .027, pupil=.60, colour=(.95, .50, .14), ring=(.12, .05, .03), bulge=.42)
    f.mouth(corner=(.052, -.026), tip=-.004, throat=.08, opens=24, lifts=6, lips=.0055, lip_colour=(.97, .50, .14))
    f.fin("dorsal", root=[(.195, .140), (.33, .168), (.47, .158), (.60, .128), (.715, .088)],
          tip=[(.225, .205), (.33, .240), (.455, .222), (.505, .206), (.575, .238), (.66, .238), (.755, .190), (.765, .115)], cols=16, rows=2, size=(250, 84))
    f.fin("anal", root=[(.505, -.145), (.60, -.118), (.705, -.080)], tip=[(.535, -.205), (.60, -.232), (.69, -.215), (.765, -.150), (.755, -.095)], cols=9, rows=2, size=(130, 74))
    f.fin("tail", root=[(.80, .066), (.805, 0), (.80, -.064)], tip=[(.905, .108), (.965, .092), (.995, .045), (1.0, 0), (.995, -.045), (.965, -.090), (.905, -.105)], kind=TAIL, cols=12, rows=2, size=(120, 124))
    f.fin("side", root=[(.262, .020), (.272, -.066)], tip=[(.395, .072), (.445, .040), (.465, -.010), (.452, -.062), (.415, -.105), (.345, -.122)], kind=PECTORAL, cols=9, rows=2, out=(42, 26), size=(116, 100), bow=.012)
    f.fin("belly", root=[(.255, -.150), (.325, -.160)], tip=[(.315, -.262), (.36, -.285), (.405, -.262), (.405, -.200)], kind=PELVIC, cols=5, rows=2, out=(14, 10), size=(90, 74))

    def bars(p):
        white, ink = (.97, .96, .93), .0125
        p.shape([(.152, .24), (.206, .24), (.218, .14), (.226, .08), (.233, .02), (.234, -.05), (.226, -.11), (.216, -.24), (.168, -.24), (.172, -.12), (.176, -.06), (.169, .0), (.161, .06), (.152, .12)], white, ink)
        p.shape([(.432, .32), (.502, .32), (.498, .16), (.503, .08), (.512, .0), (.520, -.08), (.532, -.26), (.470, -.26), (.456, -.12), (.425, -.05), (.385, -.005), (.414, .05), (.436, .11)], white, ink)
        p.shape([(.742, .2), (.803, .2), (.812, .05), (.814, .0), (.812, -.05), (.803, -.2), (.742, -.2), (.752, -.05), (.757, .0), (.752, .05)], white, ink)

    def paint(p):
        if p.part == "body":
            body_tones(p, (.86, .27, .03), (.98, .43, .06), (1.0, .60, .20))
            p.scales(.034, .34, smooth(.17, .26, p.x), light=.13)
            p.hatch(smooth(.30, .10, p.up) * smooth(.12, .3, p.x), gap=.011, turn=75, strength=.35, colour=(.60, .16, .02))
            bars(p)
            p.gill([(.200, .070), (.226, .035), (.234, -.010), (.224, -.062), (.190, -.105)], wide=.0055, light=0, shade=.16)
            p.dots([(.062, .046)], .009, INK, flesh=False)
            p.stroke([(.030, .062), (.070, .098), (.130, .134)], .008, (1.0, .78, .45), thin=(0, 1, 0))
        else:
            p.fill((.97, .45, .07))
            p.fill((1.0, .60, .17), smooth(.35, .75, p.up))
            p.rays({"dorsal": 20, "anal": 12, "tail": 13, "side": 14, "belly": 6}[p.part], wide=.0032, strength=.62, colour=(.45, .10, .02))
            if p.part != "side":
                bars(p)
            p.root(wide=.018)
            p.rim(INK, .016)
    f.paint = paint
    return f


def lionfish():
    f = Fish("lionfish", long=0.34, end=0.85, belly=2.0, back=1.9, middle=0.46, rings=17, size=(1024, 512), body_high=212, bunch=1.45,
             top=[(0, -.012), (.012, .012), (.045, .038), (.085, .072), (.115, .092), (.14, .094), (.18, .116), (.25, .140), (.33, .149), (.45, .136), (.60, .098), (.72, .062), (.80, .045), (.85, .042)],
             low=[(0, -.030), (.012, -.050), (.045, -.078), (.10, -.106), (.18, -.130), (.30, -.138), (.45, -.119), (.60, -.080), (.72, -.050), (.80, -.040), (.85, -.038)],
             wide=[(0, .016), (.012, .030), (.045, .046), (.10, .064), (.16, .077), (.24, .079), (.36, .068), (.52, .045), (.68, .025), (.80, .012), (.85, .005)],
             moves=dict(sway=[.006, -.020, .055, 0.7], row=0.35, beat=0.6, flutter=1.5, shine=.15))
    f.eye(.112, .058, .0215, pupil=.50, colour=(.86, .72, .52), ring=(.30, .08, .05), slit=.92, bulge=.55)
    f.mouth(corner=(.082, -.050), tip=-.018, throat=.10, opens=46, lifts=10, lips=.0065, lip_colour=(.74, .34, .24))
    f.fin("spines", root=[(.180, .108), (.250, .132), (.340, .140), (.440, .130), (.530, .110), (.610, .088)],
          tip=[(.095, .280), (.200, .395), (.385, .440), (.585, .400), (.730, .315), (.800, .235)], kind=SPINE, rows=3, spines=13, ribbon=.17,
          notch=[.80] * 7 + [.76, .74, .70, .66, .62, .6], size=(520, 96))
    f.fin("back", root=[(.622, .086), (.70, .062), (.775, .044)], tip=[(.715, .205), (.80, .222), (.868, .185), (.888, .120), (.845, .060)], cols=9, rows=2, size=(150, 90))
    f.fin("anal", root=[(.590, -.080), (.68, -.056), (.765, -.040)], tip=[(.630, -.185), (.715, -.218), (.800, -.190), (.845, -.125), (.830, -.056)], cols=9, rows=2, size=(150, 90))
    f.fin("tail", root=[(.835, .040), (.84, 0), (.835, -.037)], tip=[(.945, .118), (.985, .078), (1.0, .028), (1.0, -.028), (.985, -.076), (.945, -.114)], kind=TAIL, cols=10, rows=2, size=(130, 116))
    f.fin("side", root=[(.198, .010), (.214, -.045), (.232, -.105)],
          tip=[(.790, .235), (.815, .100), (.780, -.040), (.700, -.160), (.600, -.252), (.485, -.315), (.370, -.340), (.265, -.325), (.180, -.285)],
          kind=PECTORAL, rows=3, spines=14, ribbon=.20, notch=[.70, .66, .62, .56, .50, .44, .38, .34, .30, .28, .26, .26, .26, .26], out=(58, 50), bow=.035, size=(500, 184))
    f.fin("belly", root=[(.225, -.122), (.300, -.134)], tip=[(.270, -.345), (.355, -.372), (.440, -.345), (.470, -.262)], kind=PELVIC, rows=2, spines=6, ribbon=.20, notch=.30, out=(24, 18), size=(170, 130))
    f.fin("horn", root=[(.098, .078), (.118, .082)], tip=[(.050, .176), (.088, .190)], kind=SPINE, both=True, cols=2, rows=2, out=(18, 24), size=(40, 72))
    f.fin("tab", root=[(.048, -.072), (.070, -.084)], tip=[(.040, -.118), (.062, -.128)], kind=SPINE, both=True, cols=1, rows=1, out=(30, 20), size=(28, 40))

    cream, red, dark = (.98, .89, .77), (.66, .20, .12), (.34, .075, .065)

    def bands(p, count, ribbon, pairs, tip):
        """Rays with bright and dark bands, and dark skin between them."""
        l = p.along * (count - 1)
        off = np.abs(l - np.round(l))
        gap = p.spread / (count - 1)
        ray = np.round(l)
        q = p.up * pairs + 0.25 * chance(ray, 0, 5) + 0.05 * noise(p.x, p.y, .05, 13)
        light = np.mod(q, 1) < 0.50
        on = p.soft((off - ribbon) * gap)
        c = np.where(light[..., None], np.array(cream) * [1, .90, .88], np.array(dark))
        c = np.where((p.up > 0.88)[..., None], np.array(tip), c)
        p.rgb = p.rgb * (1 - on[..., None]) + c * on[..., None]
        line = np.minimum(np.mod(q, 0.5), 0.5 - np.mod(q, 0.5)) / pairs * p.high
        p.fill(INK, p.soft(line - .0014) * on * (p.up < 0.90))
        p.fill(INK, p.soft(np.abs(off - ribbon) * gap - .0016))
        p.fill(INK, p.soft(off * gap - .0011) * .6 * (p.up < .95))

    def paint(p):
        if p.part == "body":
            slant = .85 * (1 - smooth(.10, .30, p.x))
            q = p.wx + p.wy * slant + .10 * (p.wy / .15) ** 2 * smooth(.22, .4, p.x) * .12
            p.fill(red)
            p.fill((.50, .13, .09), smooth(.73, .75, p.up + .05 * noise(p.x, p.y, .06, 11)))
            p.fill((.93, .68, .55), 1 - smooth(.13, .16, p.up + .04 * noise(p.x, p.y, .05, 12)))
            at, k = -.12, 0
            while at < .90:
                wide = .0098 if k % 2 == 0 else .0050
                p.fill(INK, p.soft(np.abs(q - at) - wide * .5 - .0022) * .85)
                p.fill(cream, p.soft(np.abs(q - at) - wide * .5 * (1 + .3 * noise(p.x, p.y, .05, k + 20))))
                if k % 2 == 1:
                    p.fill(dark, p.soft(np.abs(q - at - .012) - .0045) * .8)
                at += .0205 if k % 2 == 0 else .0265
                k += 1
            p.scales(.020, .16, smooth(.25, .35, p.x))
            # the mask: a dark band through the eye, white patches beside it
            p.shape([(.092, .11), (.128, .11), (.140, .058), (.146, .012), (.150, -.050), (.128, -.052), (.112, .008), (.094, .050)], dark, .004)
            p.gill([(.190, .062), (.216, .020), (.222, -.030), (.206, -.080), (.166, -.114)], wide=.0060)
            p.dots([(.30, .012), (.37, .016), (.44, .014), (.52, .012), (.60, .010)], .0085, (1, 1, 1), ink=.0025)
            p.hatch(smooth(.28, .08, p.up) * smooth(.2, .3, p.x), gap=.010, turn=70, strength=.45)
        elif p.part in ("side", "belly"):
            n = 14 if p.part == "side" else 6
            p.fill((.36, .085, .075))
            p.fill((.55, .16, .11), smooth(.28, .10, p.up))
            l = p.along * (n - 1)
            for i in range(5):   # pale spots on the skin between the rays
                d = np.hypot((np.mod(l, 1) - .5) * p.spread / (n - 1), (p.up - .16 - i * .15 - .05 * chance(np.floor(l), i)) * p.high) - .0085
                p.fill((.96, .80, .68), p.soft(d))
            bands(p, n, .20, 5.0 if n == 14 else 3.5, (.93, .45, .36))
            p.root(wide=.03, strength=.55)
        elif p.part == "spines":
            p.fill(dark)
            bands(p, 13, .17, 3.6, (.95, .50, .42))
        elif p.part in ("horn", "tab"):
            p.fill((.70, .30, .20))
            p.fill(dark, (np.mod(p.up * 3.4, 1) < .45) * 1.0)
            p.rim((.95, .75, .62), .010)
        else:   # clear fins with rows of dark spots
            p.fill((.95, .87, .74))
            p.fill((.86, .60, .46), smooth(.32, .10, p.up))
            n = 11
            p.rays(n, wide=.0030, strength=.55, colour=(.42, .16, .12), split=1.0, dark=.08)
            l = p.along * n
            ray = np.round(l)
            for i in range(6):
                d = np.hypot((l - ray) * p.spread / n, (p.up - .24 - i * .145 - .07 * np.mod(ray, 2)) * p.high) - .0066
                p.fill((.16, .035, .04), p.soft(d))
            p.root(wide=.02)
    f.paint = paint
    return f


def blue_tang():
    f = Fish("blue_tang", long=0.25, end=0.84, belly=1.85, back=1.8, middle=0.5, rings=17,
             top=[(0, -.030), (.008, -.012), (.03, .020), (.07, .068), (.12, .118), (.19, .165), (.29, .198), (.41, .206), (.54, .186), (.65, .137), (.74, .080), (.80, .050), (.84, .045)],
             low=[(0, -.044), (.008, -.058), (.03, -.082), (.08, -.120), (.15, -.158), (.25, -.190), (.37, -.202), (.50, -.190), (.62, -.146), (.72, -.086), (.79, -.050), (.84, -.044)],
             wide=[(0, .010), (.008, .018), (.03, .029), (.09, .046), (.18, .060), (.30, .064), (.44, .057), (.58, .040), (.70, .023), (.79, .012), (.84, .006)],
             moves=dict(sway=[.008, -.040, .110, 0.85], row=.85, beat=1.15, flutter=1.0, shine=.35))
    f.eye(.138, .062, .0205, pupil=.62, colour=(.30, .22, .14), ring=(.03, .05, .12), bulge=.40)
    f.mouth(corner=(.036, -.046), tip=-.036, throat=.06, opens=22, lifts=4, lips=.0050, lip_colour=(.16, .42, .86))
    f.fin("dorsal", root=[(.165, .142), (.29, .194), (.43, .202), (.58, .170), (.70, .106), (.785, .052)],
          tip=[(.185, .185), (.30, .252), (.45, .270), (.61, .245), (.75, .182), (.835, .098)], cols=16, rows=2, size=(270, 74))
    f.fin("anal", root=[(.395, -.198), (.52, -.182), (.66, -.120), (.785, -.050)], tip=[(.415, -.242), (.55, -.246), (.71, -.192), (.830, -.092)], cols=12, rows=2, size=(200, 66))
    f.fin("tail", root=[(.825, .045), (.83, 0), (.825, -.043)], tip=[(1.0, .152), (.965, .075), (.955, 0), (.965, -.072), (.995, -.146)], kind=TAIL, cols=12, rows=2, size=(120, 116), curl=[(0, -.05), (.5, 0), (1, .05)])
    f.fin("side", root=[(.232, .004), (.244, -.058)], tip=[(.420, .050), (.425, .010), (.395, -.040), (.345, -.082), (.290, -.098)], kind=PECTORAL, cols=8, rows=2, out=(40, 24), size=(112, 88), bow=.010)
    f.fin("belly", root=[(.235, -.184), (.285, -.194)], tip=[(.300, -.268), (.330, -.270), (.345, -.225)], kind=PELVIC, cols=4, rows=2, out=(10, 6), size=(72, 60))
    blue, deep, black, yellow = (.10, .30, .92), (.05, .16, .66), (.020, .020, .055), (1.0, .85, .10)

    def marks(p):
        # the painter's palette: black from the eye along the back to the tail, with a blue thumb hole in it
        p.shape([(.105, .058), (.150, .112), (.235, .152), (.36, .168), (.50, .152), (.62, .108), (.72, .058), (.80, .040), (.87, .040), (.87, -.040), (.79, -.044), (.69, -.062), (.58, -.080),
                 (.46, -.082), (.36, -.068), (.285, -.036), (.245, .012), (.195, .038), (.150, .040)], black, .0040, (.30, .62, 1.0))
        p.shape([(.300, .062), (.355, .102), (.45, .118), (.565, .098), (.640, .060), (.610, .020), (.52, -.008), (.42, -.018), (.335, .008)], blue, .0045, (.35, .66, 1.0))
        p.shape([(.768, .000), (.835, .028), (1.02, .105), (1.02, -.100), (.835, -.028)], yellow, .0050, flat=True)

    def paint(p):
        if p.part == "body":
            body_tones(p, deep, blue, (.24, .50, 1.0), high=.80, low=.26)
            p.scales(.020, .20, smooth(.17, .24, p.x), wide=.0011, light=.10)
            marks(p)
            p.hatch(smooth(.24, .05, p.up) * smooth(.12, .25, p.x), gap=.010, turn=70, strength=.45, colour=(.03, .08, .40))
            p.gill([(.192, .030), (.214, .002), (.218, -.040), (.200, -.085), (.165, -.118)], wide=.0046, light=.12)
            p.stroke([(.052, -.020), (.080, .020), (.104, .050)], .0030, (.45, .72, 1.0), thin=(0, 1, 0))
            p.dots([(.094, .046)], .006, INK, flesh=False)
            gloss(p, .88, .018, .35)
        elif p.part == "tail":
            fan(p, yellow, (1.0, .92, .30), 14, rays=(.62, .38, .02))
            marks(p)
            p.rays(14, wide=.0026, strength=.45, colour=(.50, .30, .02))
            p.fill(black, p.soft(np.abs(np.abs(p.along - .5) - .5) * p.spread - .018))
        elif p.part == "side":
            fan(p, blue, yellow, 13, rays=(.05, .10, .45), mid=.42)
            p.fill(black, p.soft(p.along * p.spread - .010))
        else:
            fan(p, blue, (.16, .40, 1.0), {"dorsal": 26, "anal": 18, "belly": 5}[p.part], rays=(.02, .05, .32), split=.7)
            marks(p)
            p.rim(black, .012)
            p.rim((.40, .70, 1.0), .0035)
    f.paint = paint
    return f


def butterflyfish():
    f = Fish("butterflyfish", long=0.21, end=0.845, belly=1.75, back=1.7, middle=0.5, rings=18, body_high=250, bunch=1.3,
             top=[(0, .000), (.02, .008), (.055, .022), (.090, .046), (.125, .085), (.18, .145), (.26, .200), (.36, .235), (.47, .240), (.59, .210), (.70, .140), (.78, .070), (.845, .050)],
             low=[(0, -.016), (.02, -.028), (.055, -.050), (.10, -.082), (.16, -.126), (.24, -.170), (.34, -.202), (.46, -.212), (.58, -.192), (.70, -.128), (.78, -.064), (.845, -.046)],
             wide=[(0, .008), (.02, .013), (.06, .022), (.11, .034), (.19, .048), (.30, .055), (.44, .049), (.58, .035), (.70, .020), (.78, .011), (.845, .006)],
             moves=dict(sway=[.010, -.045, .115, 0.8], row=.65, beat=1.2, flutter=1.0, shine=.25))
    f.eye(.124, .030, .0225, pupil=.62, colour=(.16, .12, .14), ring=(.02, .02, .03), bulge=.38)
    f.mouth(corner=(.026, -.013), tip=-.008, throat=.05, opens=20, lifts=5, lips=.0034, lip_colour=(.90, .86, .84))
    f.fin("dorsal", root=[(.205, .164), (.30, .218), (.42, .239), (.55, .222), (.67, .162), (.80, .058)],
          tip=[(.235, .222), (.33, .306), (.46, .356), (.60, .366), (.73, .345), (.845, .302), (.892, .255), (.888, .175), (.862, .090)], cols=20, rows=2, size=(260, 104))
    f.fin("thread", root=[(.800, .322), (.882, .266)], tip=[(1.075, .366), (1.080, .362)], cols=1, rows=6, size=(60, 14), curl=[(0, -.06), (1, -.02)])
    f.fin("anal", root=[(.500, -.208), (.61, -.180), (.71, -.120), (.80, -.052)], tip=[(.525, -.240), (.64, -.250), (.76, -.238), (.865, -.200), (.912, -.148), (.872, -.070)], cols=13, rows=2, size=(180, 76))
    f.fin("tail", root=[(.830, .050), (.835, 0), (.830, -.046)], tip=[(.988, .132), (.975, .064), (.972, 0), (.976, -.062), (.990, -.126)], kind=TAIL, cols=10, rows=2, size=(110, 104))
    f.fin("side", root=[(.236, -.030), (.250, -.086)], tip=[(.400, .000), (.408, -.045), (.375, -.095), (.325, -.125), (.285, -.128)], kind=PECTORAL, cols=7, rows=2, out=(40, 24), size=(100, 78), bow=.008)
    f.fin("belly", root=[(.255, -.172), (.310, -.190)], tip=[(.340, -.268), (.372, -.268), (.375, -.222)], kind=PELVIC, cols=4, rows=2, out=(10, 6), size=(72, 56))
    white, yellow, gold, dusk = (.96, .95, .93), (1.0, .82, .08), (.98, .66, .04), (.17, .14, .17)

    def marks(p):
        # yellow behind a line that runs from the back down to the tail, with a smoky shadow in front of it
        edge = p.wx - np.interp(p.wy, [-.27, -.20, -.10, .0, .10, .20, .30, .40], [.60, .72, .80, .775, .66, .575, .545, .53])
        p.fill((.55, .52, .50), smooth(-.12, -.01, edge) * smooth(-.06, .04, p.y) * .55)
        p.fill(yellow, p.soft(-edge))
        p.fill(gold, p.soft(-(edge - .11 - .02 * noise(p.x, p.y, .06, 18))))

    def paint(p):
        if p.part == "body":
            body_tones(p, (.88, .89, .92), white, (.99, .98, .96), high=.80, low=.25)
            marks(p)
            p.scales(.024, .16, smooth(.18, .24, p.x), wide=.0011)
            for i in range(6):   # first set: up and back from the cheek
                t = i / 5
                a, b = np.array([.190 + .110 * t, .118 - .125 * t]), np.array([.262 + .225 * t, .262 + .028 * t])
                p.stroke([a, (a + b) / 2 + [-.006, .004], b], .0105, dusk, thin=(.25, 1, .9))
            for i in range(7):   # second set: down and back, square to the first
                t = i / 6
                a, b = np.array([.462 - .140 * t, .172 - .155 * t]), np.array([.735 - .270 * t, -.040 - .125 * t])
                p.stroke([a, (a + b) / 2 + [.004, .010], b], .0100, dusk, thin=(.9, 1, .15))
            p.shape([(.150, .20), (.186, .20), (.176, .115), (.158, .050), (.162, -.005), (.182, -.070), (.196, -.20), (.108, -.20), (.110, -.070), (.100, .000), (.106, .050), (.132, .108)], INK, .0030)
            p.gill([(.205, .040), (.226, .008), (.230, -.036), (.214, -.085), (.182, -.122)], wide=.0040, light=0)
            p.stroke([(.030, .004), (.070, .012), (.098, .022)], .0030, (.60, .58, .62), thin=(0, 1, .4))
            p.dots([(.078, .018)], .005, INK, flesh=False)
            p.hatch(smooth(.20, .04, p.up) * smooth(.2, .3, p.x), gap=.010, turn=72, strength=.30, colour=(.40, .40, .50))
        elif p.part == "thread":
            p.fill(gold)
        else:
            count = {"dorsal": 30, "anal": 20, "tail": 14, "side": 12, "belly": 5}[p.part]
            if p.part in ("side", "belly"):
                fan(p, white, (.99, .97, .90), count, rays=(.45, .42, .46), strength=.45)
                return
            fan(p, white, white, count, rays=(.40, .36, .40), strength=.5)
            marks(p)
            p.rays(count, wide=.0026, strength=.5, colour=(.55, .32, .02))
            if p.part == "dorsal":
                p.shape([(.838 + .024 * np.cos(a), .268 + .020 * np.sin(a)) for a in np.linspace(0, 6.28, 8, endpoint=False)], INK, 0)
                p.rim(INK, .0050)
            elif p.part == "anal":
                p.fill(INK, p.soft(np.abs((1 - p.edge) * p.high - .012) - .0022))
            else:
                p.fill(INK, p.soft(np.abs((1 - p.edge) * p.high - .022) - .0045))
                p.rim((.90, .92, .88), .010)
            p.root(wide=.018, strength=.35)
    f.paint = paint
    return f


def moorish_idol():
    f = Fish("moorish_idol", long=0.24, end=0.835, belly=1.7, back=1.65, middle=0.5, rings=20, size=(1024, 512), body_high=264, bunch=1.15,
             top=[(0, -.084), (.02, -.077), (.055, -.069), (.095, -.053), (.130, -.020), (.158, .036), (.185, .098), (.225, .166), (.29, .230), (.37, .272), (.46, .280), (.56, .248), (.66, .180), (.75, .098), (.80, .052), (.835, .040)],
             low=[(0, -.100), (.02, -.109), (.055, -.117), (.10, -.134), (.14, -.168), (.18, -.216), (.24, -.274), (.33, -.322), (.43, -.334), (.53, -.310), (.63, -.248), (.72, -.164), (.79, -.094), (.835, -.070)],
             wide=[(0, .011), (.02, .017), (.07, .023), (.12, .034), (.18, .050), (.26, .061), (.38, .063), (.52, .051), (.66, .031), (.77, .014), (.835, .006)],
             moves=dict(sway=[.008, -.035, .095, 0.75], row=.75, beat=1.0, flutter=1.2, shine=.25))
    f.eye(.226, .062, .0215, pupil=.60, colour=(.36, .24, .12), ring=(.02, .02, .03), bulge=.38)
    f.mouth(corner=(.030, -.094), tip=-.090, throat=.05, opens=20, lifts=5, lips=.0045, lip_colour=(.08, .08, .10))
    f.fin("dorsal", root=[(.275, .216), (.37, .270), (.48, .276), (.60, .222), (.70, .144), (.80, .050)],
          tip=[(.310, .282), (.385, .342), (.50, .384), (.650, .392), (.672, .345), (.668, .250), (.745, .140), (.822, .062)], cols=20, rows=3, size=(330, 124), curl=[(0, 0), (.45, .02), (.7, .10), (1, 0)])
    f.fin("streamer", root=[(.470, .374), (.655, .352)], tip=[(1.545, .400), (1.550, .394)], cols=1, rows=12, size=(420, 26), curl=[(0, .055), (1, .020)])
    f.fin("anal", root=[(.420, -.330), (.53, -.306), (.64, -.236), (.73, -.150), (.80, -.084)], tip=[(.470, -.362), (.60, -.392), (.74, -.425), (.850, -.445), (.812, -.330), (.795, -.215), (.835, -.112)], cols=16, rows=3, size=(280, 116), curl=[(0, 0), (.5, -.04), (1, 0)])
    f.fin("tail", root=[(.822, .042), (.828, -.015), (.822, -.070)], tip=[(1.020, .128), (.962, .055), (.944, -.018), (.952, -.090), (1.000, -.172)], kind=TAIL, cols=12, rows=2, size=(180, 150), curl=[(0, -.05), (.5, 0), (1, .05)])
    f.fin("side", root=[(.335, -.060), (.345, -.118)], tip=[(.470, -.020), (.482, -.066), (.455, -.118), (.405, -.150), (.365, -.156)], kind=PECTORAL, cols=7, rows=2, out=(40, 24), size=(130, 100), bow=.008)
    f.fin("belly", root=[(.262, -.286), (.318, -.314)], tip=[(.350, -.402), (.382, -.402), (.385, -.352)], kind=PELVIC, cols=4, rows=2, out=(8, 5), size=(96, 80))
    white, cream, yellow = (.97, .96, .94), (.98, .93, .66), (1.0, .82, .10)

    def marks(p):
        p.fill(white)
        x, y = p.wx, p.wy
        lean = x - .06 * (y / .3) ** 2
        p.fill(cream, smooth(.40, .47, lean) * smooth(-.30, -.02, y))
        p.fill((.99, .90, .42), smooth(.45, .50, lean) * smooth(-.05, .12, y) * smooth(.40, .20, y))
        back = np.interp(y, [-.46, -.36, -.20, .0, .12, .30, .42], [.880, .828, .776, .762, .718, .624, .600])
        p.fill(yellow, p.soft(-(x - back - .008)) * 1.0)
        # the two black bands
        p.shape([(.262, .36), (.392, .40), (.358, .22), (.350, .06), (.362, -.030), (.402, -.070), (.446, -.20), (.470, -.42), (.200, -.42), (.196, -.20), (.192, -.09), (.186, .00), (.196, .09), (.226, .20)], INK, .0028)
        p.shape([(.530, .44), (.534, .30), (.592, .12), (.622, .0), (.646, -.20), (.660, -.36), (.655, -.50), (.900, -.50), (.828, -.36), (.776, -.20), (.762, .0), (.718, .12), (.624, .30), (.602, .44)], INK, .0028)
        p.stroke([(.612, .36), (.634, .30), (.728, .12), (.772, .0), (.786, -.20), (.838, -.36)], .0070, white, thin=(1, 1, 1))

    def paint(p):
        if p.part == "body":
            marks(p)
            p.scales(.022, .13, smooth(.20, .28, p.x), wide=.0010)
            p.stroke([(.350, -.085), (.348, -.17), (.318, -.25), (.268, -.305)], .0050, (.70, .84, 1.0), thin=(.2, 1, .3))
            p.stroke([(.205, .115), (.232, .178), (.292, .246)], .0040, (.75, .86, 1.0), thin=(0, 1, .3))
            p.stroke([(.206, .092), (.228, .098), (.250, .092)], .0055, white, thin=(.2, 1, .2))
            # the snout: white, an orange saddle with a black edge, a black chin
            p.shape([(.052, -.055), (.090, -.030), (.130, .005), (.138, -.040), (.110, -.070), (.070, -.084)], (1.0, .62, .10), .0065)
            p.shape([(-.02, -.094), (.040, -.097), (.062, -.112), (.050, -.150), (-.02, -.150)], INK, .002)
            p.gill([(.300, .000), (.322, -.050), (.318, -.120), (.290, -.180), (.252, -.224)], wide=.0036, light=.7, shade=0)
            p.hatch(smooth(.20, .04, p.up) * smooth(.42, .47, p.x), gap=.010, turn=74, strength=.28, colour=(.42, .40, .46))
        elif p.part == "streamer":
            p.fill(white)
            p.fill((.72, .78, .88), smooth(.62, .70, p.along))
        elif p.part == "tail":
            fan(p, INK, INK, 14, rays=(.25, .25, .32), strength=.7)
            p.fill(white, p.soft(p.x - .846))
            p.fill(white, p.soft((1 - p.edge) * p.high - .030 * np.abs(np.cos(np.pi * p.along)) ** .4 - .004))
            p.fill((.62, .78, .98), p.soft(np.abs((1 - p.edge) * p.high - .034 * np.abs(np.cos(np.pi * p.along)) ** .4 - .004) - .0025))
        elif p.part == "side":
            fan(p, INK, (.22, .20, .20), 12, rays=(.55, .52, .48), strength=.45)
        elif p.part == "belly":
            fan(p, INK, INK, 5, rays=(.3, .3, .36), strength=.6)
        else:
            marks(p)
            p.rays(24 if p.part == "dorsal" else 18, wide=.0026, strength=.35, colour=(.30, .26, .24))
            if p.part == "dorsal":
                p.fill(yellow, p.soft(-(p.along - .66) * p.spread) * smooth(.45, .6, p.up) * smooth(.36, .30, p.y))
                p.fill(white, p.soft((1 - p.edge) * p.high - .030) * p.soft((p.along - .52) * p.spread))
            else:
                p.fill((.80, .88, 1.0), p.soft((1 - p.edge) * p.high - .0055))
    f.paint = paint
    return f


def mandarinfish():
    f = Fish("mandarinfish", long=0.12, end=0.775, belly=2.3, back=2.1, middle=0.44, rings=17, size=(1024, 512), body_high=250, bunch=1.35,
             top=[(0, -.030), (.010, -.014), (.04, .010), (.075, .038), (.105, .064), (.135, .076), (.175, .076), (.24, .082), (.33, .089), (.44, .086), (.56, .073), (.66, .059), (.74, .051), (.775, .050)],
             low=[(0, -.046), (.010, -.059), (.05, -.081), (.11, -.099), (.20, -.108), (.32, -.104), (.45, -.090), (.58, -.070), (.68, -.055), (.775, -.048)],
             wide=[(0, .019), (.010, .034), (.05, .060), (.11, .084), (.18, .098), (.27, .096), (.40, .078), (.54, .054), (.66, .033), (.775, .012)],
             moves=dict(sway=[.010, -.040, .110, 0.8], row=1.0, beat=1.3, flutter=1.5, shine=.30))
    f.eye(.130, .050, .036, bulge=.52, up=.62, forward=.10, pupil=.46, colour=(.95, .22, .16), ring=(.08, .10, .45), sides=14)
    f.mouth(corner=(.040, -.044), tip=-.038, throat=.06, opens=20, lifts=5, lips=.0085, lip_colour=(.34, .76, .92))
    f.fin("flag", root=[(.295, .085), (.385, .086)], tip=[(.510, .262), (.465, .190), (.452, .140), (.425, .098)], rows=3, spines=4, notch=.18, size=(150, 120), kind=SPINE)
    f.fin("dorsal", root=[(.415, .085), (.55, .073), (.690, .054)], tip=[(.455, .205), (.545, .246), (.650, .242), (.750, .205), (.805, .135), (.770, .070)], cols=14, rows=2, size=(300, 128))
    f.fin("anal", root=[(.495, -.083), (.60, -.066), (.700, -.050)], tip=[(.535, -.168), (.630, -.190), (.730, -.172), (.790, -.115), (.760, -.062)], cols=10, rows=2, size=(210, 92))
    f.fin("tail", root=[(.758, .049), (.764, 0), (.758, -.047)], tip=[(.895, .136), (.962, .108), (.996, .050), (1.0, 0), (.996, -.050), (.962, -.107), (.895, -.134)], kind=TAIL, cols=12, rows=2, size=(220, 134))
    f.fin("side", root=[(.285, .006), (.300, -.060)], tip=[(.440, .092), (.492, .045), (.500, -.015), (.470, -.070), (.415, -.106), (.360, -.112)], kind=PECTORAL, cols=10, rows=2, out=(52, 36), size=(170, 124), bow=.012)
    f.fin("belly", root=[(.190, -.098), (.285, -.100)], tip=[(.115, -.190), (.170, -.268), (.260, -.305), (.355, -.285), (.420, -.215), (.405, -.140)], kind=PELVIC, cols=10, rows=2, out=(48, 34), size=(210, 128), bow=.010)
    orange, rust, teal, navy, gold = (.96, .42, .08), (.72, .26, .07), (.10, .66, .64), (.05, .08, .48), (1.0, .84, .14)

    def paint(p):
        if p.part == "body":
            p.fill(orange)
            p.fill(rust, smooth(.66, .69, p.up + .06 * noise(p.x, p.y, .05, 11)))
            p.fill((.99, .62, .22), 1 - smooth(.20, .24, p.up + .05 * noise(p.x, p.y, .05, 12)))
            bands = [[(.238, .12), (.222, .060), (.232, .018), (.268, .004), (.300, .026), (.296, .062)],
                     [(.345, .12), (.330, .072), (.348, .030), (.366, -.008), (.340, -.040), (.292, -.052), (.262, -.082), (.256, -.12)],
                     [(.425, .12), (.402, .074), (.408, .034), (.440, .010), (.480, .022), (.490, .056)],
                     [(.352, -.12), (.366, -.080), (.404, -.050), (.452, -.040), (.506, -.030), (.540, .004), (.548, .046), (.532, .10)],
                     [(.470, -.12), (.486, -.082), (.532, -.066), (.578, -.042), (.606, -.004), (.604, .038), (.590, .09)],
                     [(.570, -.10), (.604, -.074), (.642, -.044), (.664, -.004), (.660, .034), (.650, .08)],
                     [(.660, -.08), (.690, -.046), (.716, -.010), (.716, .030), (.706, .07)],
                     [(.728, -.07), (.752, -.030), (.764, .008), (.758, .06)]]
            places = [(.312, -.012, .020), (.432, -.078, .016), (.456, .088, .018), (.300, -.090, .018), (.630, .064, .013), (.560, -.012, .012), (.690, .052, .011), (.206, -.004, .013)]
            for q in bands:
                p.stroke(q, .0310, navy, thin=(.8, 1, .82, 1, .75))
            p.dots([(x, y, r * 1.35 + .008) for x, y, r in places], .01, navy, flesh=False)
            for q in bands:
                p.stroke(q, .0205, teal, thin=(.8, 1, .75, 1, .7))
            p.dots([(x, y, r * 1.25) for x, y, r in places], .01, teal, flesh=False)
            for q in bands:   # light along the middle of each
                p.stroke([(x - .0030, y + .0020) for x, y in q], .0065, (.36, .92, .82), thin=(.1, 1, .2, 1, .1))
            # the face: green, with blue lines and a gold spotted cheek
            face = p.wx - np.interp(p.wy, [-.12, -.06, .0, .05, .10], [.150, .165, .190, .175, .150])
            p.fill(navy, p.soft(face - .006))
            p.fill((.42, .70, .52), p.soft(face))
            p.fill((.70, .80, .48), p.soft(face) * smooth(-.030, -.036, p.y))
            p.shape([(.118, -.030), (.170, -.022), (.225, -.030), (.262, -.062), (.235, -.105), (.170, -.108), (.126, -.082)], (.07, .13, .62), .0040, navy)
            p.dots([(.142, -.045), (.166, -.038), (.192, -.044), (.216, -.050), (.150, -.066), (.176, -.060), (.202, -.066), (.228, -.074), (.162, -.086), (.190, -.086), (.214, -.092)], .0125, gold, flesh=False)
            p.stroke([(.010, -.026), (.050, -.012), (.090, -.004), (.130, .000), (.170, -.004)], .0080, (.08, .20, .85), thin=(.4, 1, .6))
            p.stroke([(.030, -.056), (.070, -.062), (.110, -.052)], .0060, (.08, .20, .85), thin=(.3, 1, .3))
            p.stroke([(.055, .012), (.075, .024), (.092, .036)], .0060, (.08, .20, .85))
            p.stroke([(.120, -.014), (.155, -.016), (.190, -.004), (.205, .022)], .0065, gold, thin=(.5, 1, .4))
            p.hatch(smooth(.16, .03, p.up), gap=.010, turn=75, strength=.35, colour=navy)
            gloss(p, .84, .02, .25)
        else:
            u, v = p.along, p.up
            if p.part == "tail":
                fan(p, orange, (.98, .52, .14), 12, rays=navy, wide=.0070, strength=.95, split=.62, mid=.5)
                p.dots([(.80, .03), (.80, -.03), (.815, 0)], .011, navy)
            elif p.part in ("dorsal", "anal"):
                fan(p, orange, gold if p.part == "dorsal" else orange, 9, rays=rust, wide=.0030, strength=.6, split=1.0)
                w = np.sin(v * p.high * 135 + 2.6 * noise(p.x, p.y, .055, 22) + u * 5)
                p.fill(navy, p.soft(-(w - .20) / 135) * (v < .80))
                p.fill(teal, p.soft(-(w - .62) / 135) * (v < .80) * (u < .5))
            elif p.part == "flag":
                fan(p, gold, orange, 3, rays=navy, wide=.0060, strength=1, split=1.0)
                w = np.sin(v * p.high * 170 + 1.5 * noise(p.x, p.y, .04, 23))
                p.fill(navy, p.soft(-(w - .30) / 170) * (u > .12))
            else:
                base = (.10, .34, .92) if p.part == "belly" else (.22, .56, .96)
                fan(p, base, base, 14, rays=(.04, .10, .52), wide=.0045, strength=.9)
                l = u * 14
                pale = (np.abs(l - np.floor(l) - .5) < .22) * smooth(.14, .20, v) * smooth(.80, .70, v)
                p.fill((.86, .92, .42) if p.part == "belly" else (.60, .88, 1.0), pale * .95)
                if p.part == "belly":
                    p.fill(navy, (np.mod(v * 5 + .5 * np.mod(np.floor(l), 2), 1) < .16) * pale)
            p.rim((.06, .14, .82), .020)
            p.rim((.16, .56, 1.0), .0045)
            p.root(wide=.02, strength=.4)
    f.paint = paint
    return f


# ---------------------------------------------------------------- big ones, for the pond

def barracuda():
    f = Fish("barracuda", long=1.20, end=0.875, belly=2.1, back=2.3, middle=0.5, rings=22, around=(5, 6), size=(1024, 512), body_high=236, bunch=1.25,
             top=[(0, -.001), (.008, .006), (.04, .0155), (.08, .026), (.12, .0365), (.16, .0445), (.22, .0510), (.30, .0570), (.42, .0600), (.55, .0550), (.68, .0435), (.78, .0310), (.84, .0265), (.875, .0265)],
             low=[(0, -.010), (.008, -.0175), (.04, -.0290), (.08, -.0395), (.14, -.0500), (.22, -.0585), (.32, -.0630), (.45, -.0610), (.58, -.0530), (.70, -.0395), (.80, -.0280), (.875, -.0255)],
             wide=[(0, .0050), (.008, .0105), (.04, .0190), (.10, .0290), (.16, .0365), (.25, .0430), (.38, .0460), (.52, .0425), (.66, .0325), (.78, .0180), (.84, .0090), (.875, .0045)],
             moves=dict(sway=[.006, -.040, .100, 0.95], row=0.12, beat=0.8, flutter=.6, shine=.55, silver=.7))
    f.eye(.148, .0215, .0140, pupil=.56, colour=(.93, .84, .46), ring=(.20, .20, .16), bulge=.34, sides=16, brow=.34)
    f.mouth(corner=(.122, -.0160), tip=.0005, throat=.10, opens=40, lifts=13, lips=.0026, lip_colour=(.62, .66, .64), inside=(.60, .16, .15), sag=.0015)
    f.teeth(12, .0135, True, .10, .97, lean=.15, sizes=[(.1, .55), (.4, .95), (.62, .75), (.80, 1.45), (.90, 1.55), (1, .9)], inset=1.0)
    f.teeth(11, .0120, False, .12, .96, lean=.10, sizes=[(.1, .6), (.5, .9), (.85, 1.0), (.96, 1.7)], inset=.80)
    f.fin("front", root=[(.402, .0570), (.478, .0555)], tip=[(.448, .1230), (.478, .1130), (.500, .0890), (.508, .0590)], rows=2, spines=5, notch=.22, size=(120, 84))
    f.fin("back", root=[(.655, .0440), (.735, .0350)], tip=[(.728, .1080), (.738, .0860), (.752, .0600), (.778, .0480)], cols=9, rows=2, size=(130, 84))
    f.fin("anal", root=[(.668, -.0410), (.742, -.0330)], tip=[(.742, -.0990), (.748, -.0790), (.760, -.0560), (.784, -.0440)], cols=9, rows=2, size=(130, 84))
    f.fin("tail", root=[(.862, .0265), (.868, 0), (.862, -.0255)], tip=[(1.0, .1080), (.965, .0560), (.936, .0290), (.944, .0110), (.930, 0), (.944, -.0110), (.936, -.0290), (.965, -.0560), (.998, -.1060)],
          kind=TAIL, cols=16, rows=3, size=(200, 170), curl=[(0, -.05), (.5, 0), (1, .05)])
    f.fin("side", root=[(.276, -.0040), (.281, -.0250)], tip=[(.366, .0010), (.362, -.0200), (.345, -.0370), (.318, -.0440)], kind=PECTORAL, cols=7, rows=2, out=(30, 20), size=(130, 84))
    f.fin("belly", root=[(.350, -.0590), (.378, -.0600)], tip=[(.392, -.1010), (.412, -.0940), (.418, -.0700)], kind=PELVIC, cols=5, rows=2, out=(20, 14), size=(100, 74))

    def paint(p):
        if p.part == "body":
            body_tones(p, (.30, .39, .41), (.66, .73, .74), (.94, .95, .92), high=.71, low=.33, wob=.035)
            p.scales(.0135, .30, smooth(.25, .30, p.x), wide=.0010, light=.20, dark=.10)
            for i in range(21):   # bars down the back, bent like a bracket
                at = .292 + i * .0268
                down = .0040 + .0100 * chance(i, 3)
                p.stroke([(at + .012, .075), (at + .002, .040), (at, .022), (at + .008, down)], .0125, (.17, .235, .25), thin=(1, 1, .7, .15), strength=.92)
            blots = [(.470, -.0300, .012), (.522, -.0130, .017), (.548, -.0340, .012), (.602, -.0190, .019), (.622, -.0360, .010), (.668, -.0080, .015), (.700, -.0230, .017), (.742, -.0090, .012), (.772, -.0180, .013), (.430, -.0140, .010)]
            for i, (x, y, r) in enumerate(blots):
                a = np.linspace(0, 2 * np.pi, 7, endpoint=False)
                p.shape([(x + r * .5 * np.cos(q) * (.75 + .6 * chance(i, k)), y + r * .5 * np.sin(q) * (.75 + .6 * chance(k, i))) for k, q in enumerate(a)], INK, 0)
            p.stroke([(.235, .0190), (.33, .0110), (.50, .0030), (.70, .0010), (.872, .0)], .0022, (.14, .19, .20), thin=(1, 1, 1), strength=.8)
            # the head: smooth, with long bony lines
            p.fill((.44, .52, .53), smooth(.0, .004, p.y - .0085 - .0) * smooth(.150, .06, p.x))
            p.stroke([(.010, .004), (.055, .0110), (.105, .0185), (.128, .0215)], .0030)
            p.stroke([(.128, -.0180), (.150, -.0170), (.176, -.0240), (.194, -.0400)], .0034, thin=(.3, 1, .2))
            p.stroke([(.180, .0330), (.205, .0120), (.206, -.0160), (.186, -.0420)], .0028, thin=(.2, 1, .2))
            p.stroke([(.030, -.0280), (.080, -.0400), (.135, -.0500)], .0022, thin=(.2, 1, .2), strength=.7)
            p.gill([(.236, .0360), (.262, .0200), (.271, -.0040), (.264, -.0310), (.232, -.0560)], wide=.0052)
            p.dots([(.100, .0265), (.108, .0280)], .0035, INK, flesh=False)
            p.hatch(smooth(.30, .06, p.up), gap=.0060, turn=64, strength=.42, colour=(.25, .32, .34))
            p.stroke([(.040, .0190), (.110, .0390), (.200, .0510)], .0030, (.86, .92, .90), thin=(0, 1, 0), strength=.8)
        else:
            tail = p.part == "tail"
            p.fill((.24, .29, .31))
            p.fill((.40, .46, .47), smooth(.45, .10, p.up))
            if p.part in ("side", "belly"):
                p.fill((.66, .72, .70))
            p.rays({"front": 5, "back": 10, "anal": 10, "tail": 18, "side": 11, "belly": 6}[p.part], wide=.0024, strength=.8, split=.5 if p.part != "front" else 1.0)
            if tail:   # white tips
                far = np.abs(p.y)
                p.fill((.92, .93, .90), smooth(.078, .082, far + .006 * noise(p.x, p.y, .02, 14)))
                p.rays(18, wide=.0018, strength=.5)
            elif p.part in ("back", "anal"):
                p.rim((.86, .88, .85), .010)
            p.root(wide=.012)
    f.paint = paint
    return f


def coral_trout():
    f = Fish("coral_trout", long=0.70, end=0.845, belly=2.1, back=2.0, middle=0.48, rings=19, around=(5, 6), size=(1024, 512), body_high=262, bunch=1.3,
             top=[(0, -.006), (.008, .010), (.03, .031), (.07, .056), (.12, .080), (.18, .101), (.25, .118), (.33, .128), (.44, .126), (.55, .110), (.66, .084), (.75, .062), (.81, .053), (.845, .052)],
             low=[(0, -.030), (.008, -.040), (.03, -.052), (.08, -.076), (.15, -.103), (.24, -.124), (.34, -.134), (.45, -.133), (.55, -.118), (.66, -.086), (.75, -.061), (.81, -.050), (.845, -.049)],
             wide=[(0, .014), (.008, .026), (.03, .042), (.08, .057), (.15, .068), (.25, .076), (.36, .076), (.50, .064), (.64, .043), (.75, .024), (.81, .014), (.845, .007)],
             moves=dict(sway=[.010, -.055, .125, 0.9], row=.45, beat=0.9, flutter=.9, shine=.35))
    f.eye(.142, .056, .0205, pupil=.50, colour=(.95, .58, .20), ring=(.12, .30, .80), bulge=.38, sides=14, up=.16)
    f.mouth(corner=(.118, -.034), tip=-.010, throat=.11, opens=38, lifts=10, lips=.0085, lip_colour=(.86, .28, .16), inside=(.66, .20, .16), sag=.004)
    f.teeth(9, .0100, True, .30, .97, lean=.25, sizes=[(.3, .45), (.7, .7), (.86, 1.6), (1, 1.1)], inset=.86)
    f.teeth(9, .0095, False, .30, .97, lean=.25, sizes=[(.3, .45), (.7, .7), (.90, 1.7), (1, 1.1)], inset=.80)
    f.fin("spines", root=[(.292, .120), (.38, .126), (.470, .121)], tip=[(.340, .182), (.400, .192), (.470, .184), (.515, .168)], rows=2, spines=8, notch=.30, size=(220, 76), kind=SPINE)
    f.fin("dorsal", root=[(.468, .121), (.57, .105), (.672, .080)], tip=[(.512, .166), (.565, .200), (.640, .205), (.715, .182), (.752, .135), (.735, .090)], cols=13, rows=2, size=(250, 92))
    f.fin("anal", root=[(.560, -.116), (.62, -.098), (.690, -.077)], tip=[(.600, -.176), (.655, -.198), (.715, -.188), (.752, -.142), (.735, -.090)], cols=9, rows=2, size=(170, 88))
    f.fin("tail", root=[(.825, .051), (.830, 0), (.825, -.049)], tip=[(.985, .130), (.998, .100), (.975, .045), (.968, 0), (.975, -.044), (.996, -.098), (.982, -.126)], kind=TAIL, cols=13, rows=2, size=(210, 176))
    f.fin("side", root=[(.268, .000), (.280, -.058)], tip=[(.420, .052), (.452, .015), (.455, -.032), (.430, -.076), (.370, -.108), (.320, -.112)], kind=PECTORAL, cols=9, rows=2, out=(40, 26), size=(170, 128), bow=.010)
    f.fin("belly", root=[(.262, -.122), (.322, -.130)], tip=[(.352, -.212), (.392, -.216), (.418, -.178), (.408, -.142)], kind=PELVIC, cols=6, rows=2, out=(16, 11), size=(130, 100))
    red, deep, pale, blue = (.93, .30, .16), (.70, .15, .10), (1.0, .62, .46), (.36, .78, 1.0)
    spots = scatter(330, 4, (.03, .84, -.20, .20), .0215)

    def paint(p):
        if p.part == "body":
            body_tones(p, deep, red, pale, high=.79, low=.20)
            p.tone(.90, smooth(.2, .5, noise(p.x, p.y, .10, 31)) * smooth(.25, .35, p.up))
            p.scales(.0125, .16, smooth(.24, .30, p.x), wide=.0008)
            keep = [(x, y, .0082 + .0036 * chance(i, 1) - .0030 * (x < .24)) for i, (x, y) in enumerate(spots) if np.hypot(x - .142, y - .045) > .045 and not (x < .13 and abs(y) < .05)]
            p.dots(keep, .010, blue, ink=.0022, ink_colour=(.16, .05, .16))
            p.dots([(x - .0008, y + .0012, .0036) for x, y, _ in keep], .003, (.86, .98, 1.0))
            for i in range(4):   # short blue dashes on the cheek
                p.stroke([(.150 + .030 * i, -.020 - .008 * i), (.166 + .030 * i, -.026 - .008 * i)], .0060, blue, thin=(.6, 1, .6))
            a = np.linspace(.2, 5.6, 26)
            p.stroke([(.142 + .0275 * np.cos(q), .056 + .0275 * np.sin(q)) for q in a], .0062, blue, thin=(.3, 1, 1, .3))
            p.gill([(.222, .076), (.258, .040), (.268, -.006), (.250, -.056), (.206, -.104)], wide=.0056)
            p.stroke([(.196, .040), (.212, .004), (.204, -.040), (.182, -.074)], .0032, thin=(.1, 1, .1), strength=.8)
            p.stroke([(.120, -.040), (.142, -.044), (.150, -.060)], .0040, thin=(.4, 1, .1))
            p.dots([(.070, .040), (.080, .046)], .0055, INK, flesh=False)
            p.hatch(smooth(.22, .05, p.up), gap=.0085, turn=66, strength=.40, colour=(.52, .12, .10))
            gloss(p, .86, .018, .28)
        elif p.part == "spines":
            fan(p, deep, red, 7, rays=INK, wide=.0040, strength=.8, split=1.0)
            p.dots([(x, y) for x, y in scatter(16, 8, (.30, .50, .135, .185), .018)], .0085, blue, flesh=False)
        else:
            count = {"dorsal": 14, "anal": 9, "tail": 16, "side": 14, "belly": 6}[p.part]
            if p.part == "side":
                fan(p, (.98, .52, .34), (1.0, .72, .52), count, rays=(.62, .16, .10), strength=.55)
                return
            fan(p, red, (.62, .12, .12) if p.part != "belly" else red, count, rays=(.32, .05, .06), wide=.0036)
            box = dict(dorsal=(.47, .75, .09, .20), anal=(.57, .75, -.20, -.09), tail=(.84, .99, -.12, .12), belly=(.27, .41, -.21, -.13))[p.part]
            p.dots([(x, y) for x, y in scatter(60, 9, box, .019)], .0088, blue, ink=.0018, ink_colour=(.16, .05, .16), flesh=False)
            if p.part == "tail":
                p.fill((.30, .07, .12), p.soft((1 - p.edge) * p.high - .016))
            p.rim((.62, .88, 1.0), .0060 if p.part == "tail" else .0045)
    f.paint = paint
    return f


def red_emperor():
    f = Fish("red_emperor", long=0.70, end=0.82, belly=1.95, back=1.75, middle=0.45, rings=19, around=(5, 6), size=(1024, 512), body_high=270, bunch=1.25,
             top=[(0, -.062), (.008, -.040), (.03, -.006), (.07, .044), (.12, .092), (.18, .140), (.25, .180), (.33, .200), (.42, .200), (.52, .180), (.62, .128), (.71, .058), (.77, .008), (.82, -.008)],
             low=[(0, -.082), (.008, -.096), (.03, -.114), (.08, -.140), (.15, -.164), (.23, -.182), (.32, -.190), (.44, -.184), (.55, -.170), (.64, -.146), (.72, -.117), (.78, -.104), (.82, -.101)],
             wide=[(0, .010), (.008, .020), (.03, .034), (.08, .050), (.15, .062), (.25, .071), (.36, .070), (.50, .057), (.62, .039), (.72, .022), (.78, .013), (.82, .007)],
             moves=dict(sway=[.010, -.050, .115, 0.85], row=.45, beat=0.95, flutter=1.0, shine=.40, silver=.10))
    f.eye(.134, .004, .0230, pupil=.52, colour=(.92, .36, .14), ring=(.25, .04, .04), bulge=.36, sides=14)
    f.mouth(corner=(.088, -.092), tip=-.070, throat=.09, opens=32, lifts=8, lips=.0085, lip_colour=(.90, .36, .22), inside=(.70, .26, .22), sag=.002)
    f.teeth(6, .0075, True, .35, .96, lean=.15, sizes=[(.3, .5), (.85, 1.4), (1, 1)], inset=.86)
    f.fin("spines", root=[(.252, .176), (.36, .200), (.480, .188), (.545, .168)], tip=[(.300, .232), (.375, .270), (.460, .262), (.530, .232), (.575, .206)], rows=2, spines=10, notch=.22, size=(240, 92), kind=SPINE)
    f.fin("dorsal", root=[(.535, .172), (.62, .126), (.705, .060)], tip=[(.570, .212), (.660, .226), (.755, .216), (.838, .172), (.800, .108), (.755, .058)], cols=13, rows=2, size=(220, 118), curl=[(0, 0), (.6, .05), (1, 0)])
    f.fin("anal", root=[(.560, -.166), (.630, -.146), (.710, -.119)], tip=[(.615, -.236), (.690, -.256), (.775, -.262), (.842, -.222), (.800, -.168), (.765, -.128)], cols=10, rows=2, size=(180, 110))
    f.fin("tail", root=[(.802, -.008), (.806, -.055), (.802, -.101)], tip=[(1.0, .082), (.950, .020), (.925, -.052), (.948, -.122), (.996, -.176)], kind=TAIL, cols=14, rows=2, size=(220, 180), curl=[(0, -.05), (.5, 0), (1, .05)])
    f.fin("side", root=[(.302, -.062), (.314, -.118)], tip=[(.545, -.012), (.552, -.045), (.505, -.095), (.435, -.132), (.375, -.146)], kind=PECTORAL, cols=9, rows=2, out=(38, 22), size=(200, 120), bow=.010)
    f.fin("belly", root=[(.305, -.182), (.366, -.190)], tip=[(.450, -.292), (.492, -.288), (.500, -.245), (.460, -.206)], kind=PELVIC, cols=6, rows=2, out=(16, 11), size=(150, 100))
    pink, rose, white, dark, mid = (.96, .64, .56), (.86, .36, .30), (1.0, .88, .82), (.42, .055, .075), (.60, .10, .10)

    def bands(p):
        line = .0030
        p.shape([(-.02, -.040), (-.02, .06), (.20, .30), (.292, .30), (.268, .190), (.238, .082), (.186, .010), (.112, -.056), (.060, -.082), (.020, -.074)], dark, line)
        p.shape([(.322, .32), (.334, .205), (.342, .104), (.328, -.018), (.306, -.110), (.268, -.220), (.560, -.300), (.600, -.200), (.560, -.160), (.488, -.120), (.446, -.032), (.452, .050), (.440, .170), (.470, .32)], dark, line)
        p.shape([(.545, .32), (.546, .160), (.556, .032), (.632, -.050), (.752, -.094), (.852, -.122), (1.02, -.186), (1.02, -.112), (.862, -.080), (.780, -.044), (.700, .000), (.645, .062), (.592, .150), (.632, .32)], dark, line)

    def paint(p):
        if p.part == "body":
            body_tones(p, rose, pink, white, high=.80, low=.24)
            bands(p)
            p.scales(.0205, .42, smooth(.24, .30, p.x), wide=.0013, light=.16, colour=(.35, .05, .07))
            in_band = p.rgb[..., 0] < .52
            p.dots([(i * .0205 + .010 * (j % 2), j * .0127 * .5, .0058) for i in range(12, 41) for j in range(-32, 34)], .0058, (.80, .24, .16), flesh=True) if False else None
            p.tone(1.25, in_band * smooth(.45, .55, p.up) * (noise(p.x, p.y, .03, 33) > .25))
            p.gill([(.218, .066), (.268, .026), (.286, -.034), (.276, -.096), (.236, -.160)], wide=.0060, light=.10)
            p.stroke([(.196, .010), (.222, -.034), (.218, -.086), (.190, -.128)], .0036, thin=(.1, 1, .1), strength=.8)
            p.stroke([(.086, -.098), (.108, -.100), (.116, -.114)], .0040, thin=(.4, 1, .1))
            p.stroke([(.262, .160), (.320, .150), (.45, .134), (.60, .080), (.74, -.018), (.82, -.050)], .0026, dark, thin=(1, 1, 1), strength=.6)
            p.dots([(.070, .008), (.080, .016)], .0060, INK, flesh=False)
            p.hatch(smooth(.22, .05, p.up), gap=.0085, turn=66, strength=.36, colour=mid)
            gloss(p, .86, .018, .24)
        elif p.part == "spines":
            fan(p, rose, pink, 9, rays=INK, wide=.0038, strength=.75, split=1.0)
            bands(p)
            p.rays(9, wide=.0030, strength=.5, colour=INK, split=1.0)
            p.rim(white, .0060)
        else:
            count = {"dorsal": 14, "anal": 10, "tail": 16, "side": 14, "belly": 6}[p.part]
            if p.part == "side":
                fan(p, rose, (1.0, .66, .58), count, rays=(.45, .07, .07), strength=.6)
                return
            fan(p, pink, (.97, .74, .68), count, rays=(.45, .07, .07), wide=.0034)
            if p.part == "belly":
                p.fill(dark)
                p.rays(count, wide=.003, strength=.7)
            elif p.part == "tail":
                bands(p)
                p.shape([(.90, .000), (.96, .030), (1.02, .12), (1.02, .02), (.955, -.018), (.920, -.025)], dark, .003)
            elif p.part == "dorsal":
                bands(p)
                p.fill(dark, p.soft((1 - p.edge) * p.high - .034) * smooth(.92, .84, p.along))
            else:
                p.fill(dark, p.soft((1 - p.edge) * p.high - .040 * smooth(1.0, .3, p.along) - .008))
            p.rays(count, wide=.0024, strength=.4)
            p.rim(white, .0085)
        if p.part not in ("body", "side"):
            p.root(wide=.018, strength=.4)
    f.paint = paint
    return f


def trevally():
    f = Fish("trevally", long=1.05, end=0.862, belly=2.15, back=1.95, middle=0.47, rings=21, around=(5, 6), size=(1024, 512), body_high=262, bunch=1.25,
             top=[(0, .000), (.006, .020), (.02, .048), (.045, .081), (.08, .112), (.13, .139), (.20, .158), (.29, .166), (.40, .162), (.50, .142), (.60, .104), (.69, .062), (.76, .034), (.81, .019), (.862, .0165)],
             low=[(0, -.026), (.006, -.038), (.03, -.056), (.08, -.084), (.15, -.111), (.24, -.133), (.34, -.142), (.46, -.140), (.55, -.122), (.64, -.084), (.72, -.047), (.78, -.025), (.82, -.0165), (.862, -.0155)],
             wide=[(0, .014), (.006, .024), (.03, .040), (.08, .058), (.15, .070), (.25, .078), (.37, .077), (.50, .063), (.62, .042), (.72, .024), (.79, .0125), (.83, .0085), (.862, .0050)],
             moves=dict(sway=[.004, -.045, .110, 0.75], row=.10, beat=1.0, flutter=.5, shine=.60, silver=.85))
    f.eye(.116, .036, .0190, pupil=.54, colour=(.92, .78, .42), ring=(.20, .16, .10), bulge=.34, sides=16, brow=.30)
    f.mouth(corner=(.108, -.050), tip=-.014, throat=.10, opens=40, lifts=9, lips=.0080, lip_colour=(.50, .54, .54), inside=(.62, .22, .20), sag=.003)
    f.teeth(8, .0068, True, .25, .97, lean=.12, sizes=[(.2, .6), (.8, 1.1), (1, 1.2)], inset=.88)
    f.teeth(8, .0068, False, .25, .97, lean=.12, sizes=[(.2, .6), (.8, 1.1), (1, 1.2)], inset=.82)
    f.fin("front", root=[(.330, .164), (.440, .155)], tip=[(.385, .218), (.415, .212), (.440, .192), (.462, .164)], rows=2, spines=6, notch=.26, size=(150, 72), kind=SPINE)
    f.fin("dorsal", root=[(.485, .146), (.56, .121), (.66, .075), (.74, .040), (.795, .022)], tip=[(.648, .262), (.655, .182), (.712, .110), (.770, .066), (.820, .036)], cols=14, rows=2, size=(260, 128), curl=[(0, -.06), (.3, .02), (1, 0)])
    f.fin("anal", root=[(.520, -.130), (.59, -.105), (.67, -.070), (.74, -.037), (.795, -.021)], tip=[(.665, -.246), (.668, -.170), (.715, -.104), (.770, -.062), (.820, -.035)], cols=13, rows=2, size=(240, 122), curl=[(0, .06), (.3, -.02), (1, 0)])
    f.fin("tail", root=[(.846, .0165), (.852, 0), (.846, -.0155)], tip=[(1.0, .190), (.972, .118), (.930, .048), (.900, 0), (.930, -.046), (.972, -.116), (.996, -.186)], kind=TAIL, cols=18, rows=3, size=(200, 214), curl=[(0, -.09), (.5, 0), (1, .09)])
    f.fin("side", root=[(.268, -.012), (.282, -.052)], tip=[(.545, -.078), (.490, -.076), (.420, -.080), (.360, -.088), (.318, -.086)], kind=PECTORAL, cols=9, rows=3, out=(24, 11), size=(240, 84), curl=[(0, .16), (.5, .10), (1, 0)])
    f.fin("belly", root=[(.262, -.134), (.312, -.140)], tip=[(.352, -.210), (.384, -.204), (.392, -.172), (.378, -.148)], kind=PELVIC, cols=5, rows=2, out=(14, 9), size=(110, 80))
    back, side, pale, dark = (.23, .29, .30), (.62, .70, .70), (.93, .95, .92), (.13, .16, .17)

    def paint(p):
        if p.part == "body":
            body_tones(p, back, side, pale, high=.76, low=.36, wob=.04)
            p.fill((.42, .50, .51), smooth(.60, .62, p.up + .03 * noise(p.x, p.y, .07, 35)) * smooth(.76, .74, p.up + .05 * noise(p.x, p.y, .07, 11)))
            p.scales(.0100, .14, smooth(.26, .32, p.x), wide=.0007, light=.14)
            dice = np.random.default_rng(11)
            fly = []
            for x, y in scatter(150, 12, (.24, .80, -.10, .16), .0135):
                if dice.uniform() < .85 * smooth(.20, .34, x) and y < np.interp(x, [.24, .5, .8], [.13, .12, .02]) and y > np.interp(x, [.24, .5, .8], [-.06, -.09, -.02]):
                    fly.append((x, y, .0034 + .0042 * dice.uniform()))
            p.dots(fly, .005, INK, flesh=False)
            # the line of bony plates down the last half of the side
            arch = lambda x: np.interp(x, [.27, .34, .42, .50, .56, .84], [.064, .078, .070, .034, .004, .000])
            on = np.abs(p.y - arch(p.x))
            p.fill((.20, .25, .26), p.soft(on - .0011) * (p.x > .27) * (p.x < .55))
            big = .0040 + .0100 * smooth(.56, .74, p.x) * smooth(.90, .82, p.x)
            plate = np.mod(p.x / .0110 + on / .030, 1)
            here = (p.x > .55)
            p.fill((.80, .85, .84), p.soft(on - big) * here)
            p.fill(INK, p.soft(np.abs(on - big) - .0009) * here)
            p.fill(INK, p.soft(on - big) * here * (np.abs(plate - .5) > .42))
            # the head: a plain bony mask
            p.fill((.38, .45, .46), p.soft(p.x - .232 + .10 * np.abs(p.y - .02)) * smooth(.40, .44, p.up) * smooth(.80, .76, p.up) * .8)
            p.gill([(.206, .100), (.248, .058), (.264, .000), (.250, -.056), (.206, -.108)], wide=.0056, light=.22)
            p.stroke([(.176, .060), (.200, .014), (.196, -.036), (.170, -.076)], .0032, thin=(.1, 1, .1), strength=.75)
            p.shape([(.066, -.022), (.104, -.030), (.132, -.040), (.132, -.066), (.112, -.070), (.080, -.052)], (.72, .77, .75), .0032)
            p.stroke([(.140, .056), (.160, .078), (.200, .098)], .0040, (.12, .15, .16), thin=(.2, 1, .1), strength=.7)
            p.shape([(.248, .044), (.262, .056), (.276, .042), (.268, .022), (.254, .024)], INK, 0)
            p.dots([(.056, .038), (.066, .044)], .0058, INK, flesh=False)
            p.hatch(smooth(.30, .06, p.up), gap=.0062, turn=66, strength=.38, colour=(.28, .35, .36))
            gloss(p, .90, .014, .35)
        else:
            count = {"front": 5, "dorsal": 18, "anal": 16, "tail": 20, "side": 14, "belly": 5}[p.part]
            if p.part == "side":
                fan(p, (.60, .62, .52), (.40, .44, .40), count, rays=dark, strength=.6)
            elif p.part == "belly":
                fan(p, pale, (.74, .78, .75), count, rays=dark, strength=.55)
            else:
                fan(p, (.34, .39, .39), dark, count, rays=(.05, .06, .07), wide=.0032, split=.55 if p.part != "front" else 1.0, mid=.55)
                if p.part == "anal":
                    p.fill((.86, .88, .84), p.soft((p.along - .11) * p.spread) * smooth(.55, .75, p.up))
                p.fill((.50, .56, .55), p.soft((p.along - .06) * p.spread) * smooth(.95, .2, p.up) * (p.part == "dorsal"))
            p.root(wide=.012)
    f.paint = paint
    return f


def mahi_mahi():
    f = Fish("mahi_mahi", long=1.20, end=0.845, belly=1.95, back=1.75, middle=0.46, rings=22, around=(5, 6), size=(1024, 512), body_high=236, bunch=1.4,
             top=[(0, -.034), (.0025, -.006), (.0065, .030), (.014, .064), (.028, .090), (.052, .106), (.090, .113), (.15, .113), (.24, .106), (.36, .092), (.48, .074), (.60, .053), (.70, .035), (.78, .0215), (.845, .0185)],
             low=[(0, -.052), (.004, -.062), (.015, -.071), (.045, -.084), (.09, -.095), (.15, -.099), (.24, -.096), (.36, -.084), (.48, -.068), (.60, -.049), (.70, -.033), (.78, -.0205), (.845, -.0175)],
             wide=[(0, .012), (.004, .019), (.015, .029), (.045, .041), (.09, .049), (.16, .054), (.26, .054), (.38, .047), (.52, .036), (.66, .023), (.77, .0115), (.81, .0080), (.845, .0045)],
             moves=dict(sway=[.010, -.060, .125, 1.05], row=.08, beat=1.25, flutter=1.0, shine=.55, silver=.55))
    f.eye(.092, -.018, .0155, pupil=.52, colour=(1.0, .86, .30), ring=(.10, .22, .34), bulge=.34, sides=16)
    f.mouth(corner=(.072, -.056), tip=-.041, throat=.08, opens=36, lifts=7, lips=.0050, lip_colour=(.84, .84, .36), inside=(.66, .26, .24), sag=.002)
    f.teeth(8, .0050, True, .25, .97, lean=.15, sizes=[(.2, .7), (1, 1.1)], inset=.90)
    f.teeth(8, .0050, False, .25, .97, lean=.15, sizes=[(.2, .7), (1, 1.1)], inset=.84)
    f.fin("dorsal", root=[(.058, .100), (.15, .112), (.28, .102), (.42, .083), (.56, .060), (.68, .038), (.790, .0205)],
          tip=[(.095, .172), (.185, .212), (.32, .192), (.465, .150), (.605, .108), (.725, .076), (.838, .050)], cols=26, rows=2, size=(560, 96), curl=[(0, .06), (.5, .02), (1, 0)])
    f.fin("anal", root=[(.465, -.070), (.56, -.056), (.68, -.036), (.790, -.0195)], tip=[(.525, -.128), (.600, -.092), (.715, -.066), (.838, -.046)], cols=16, rows=2, size=(300, 70), curl=[(0, -.04), (1, 0)])
    f.fin("tail", root=[(.826, .0185), (.832, 0), (.826, -.0175)], tip=[(1.0, .180), (.962, .104), (.916, .042), (.884, 0), (.916, -.040), (.960, -.102), (.992, -.174)], kind=TAIL, cols=18, rows=3, size=(210, 200), curl=[(0, -.10), (.5, 0), (1, .10)])
    f.fin("side", root=[(.196, -.012), (.206, -.048)], tip=[(.322, .034), (.322, .004), (.300, -.036), (.262, -.064), (.236, -.072)], kind=PECTORAL, cols=8, rows=2, out=(36, 24), size=(160, 100), curl=[(0, .07), (1, 0)])
    f.fin("belly", root=[(.196, -.094), (.236, -.097)], tip=[(.345, -.156), (.356, -.140), (.348, -.120), (.330, -.108)], kind=PELVIC, cols=5, rows=2, out=(10, 6), size=(150, 60))
    teal, green, gold, lemon, cobalt, violet = (.03, .40, .50), (.18, .68, .52), (.98, .82, .16), (1.0, .95, .60), (.06, .30, .86), (.13, .16, .60)

    def paint(p):
        if p.part == "body":
            w = .05 * noise(p.x, p.y, .08, 36) + .02 * noise(p.x, p.y, .025, 37)
            up = p.up + w
            p.fill(lemon)
            p.fill(gold, smooth(.250, .262, up))
            p.fill((.72, .82, .22), smooth(.545, .557, up))
            p.fill(green, smooth(.640, .652, up))
            p.fill(teal, smooth(.780, .792, up))
            p.scales(.0085, .10, smooth(.22, .28, p.x), wide=.0006, light=.10)
            # sky blue and black freckles, most of them on the gold
            for i, (x, y) in enumerate(scatter(230, 21, (.04, .80, -.085, .095), .0125)):
                lim = np.interp(x, [.0, .3, .8], [.10, .085, .02])
                if abs(y) < lim:
                    s = .0042 + .0050 * chance(i, 2)
                    p.dots([(x, y, s)], s, (.10, .52, .98) if chance(i, 5) < .72 else (.03, .10, .30), flesh=False)
            p.gill([(.150, .070), (.186, .036), (.196, -.014), (.184, -.060), (.146, -.092)], wide=.0050, light=.14)
            p.stroke([(.128, .036), (.148, .004), (.146, -.036), (.124, -.070)], .0028, thin=(.1, 1, .1), strength=.7)
            p.stroke([(.072, -.060), (.092, -.066), (.100, -.078)], .0032, thin=(.4, 1, .1))
            p.stroke([(.118, -.012), (.150, .004), (.190, .012)], .0042, (.08, .44, .92), thin=(.2, 1, .2))
            p.stroke([(.058, -.030), (.036, -.036), (.016, -.036)], .0036, (.08, .44, .92), thin=(.2, 1, .3))
            p.stroke([(.206, .054), (.26, .060), (.32, .044), (.38, .020), (.48, .006), (.84, .000)], .0022, (.05, .30, .34), thin=(1, 1, 1), strength=.7)
            p.dots([(.040, .006), (.047, .012)], .0046, INK, flesh=False)
            p.hatch(smooth(.24, .05, p.up), gap=.0062, turn=66, strength=.34, colour=(.62, .46, .06))
            gloss(p, .90, .016, .55)
        elif p.part == "dorsal":
            fan(p, cobalt, violet, 52, rays=(.02, .05, .25), wide=.0024, strength=.7, split=.9, mid=.60)
            for i in range(26):
                u = .02 + i * .038
                p.fill((.20, .72, 1.0), p.soft(np.abs((p.along - u) * p.spread - .010 * np.sin(p.up * 5)) - .0028) * smooth(.10, .25, p.up) * smooth(.70, .5, p.up) * (chance(i, 7) > .35))
            p.rim((.18, .66, 1.0), .0060)
            p.fill(teal, smooth(.012, 0, p.up * p.high))
        elif p.part == "tail":
            fan(p, (.80, .84, .20), gold, 20, rays=(.42, .40, .04), wide=.0030, mid=.4)
            p.rim((.16, .52, .62), .0055)
        elif p.part == "anal":
            fan(p, (.96, .90, .50), (.50, .80, .86), 28, rays=(.40, .42, .12), wide=.0022, strength=.55, mid=.62)
            p.rim((.12, .48, .90), .0038)
        elif p.part == "side":
            fan(p, (.30, .72, .74), (.70, .92, .82), 12, rays=(.05, .25, .32), strength=.6)
        else:
            fan(p, cobalt, (.05, .10, .36), 5, rays=(.02, .04, .16), wide=.003)
            p.rim((.30, .80, 1.0), .0035)
    f.paint = paint
    return f


def maori_wrasse():
    f = Fish("maori_wrasse", long=1.60, end=0.865, belly=2.1, back=1.95, middle=0.46, rings=22, around=(5, 7), size=(1024, 640), body_high=320, bunch=1.2,
             top=[(0, -.036), (.006, -.018), (.025, .004), (.050, .028), (.074, .062), (.098, .106), (.122, .148), (.155, .176), (.200, .186), (.255, .178), (.33, .175), (.45, .180), (.57, .162), (.68, .122), (.78, .078), (.84, .062), (.865, .061)],
             low=[(0, -.070), (.006, -.084), (.03, -.098), (.08, -.120), (.15, -.142), (.24, -.160), (.35, -.168), (.47, -.165), (.58, -.145), (.68, -.112), (.78, -.074), (.84, -.060), (.865, -.059)],
             wide=[(0, .016), (.006, .029), (.03, .045), (.08, .060), (.14, .073), (.22, .082), (.34, .083), (.48, .070), (.62, .049), (.74, .028), (.82, .015), (.865, .007)],
             moves=dict(sway=[.006, -.035, .095, 0.8], row=.80, beat=0.7, flutter=1.0, shine=.35))
    f.eye(.176, .036, .0170, pupil=.46, colour=(.98, .74, .20), ring=(.08, .24, .34), bulge=.42, sides=16, up=.05)
    f.mouth(corner=(.098, -.072), tip=-.052, throat=.09, opens=30, lifts=7, lips=.0175, lip_colour=(.24, .66, .80), inside=(.50, .20, .22), sag=.002)
    f.teeth(3, .0130, True, .84, 1.0, lean=-.20, sizes=[(.8, .8), (1, 1.2)], inset=.80, wide=.5)
    f.teeth(3, .0130, False, .84, 1.0, lean=-.20, sizes=[(.8, .8), (1, 1.2)], inset=.76, wide=.5)
    f.fin("dorsal", root=[(.262, .177), (.38, .177), (.52, .171), (.66, .130), (.785, .076)],
          tip=[(.292, .210), (.40, .226), (.545, .226), (.68, .204), (.800, .190), (.905, .186), (.852, .118), (.822, .080)], cols=20, rows=2, size=(430, 92), curl=[(0, 0), (.8, .05), (1, 0)])
    f.fin("anal", root=[(.530, -.156), (.64, -.126), (.74, -.090), (.790, -.071)], tip=[(.565, -.196), (.690, -.200), (.800, -.212), (.905, -.208), (.858, -.130), (.822, -.078)], cols=14, rows=2, size=(300, 92), curl=[(0, 0), (.7, -.05), (1, 0)])
    f.fin("tail", root=[(.846, .061), (.852, 0), (.846, -.059)], tip=[(.930, .114), (.974, .090), (.995, .046), (1.0, 0), (.995, -.044), (.974, -.088), (.930, -.112)], kind=TAIL, cols=14, rows=2, size=(200, 180))
    f.fin("side", root=[(.318, -.010), (.330, -.072)], tip=[(.452, .072), (.500, .028), (.504, -.026), (.478, -.078), (.428, -.118), (.374, -.130)], kind=PECTORAL, cols=10, rows=2, out=(42, 28), size=(210, 150), bow=.012)
    f.fin("belly", root=[(.330, -.164), (.388, -.168)], tip=[(.505, -.232), (.482, -.216), (.462, -.198), (.440, -.182)], kind=PELVIC, cols=5, rows=2, out=(12, 8), size=(150, 80))
    green, deep, pale, aqua, face, line = (.36, .66, .52), (.12, .36, .36), (.72, .88, .66), (.46, .84, .74), (.20, .62, .72), (.05, .19, .27)
    scrawl = maze(256, 14, seed=12)
    swirl = maze(256, 14, seed=4, stretch=(.75, 1.25))

    def paint(p):
        if p.part == "body":
            body_tones(p, (.20, .50, .46), green, pale, high=.78, low=.20, wob=.05)
            # every scale: pale edge, dark upright bar. The bars grow into diamonds towards the tail
            size, tall = .0345, 1.02
            b = p.round / (size * .62 * tall)
            row = np.floor(b)
            q = 2 * (b - row) - 1
            a = p.wx / size + .5 * np.mod(row, 2) - .40 * (1 - q * q)
            i = np.floor(a)
            t = a - i
            onto = smooth(.315, .350, p.x + .10 * np.abs(p.y + .01) - .012 * noise(p.x, p.y, .03, 41))
            p.fill(pale, onto * p.soft((.80 - t) * size) * p.soft((t - .985) * size) * .85)
            p.fill(deep, onto * p.soft((np.abs(t - .50) - (.10 + .16 * smooth(.40, .80, p.x)) * (1.05 - .55 * np.abs(q)) * (.7 + .6 * chance(i, row, 6))) * size))
            p.fill(line, onto * p.soft((np.minimum(t, 1 - t) - .045) * size) * .85)
            p.fill(line, onto * p.soft((np.abs(t - .26) - .030) * size) * .55 * smooth(.62, .48, p.x))
            # the face and its scribbles
            on = 1 - smooth(.300, .335, p.x + .10 * np.abs(p.y + .01) - .012 * noise(p.x, p.y, .03, 41))
            p.fill(face, on)
            p.fill((.12, .46, .62), on * smooth(.62, .64, p.up + .05 * noise(p.x, p.y, .06, 42)))
            p.fill((.40, .80, .80), on * smooth(.30, .28, p.up + .05 * noise(p.x, p.y, .06, 43)))
            m = tile(scrawl, p.wx / .20, p.round / .20)
            p.fill(line, on * smooth(.14, .34, m) * smooth(.045, .085, p.x) * smooth(.92, .80, p.up) * .85)
            m = tile(swirl, p.wx / .16, p.round / .16)
            p.fill((.62, .94, .92), on * smooth(.25, .45, m) * smooth(.80, .90, p.up) * .8)
            # two dark lines run back from the eye, two run down to the lip
            for q in ([(.190, .044), (.226, .062), (.262, .070), (.300, .082)], [(.190, .028), (.228, .036), (.266, .034), (.304, .042)]):
                p.stroke(q, .0125, (.60, .92, .90), thin=(.8, 1, .3))
                p.stroke(q, .0078, line, thin=(.7, 1, .2))
            for q in ([(.160, .036), (.120, .012), (.070, -.018)], [(.162, .024), (.128, -.006), (.082, -.036)]):
                p.stroke(q, .0110, (.60, .92, .90), thin=(.6, 1, .3))
                p.stroke(q, .0064, line, thin=(.6, 1, .2))
            p.gill([(.262, .118), (.308, .072), (.326, .010), (.314, -.060), (.262, -.134)], wide=.0058, light=.10)
            p.dots([(.110, .062), (.118, .070)], .0050, INK, flesh=False)
            p.hatch(smooth(.20, .04, p.up), gap=.0070, turn=66, strength=.36, colour=(.12, .34, .30))
            gloss(p, .91, .014, .30)
        else:
            count = {"dorsal": 28, "anal": 18, "tail": 16, "side": 15, "belly": 5}[p.part]
            if p.part == "side":
                fan(p, (.30, .62, .60), (.62, .86, .66), count, rays=line, strength=.55)
                return
            fan(p, (.28, .58, .50), (.18, .44, .46), count, rays=line, wide=.0030, strength=.6)
            if p.part != "belly":   # fine wavy lines across the rays
                w = np.sin(p.up * p.high * 330 + 1.6 * noise(p.x, p.y, .030, 44) + p.along * 8)
                p.fill((.70, .92, .62), p.soft(-(w - .45) / 330) * .9)
                p.fill(line, p.soft(-(-w - .70) / 330) * .7)
                p.rays(count, wide=.0020, strength=.5, colour=line)
            p.rim((.90, .92, .34), .0105 if p.part == "tail" else .0050)
            p.root(wide=.014)
    f.paint = paint
    return f


ALL = [clownfish, blue_tang, butterflyfish, moorish_idol, lionfish, mandarinfish, coral_trout, red_emperor, trevally, barracuda, mahi_mahi, maori_wrasse]


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    picture = sys.argv[sys.argv.index("--look") + 1] if "--look" in sys.argv else None
    names = [a for a in args[1:] if a != picture]
    made = []
    for make in ALL:
        if not names or make.__name__ in names:
            fish = make()
            made.append((fish, save(fish, args[0])))
    if picture:
        look(made, picture)
