"""Who lives in Container Town, and what makes each of them easy to tell from the others. See make_folk.py for how it is put together.

build: tall, wide, belly and so on, 1 is like the body they start from.   face: how far the nose, chin and cheeks are out, in metres.
mark: how lined a face is, 0 to 1, and from 1 to 2 how freckled."""
import numpy as np
from make_folk import Somebody, SKIN, WEAR, GEAR, CLOTH, WOOD, STRANDS, STRAW, A, smooth

PEOPLE = {}
PLAID, STRIPES, FLOWERS, KNIT, PATCHES, BANDS = 0.0, 1.0, 2.0, 3.0, 4.0, 5.0 # what is on plain cloth
STEEL, BRASS, OAK, INK = "8d949c", "c99a3c", "a8764a", "2a2a30"


def person(who, body, build=None, face=None, **look):
    def made(dress):
        def one():
            s = Somebody(body, dict(skin="d9a07c", hair="3a2a20", mark=0.0) | look)
            s.take("SkinHead", mark=s.look["mark"], kind=SKIN)
            dress(s)
            return s.finish(build or {}, face or {})
        one.body = body
        one.more = {"tall": round((build or {}).get("tall", 1.0) * (1.68 if body == "a" else 1.64), 2)}
        PEOPLE[who] = one
        return one
    return made


# ------------------------------------------------------------------ what most of them wear

def arms(s, bare=True):
    for q in "RL":
        if bare:
            s.take("SkinArm" + q, kind=SKIN)
        s.take("SkinFore" + q, kind=SKIN)
    hands(s)


def hands(s):
    for q in "RL":
        s.take("SkinFingers" + q, kind=SKIN)
        s.take("SkinPalm" + q, kind=SKIN)


def shirt(s, colour, buttons="e8e0cc"): # checked, with pockets
    s.take("work_shirt", colour, buttons)
    for q in "RL":
        s.take("work_shirt_" + q, colour, buttons)
        s.take("SkinFore" + q, kind=SKIN)
    hands(s)


def tee(s, colour, pattern=0.0): # the same without its picture
    s.take("work_shirt", colour, plain=True, pattern=pattern)
    for q in "RL":
        s.take("work_shirt_" + q, colour, plain=True, pattern=pattern)
        s.take("SkinFore" + q, kind=SKIN)
    hands(s)


def jumper(s, colour, pattern=KNIT, out=0.010, long=True): # down to the wrists
    s.take("work_shirt", colour, plain=True, pattern=pattern, out=0.002)
    for q in "RL":
        s.take("shark_suit_" + q, colour, plain=True, pattern=pattern, out=out)
    hands(s)


def vest(s, colour, pattern=0.0):
    s.take("SkinTorso", kind=SKIN)
    s.take("singlet", colour, plain=pattern > 0, pattern=pattern)
    arms(s)


def waistcoat(s, colour, pattern=0.0):
    s.take("work_shirt", colour, plain=True, out=0.010, pattern=pattern, where=lambda p: (np.abs(p[:, 0]) < 0.155) & (p[:, 1] < 1.365) & ((np.abs(p[:, 0]) > 0.010) | (p[:, 2] > 0) | (p[:, 1] < 1.20)))


def trousers(s, colour, belt="6b4a30", feet="boots", boot="4a3a30"):
    s.take("legs_top", colour, belt)
    for q in "RL":
        s.take("work_trousers_" + q, colour, belt)
    shoes(s, feet, boot)


def shorts(s, colour, belt="6b4a30", feet="", boot="4a3a30"):
    s.take("legs_top", colour, belt)
    for q in "RL":
        s.take("shorts_" + q, colour, belt)
        s.take("SkinThigh" + q, kind=SKIN)
        s.take("SkinShin" + q, kind=SKIN)
    shoes(s, feet, boot)


def bare_legs(s, feet="boots", boot="4a3a30"): # under a skirt
    for q in "RL":
        s.take("SkinShin" + q, kind=SKIN)
    shoes(s, feet, boot)


def shoes(s, feet, boot):
    for q in "RL":
        if feet == "boots":
            s.take("boots_" + q, boot, boot)
        else:
            s.take("SkinFoot" + q, kind=SKIN)


def hair(s, full=True, low=True, tail=False, colour=None, grow=None):
    c = colour or s.look["hair"]
    if full:
        s.take("Hair", c, grow=grow)
    if low:
        s.take("HairLow", c, grow=grow)
    if tail:
        s.take("Tail", c)


def curls(s, colour, size=0.034, rows=((0.115, 0.055, 9), (0.085, 0.105, 7), (0.02, 0.135, 3)), low=True):
    """A head of round curls."""
    e = s.eye
    luck = np.random.default_rng(len(colour) + int(colour, 16) % 97)
    for r, y, n in rows:
        for i in range(n):
            a = np.pi * (0.32 + 1.36 * i / max(n - 1, 1)) + luck.uniform(-0.12, 0.12)
            at = A([np.sin(a) * r * 0.84, e[1] + y - 0.02 + luck.uniform(-0.008, 0.008), -0.045 - np.cos(a) * r * 0.92])
            s.ball(at, size * luck.uniform(0.85, 1.2), colour, many=7, b="Head", kind=WEAR, uv=STRANDS)
    if low:
        for i in range(7):
            a = np.pi * (0.50 + 1.0 * i / 6)
            s.ball(A([np.sin(a) * 0.092, e[1] - 0.045 + luck.uniform(-0.01, 0.01), -0.04 - np.cos(a) * 0.098]), size * 1.05, colour, many=7, b="Head", kind=WEAR, uv=STRANDS)


def bun(s, colour, at=(0, 0.035, 0.085), r=0.042):
    s.ball(A([0, s.eye[1], 0]) + A(at), (r, r * 0.92, r * 0.85), colour, many=10, b="Head", kind=WEAR, uv=STRANDS)


def beard(s, colour=None, grow=1.0):
    s.take("Beard", colour or s.look["hair"], grow=(grow, grow, grow))


def moustache(s, colour, wide=0.036, thick=0.011):
    e = s.eye
    for q in (1, -1):
        s.tube([A([q * 0.002, e[1] - 0.062, -0.160]), A([q * wide * 0.55, e[1] - 0.066, -0.156]), A([q * wide, e[1] - 0.082, -0.138])], [thick, thick * 0.95, thick * 0.25], colour, sides=6, b="Head", kind=WEAR, uv=STRANDS, face=True)


def beanie(s, colour, high=0.0, fold=True, pattern=KNIT):
    e = s.eye
    rows = []
    for k, (r, y) in enumerate(((1.0, 0.035), (1.03, 0.07), (0.98, 0.105), (0.78, 0.140 + high * 0.6), (0.42, 0.158 + high), (0.05, 0.164 + high))):
        a = np.linspace(0, 2 * np.pi, 18, endpoint=False)
        rows.append(np.stack([np.sin(a) * 0.095 * r, np.full(18, e[1] + y - 0.018 + 0.0) + 0.02 * (np.cos(a) * -1 + 1) * -0.6 + 0.012, -0.045 - np.cos(a) * 0.112 * r], 1))
    s.grid(rows, colour, closed=True, b="Head", pattern=pattern)
    if fold:
        s.ring((0, e[1] + 0.022, -0.045), 0.098, 0.114, (0.008, 0.018), A(_rgb(colour)) * 0.86, tilt=0.16, b="Head", pattern=pattern)


def _rgb(h):
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] if isinstance(h, str) else h


def headscarf(s, colour, pattern=FLOWERS, knot=True):
    """Tied at the back of the neck, over all the hair."""
    e = s.eye
    rows = []
    for r, y, back in ((1.0, -0.075, 0.9), (1.05, -0.03, 0.75), (1.06, 0.015, 0.45), (1.04, 0.055, 0.2), (0.97, 0.095, 0.0), (0.76, 0.130, 0.0), (0.42, 0.150, 0.0), (0.04, 0.156, 0.0)):
        n = 22
        open_ = back * 1.55 # how much of the front stays open for the face
        a = np.linspace(open_, 2 * np.pi - open_, n)
        rows.append(np.stack([np.sin(a) * 0.097 * r, np.full(n, e[1] + y + 0.012) + 0.012 * (1 - np.abs(np.linspace(-1, 1, n))) * -1, -0.045 - np.cos(a) * 0.118 * r], 1))
    s.grid(rows, colour, b="Head", pattern=pattern)
    if knot:
        s.ball((0, e[1] - 0.062, 0.076), (0.022, 0.018, 0.016), colour, many=8, b="Head", pattern=pattern)
        for q in (1, -1):
            s.tube([A([0, e[1] - 0.065, 0.078]), A([q * 0.03, e[1] - 0.10, 0.092]), A([q * 0.045, e[1] - 0.155, 0.086])], [0.010, 0.024, 0.014], colour, sides=6, flat=0.25, side=(1, 0, 0), b="Head", pattern=pattern)


def glasses(s, colour=INK, on=True):
    e = s.eye
    if on:
        for q in (1, -1):
            s.ring((q * 0.031, e[1] - 0.002, -0.166), 0.0195, 0.0165, 0.0022, colour, turn=s.about(np.pi / 2), many=14, sides=4, b="Head")
            s.tube([(q * 0.050, e[1] + 0.002, -0.164), (q * 0.088, e[1] + 0.004, -0.05), (q * 0.093, e[1] - 0.012, -0.022)], 0.0020, colour, sides=4, b="Head")
        s.tube([(-0.013, e[1] + 0.002, -0.171), (0, e[1] + 0.006, -0.174), (0.013, e[1] + 0.002, -0.171)], 0.0022, colour, sides=4, b="Head")
    else: # on a string, on the chest
        y = s.J("Chest")[1] + 0.045
        for q in (1, -1):
            c = s.front(q * 0.024, y, 0.022)
            s.ring(c, 0.021, 0.018, 0.0026, colour, turn=s.about(np.pi / 2 - 0.25), many=14, sides=4, b="Chest")
            top = A([q * 0.075, s.J("Neck")[1] + 0.012, -0.005])
            s.tube([c + A([q * 0.02, 0.004, 0]), s.front(q * 0.062, y + 0.10, 0.014), s.front(q * 0.075, y + 0.17, 0.012), top], 0.0016, "d9c37a", sides=4, b="Chest")
        s.tube([s.front(-0.006, y, 0.024), s.front(0.006, y, 0.024)], 0.0024, colour, sides=4, b="Chest")


def goggles(s, frame="4a3526", glass="3c6a70", up=0.062):
    e = s.eye
    s.ring((0, e[1] + up - 0.004, -0.043), 0.1005, 0.119, (0.0035, 0.011), "3a2f28", tilt=0.10, b="Head")
    for q in (1, -1):
        way = (q * 0.24, 0.20, -1)
        s.disc((q * 0.034, e[1] + up, -0.160), 0.027, frame, way, thick=0.030, many=14, b="Head")
        s.disc((q * 0.0385, e[1] + up + 0.0035, -0.1765), 0.0215, glass, way, thick=0.006, many=14, b="Head", kind=GEAR, uv=(0.03, 0.935, 0.06, 0.035))


def scarf(s, colour, pattern=STRIPES, end=0.30, fat=0.026):
    y = s.J("Neck")[1] + 0.012
    s.ring((0, y, -0.002), 0.076, 0.082, (fat, fat * 0.95), colour, tilt=0.22, many=18, sides=8, b="Neck", pattern=pattern)
    s.ring((0, y + 0.022, -0.004), 0.071, 0.078, (fat * 0.9, fat * 0.8), colour, tilt=0.10, many=18, sides=8, b="Neck", pattern=pattern)
    rows = []
    for k in np.linspace(0, 1, 7):
        yy = y - 0.01 - end * k
        c = s.front(0.055, yy, 0.020) if yy > s.J("Hips")[1] else A([0.055, yy, s.front(0.055, s.J("Hips")[1])[2] - 0.012])
        rows.append([c + A([-0.034 - 0.006 * k, 0, 0.004]), c + A([0, 0, -0.012]), c + A([0.034 + 0.006 * k, 0, 0.004])])
    p = A(rows).reshape(-1, 3)
    b, w = s.cling(p)
    s.grid(rows, colour, b=b, w=w, pattern=pattern)


def apron(s, colour, pattern=0.0, bottom=None, bib=True, wide=2.0, flare=0.045, full=1.0):
    """A bib and a skirt that only goes round the front, tied behind."""
    waist = s.J("Hips")[1] + 0.06
    if bib:
        s.sheet_on_front(-0.115, 0.115, waist - 0.01, s.J("Chest")[1] + 0.125, colour, out=0.016, narrow=0.035, pattern=pattern)
        for q in (1, -1):
            top = s.J("Neck")[1]
            s.tube([s.front(q * 0.078, s.J("Chest")[1] + 0.12, 0.014), s.front(q * 0.088, top - 0.045, 0.010), A([q * 0.080, top + 0.010, 0.002]), A([q * 0.035, top + 0.006, 0.062])], 0.007, colour, sides=5, flat=0.4, b="Chest")
    s.skirt(waist + 0.01, bottom or s.J("ShinR")[1] - 0.02, colour, only_front=wide, out=0.018, flare=flare, wide=full, rings=7, many=15, pattern=pattern)
    belt(s, waist, A(_rgb(colour)) * 0.8, 0.016)


def belt(s, y, colour, high=0.018, out=0.018):
    r = s.girth(y) + out
    s.ring((0, y, 0.0), r[0], r[1], (0.005, high), colour, many=24, b="Spine" if y > s.J("Spine")[1] - 0.02 else "Hips")


def buttons(s, xs, ys, colour=BRASS, r=0.010, out=0.020):
    for x in xs:
        for y in ys:
            s.disc(s.front(x, y, out), r, colour, thick=0.008, many=8, b="Chest" if y > s.J("Spine")[1] + 0.05 else "Hips")


def coat(s, colour, bottom, pattern=0.0, collar=True, wide=1.03, sleeve=0.014):
    """Down to somewhere about the knees and open a little below the waist."""
    jumper(s, colour, pattern, out=sleeve)
    s.skirt(s.J("Spine")[1] + 0.03, bottom, colour, wide=wide, gap=0.10, flare=0.075, out=0.012, pattern=pattern)
    if collar:
        y = s.J("Neck")[1]
        s.ring((0, y + 0.004, 0.002), 0.074, 0.080, (0.010, 0.030), colour, tilt=0.20, many=18, sides=6, b="Neck")


def mug(colour="d8d2c2"): # inside a fist, with the top at the thumb
    def make(s):
        s.tube([(0, 0, 0.055), (0, 0, -0.060)], [0.031, 0.035], colour, sides=12, ends=False)
        s.disc((0, 0, 0.054), 0.031, colour, (0, 0, 1), 0.004)
        s.disc((0, 0, -0.042), 0.033, "5a3a26", (0, 0, 1), 0.002)
    return make


def pole(long, r=0.012, colour=OAK, up=0.3):
    """A handle that goes on for this long, with "up" of it past the thumb."""
    def make(s):
        s.tube([(0, 0, -long * up), (0, 0, 0), (0, 0, long * (1 - up))], r, colour, sides=7, b=None, kind=GEAR, uv=WOOD)
    return make


def stand(s, high, wide=0.62, deep=0.46, z=-0.50, colour=OAK):
    """A bench in front of them, on the ground."""
    s.box((0, high - 0.03, z), (wide, 0.06, deep), colour, kind=GEAR, uv=WOOD, real=True)
    for x in (-1, 1):
        for y in (-1, 1):
            s.box((x * (wide / 2 - 0.05), high / 2 - 0.03, z + y * (deep / 2 - 0.05)), (0.07, high - 0.06, 0.07), A(_rgb(colour)) * 0.8, kind=GEAR, uv=WOOD, real=True)
    s.box((0, high * 0.32, z), (wide - 0.12, 0.035, deep - 0.10), A(_rgb(colour)) * 0.7, kind=GEAR, uv=WOOD, real=True)


def anvil(s, top, z=-0.50):
    s.tube([(0, 0, z), (0, top - 0.20, z)], 0.20, "7a5236", sides=11, kind=GEAR, uv=WOOD, real=True)
    s.disc((0, top - 0.20, z), 0.195, "b98a5a", (0, 1, 0), 0.01, real=True)
    s.box((0, top - 0.175, z), (0.27, 0.05, 0.17), "4a4e55", real=True)
    s.box((0, top - 0.110, z), (0.15, 0.09, 0.10), "4a4e55", real=True)
    s.box((0, top - 0.035, z), (0.34, 0.07, 0.13), "5d626a", real=True)
    s.tube([(-0.15, top - 0.030, z), (-0.24, top - 0.024, z), (-0.33, top - 0.010, z)], [0.050, 0.036, 0.004], "5d626a", sides=8, real=True)


def chair(s, high=0.44, colour=OAK, back=False):
    """What they sit on, standing on the ground: a crate, or a chair."""
    if not back:
        s.box((0, high / 2 - 0.01, 0.06), (0.46, high - 0.02, 0.38), colour, kind=GEAR, uv=WOOD, real=True)
        for y in (0.10, high - 0.10):
            s.box((0, y, 0.06), (0.475, 0.055, 0.395), A(_rgb(colour)) * 0.75, kind=GEAR, uv=WOOD, real=True)
        return
    for x in (-0.20, 0.20):
        for z in (-0.16, 0.22):
            s.box((x, high / 2, z), (0.04, high, 0.04), colour, kind=GEAR, uv=WOOD, real=True)
        s.box((x, high + 0.27, 0.245), (0.04, 0.56, 0.035), colour, turn=s.about(0.16), kind=GEAR, uv=WOOD, real=True)
        s.box((x * 1.12, high + 0.20, 0.03), (0.05, 0.03, 0.42), colour, kind=GEAR, uv=WOOD, real=True)
        s.box((x * 1.12, high + 0.10, -0.15), (0.035, 0.20, 0.035), colour, kind=GEAR, uv=WOOD, real=True)
    s.box((0, high - 0.02, 0.03), (0.46, 0.035, 0.44), "b0563a", pattern=BANDS, real=True)
    s.box((0, high + 0.36, 0.262), (0.42, 0.34, 0.02), "b0563a", turn=s.about(0.16), pattern=BANDS, real=True)


# ------------------------------------------------------------------ the five

@person("nan", "b", dict(tall=0.955, wide=1.16, belly=0.055, bum=0.05, arms=1.18, legs=1.12, neck=1.12, head=1.05), dict(cheeks=0.012, nose=0.010, nose_wide=0.45, jaw=0.10, chin=0.004, ears=0.008),
        skin="c98f6c", hair="cfcac2", mark=0.95)
def nan(s):
    tee(s, "3f6f78")
    s.skirt(s.J("Spine")[1] + 0.02, 0.28, "5b3a4a", wide=1.06, flare=0.09, pattern=FLOWERS)
    bare_legs(s, boot="5a4636")
    hair(s, full=False, low=True)
    headscarf(s, "c4402f")
    apron(s, "e0a83a", bottom=0.36, wide=2.3, flare=0.09, full=1.06)
    s.box(s.front(0.02, s.J("Hips")[1] - 0.02, 0.040), (0.17, 0.11, 0.012), "c98f2c", b="Hips") # its pocket
    glasses(s, "6b3f8a", on=False)
    e = s.eye # the spoon behind her ear
    s.tube([(0.094, e[1] - 0.002, 0.060), (0.101, e[1] + 0.022, -0.080)], 0.0055, OAK, sides=6, b="Head", kind=GEAR, uv=WOOD)
    s.ball((0.103, e[1] + 0.028, -0.108), (0.008, 0.017, 0.030), OAK, many=8, b="Head", kind=GEAR, uv=WOOD)
    s.held("hold_1", "R", lambda s: (pole(0.46, 0.008, OAK, 0.22)(s), s.ball((0, 0, 0.375), (0.034, 0.020, 0.040), STEEL, many=10)))
    z = -0.44 # the soup, on a drum with a fire in it
    s.tube([(0, 0.02, z), (0, 0.60, z)], [0.25, 0.25], "8a4a34", sides=16, real=True)
    s.disc((0, 0.60, z), 0.25, "3a3634", (0, 1, 0), 0.02, many=16, real=True)
    for y in (0.10, 0.32, 0.54):
        s.ring((0, y, z), 0.252, 0.252, (0.008, 0.012), "6d3826", many=16, sides=4, real=True)
    s.box((0, 0.22, z - 0.252), (0.16, 0.11, 0.01), "f08a2a", pattern=7.0, real=True)
    s.tube([(0, 0.61, z), (0, 0.625, z), (0, 0.80, z), (0, 0.885, z)], [0.17, 0.205, 0.215, 0.205], STEEL, sides=18, ends=False, real=True)
    s.ring((0, 0.888, z), 0.207, 0.207, 0.009, STEEL, many=18, sides=5, real=True)
    s.disc((0, 0.835, z), 0.206, "c8622a", (0, 1, 0), 0.01, many=18, real=True)
    for q in (1, -1):
        s.ring((q * 0.222, 0.80, z), 0.035, 0.022, 0.007, "4a4e55", many=10, sides=4, real=True)
    luck = np.random.default_rng(3)
    for i, c in enumerate(("e8c04a", "7fa34a", "f0e2c0", "d8543a", "7fa34a", "f0e2c0", "e8c04a")):
        a, r = luck.uniform(0, 6.3), luck.uniform(0.04, 0.16)
        s.ball((np.cos(a) * r, 0.842, z + np.sin(a) * r), (0.022, 0.009, 0.018), c, many=6, real=True)


@person("tug", "a", dict(tall=1.16, wide=1.17, shoulders=1.26, belly=0.050, arms=1.32, legs=1.14, neck=1.32, hands=1.14, head=0.97), dict(brow=0.012, jaw=0.16, nose=0.008, nose_wide=0.8, chin=0.006, ears=0.010),
        skin="d08a66", hair="b4511f", mark=0.6)
def tug(s):
    vest(s, "8d8f8a")
    trousers(s, "3e4450", boot="38302a")
    beard(s, grow=1.16)
    moustache(s, "b4511f", 0.050, 0.016)
    apron(s, "6e4428", bottom=0.40, wide=2.1)
    goggles(s)
    e = s.eye # the plait, with a nut on the end
    n = 9
    pts = [A([0.012 * (-1) ** i, e[1] - 0.125 - 0.026 * i, -0.150 - 0.055 * np.sin(np.pi * min(i / 7, 1)) - 0.018]) for i in range(n)]
    for i, q in enumerate(pts):
        k = 1 - i / (n - 1)
        b = np.full((1, 4), s.bone["Head"])
        b[0, 1] = s.bone["Chest"]
        w = A([[0.35 + 0.65 * k, 0.65 - 0.65 * k, 0, 0]])
        r = 0.026 - 0.0012 * i
        bit = s.ball(q, (r, r * 0.86, r * 0.80), "b4511f", many=8, turn=s.about(0.5 * (-1) ** i, 2), kind=WEAR, uv=STRANDS, b="Head")
        bit["b"], bit["w"] = np.repeat(b, len(bit["p"]), 0), np.repeat(w, len(bit["p"]), 0)
    bit = s.ring(pts[-1] + A([0, -0.026, 0]), 0.017, 0.017, (0.007, 0.012), STEEL, many=6, sides=4, b="Chest")
    bit["b"], bit["w"] = np.repeat(b, len(bit["p"]), 0), np.repeat(w, len(bit["p"]), 0)
    s.tube([pts[-1] + A([0, -0.030, 0]), pts[-1] + A([0, -0.085, -0.004])], [0.012, 0.002], "b4511f", sides=6, kind=WEAR, uv=STRANDS, b="Chest")
    s.held("hold_1", "R", lambda s: (pole(0.36, 0.013, OAK, 0.80)(s), s.box((0, 0, -0.285), (0.050, 0.135, 0.050), STEEL)))
    anvil(s, 0.98, -0.62)
    s.box((0.07, 0.99, -0.62), (0.34, 0.016, 0.05), "e8702a", pattern=7.0, real=True) # what it is going to be, still hot


@person("pip", "b", dict(tall=0.835, wide=0.86, arms=0.80, legs=0.80, neck=0.84, head=1.17, hands=0.96, feet=1.08, back=0.92, leg_long=0.95), dict(cheeks=0.008, nose=0.003, chin=-0.004, ears=0.014, jaw=-0.06),
        skin="8f5f43", hair="1f1613", mark=1.7)
def pip(s):
    bare_legs(s, boot="3f5a3a")
    for q in "RL":
        s.take("SkinThigh" + q, kind=SKIN)
    s.take("legs_top", "4b5a6b", "4b5a6b")
    coat(s, "eebd2b", 0.47, wide=1.20, sleeve=0.026, collar=False)
    for q in "RL": # rolled up twice, and still too long
        at, way = s.J("Hand" + q), s.J("Hand" + q) - s.J("Forearm" + q)
        way = way / np.linalg.norm(way)
        s.tube([at - way * 0.075, at - way * 0.012], 0.050, "d9a31f", sides=10, ends=False, b="Forearm" + q)
        s.tube([at - way * 0.070, at - way * 0.040], 0.054, "f4cf56", sides=10, ends=False, b="Forearm" + q)
    y = s.J("Neck")[1]
    s.ring((0, y - 0.002, 0.018), 0.092, 0.092, (0.022, 0.030), "d9a31f", tilt=0.30, many=18, sides=6, b="Chest") # the hood, down
    curls(s, "1f1613", 0.036)
    s.take("HairLow", "1f1613")
    e = s.eye # a pencil behind the ear
    s.tube([(-0.094, e[1] + 0.000, 0.040), (-0.100, e[1] + 0.024, -0.095)], 0.0045, "d8542e", sides=6, b="Head")
    s.tube([(-0.100, e[1] + 0.024, -0.095), (-0.101, e[1] + 0.027, -0.112)], [0.0045, 0.0008], "ead3a4", sides=6, b="Head")
    for i, (x, r, c) in enumerate(((-0.07, 0.036, "e8dcc0"), (0.012, 0.042, "d6c39a"), (0.088, 0.033, "efe6d2"))): # rolled up maps
        top = 1.50 + 0.05 * i
        s.tube([(x, 0.98 - 0.03 * i, 0.175), (x * 1.25, top, 0.205)], r, c, sides=10, b="Chest", pattern=BANDS)
        s.disc((x * 1.25, top + 0.001, 0.205), r * 0.55, "7a5a3a", (0, 1, 0), 0.006, b="Chest")
    s.tube([s.front(0.13, 1.02, 0.016), s.front(0.02, 1.17, 0.018), s.front(-0.085, 1.31, 0.014), (-0.095, 1.375, 0.03), (-0.07, 1.30, 0.155)], 0.011, "6b4a30", sides=5, flat=0.35, b="Chest") # their strap
    c = s.front(0.0, 1.145, 0.030) # a compass on a string
    s.disc(c, 0.030, BRASS, thick=0.014, many=16, b="Chest")
    s.disc(c + A([0, 0, -0.008]), 0.024, "f3ecd8", thick=0.003, many=16, b="Chest")
    s.box(c + A([0, 0, -0.0105]), (0.004, 0.036, 0.002), "c4302a", turn=s.about(0.5, 2), b="Chest")
    for q in (1, -1):
        s.tube([c + A([q * 0.006, 0.030, 0.004]), s.front(q * 0.045, 1.26, 0.016), s.front(q * 0.070, 1.325, 0.014)], 0.0022, "7a3b2a", sides=4, b="Chest")
    s.held("hold_1", "R", lambda s: s.tube([(0, 0, 0.055), (0, 0, -0.085), (0, 0, -0.105)], [0.0048, 0.0048, 0.0008], "3d6fa8", sides=6)) # and one in the hand

    def board(s): # what is being drawn on lies on the other hand
        s.box((0, 0.012, -0.03), (0.27, 0.010, 0.35), OAK, kind=GEAR, uv=WOOD)
        s.box((0, 0.0185, -0.03), (0.24, 0.002, 0.32), "f3ead2")
        for i, (x, z, w, d) in enumerate(((-0.04, -0.09, 0.09, 0.05), (0.05, 0.00, 0.06, 0.07), (-0.03, 0.06, 0.11, 0.03))):
            s.ball((x, 0.019, z), (w / 2, 0.0014, d / 2), ("8fae6a", "7fa3b8", "c9a86a")[i], many=9)
        s.tube([(-0.09, 0.0205, -0.15), (-0.02, 0.0205, -0.04), (0.06, 0.0205, 0.05), (0.09, 0.0205, 0.10)], 0.0022, "c4302a", sides=4)
    s.held("cradle", "L", board)


@person("marrow", "b", dict(tall=1.10, wide=0.95, shoulders=1.06, arms=0.95, legs=0.95, neck=0.98, head=0.96), dict(nose=0.012, chin=0.009, jaw=0.06, brow=0.007, long=0.07, cheeks=0.006),
        skin="7a4e38", hair="c9cbd0", mark=0.75)
def marrow(s):
    trousers(s, "2b2d36", boot="26211f")
    coat(s, "22335c", 0.44, wide=1.0)
    hair(s)
    bun(s, "c9cbd0", (0, -0.030, 0.082), 0.040)
    buttons(s, (-0.052, 0.052), (1.02, 1.09, 1.16, 1.23), out=0.014)
    for q in (1, -1): # on her shoulders and round her cuffs
        s.box((q * 0.112, 1.368, 0.004), (0.085, 0.014, 0.052), BRASS, turn=s.about(-q * 0.30, 2), b="ShoulderR" if q > 0 else "ShoulderL")
        side = "R" if q > 0 else "L"
        at, way = s.J("Hand" + side), s.J("Hand" + side) - s.J("Forearm" + side)
        way = way / np.linalg.norm(way)
        for k in (0.040, 0.060):
            s.tube([at - way * k, at - way * (k - 0.011)], 0.0465, BRASS, sides=10, ends=False, b="Forearm" + side)
    belt(s, s.J("Hips")[1] + 0.055, "2b211c", 0.022, 0.030) # a belt, and every key there is
    s.box(s.front(0, s.J("Hips")[1] + 0.055, 0.034), (0.05, 0.045, 0.010), BRASS, b="Hips")
    k = A([0.178, s.J("Hips")[1] + 0.015, -0.055])
    s.ring(k, 0.030, 0.030, 0.0035, STEEL, turn=s.about(np.pi / 2, 2), many=14, sides=5, b="Hips")
    for i, c in enumerate((BRASS, STEEL, BRASS, "b5b9bf", "8a6a30")):
        a = A([0.004 * (i - 2), -0.030, (i - 2) * 0.013])
        s.tube([k + a, k + a + A([0.004, -0.050 - 0.008 * (i % 3), (i - 2) * 0.006])], 0.0036, c, sides=5, b="Hips")
        s.box(k + a + A([0.004, -0.046 - 0.008 * (i % 3), (i - 2) * 0.006 + 0.006]), (0.003, 0.012, 0.013), c, b="Hips")


@person("cutter", "a", dict(tall=1.045, wide=0.86, shoulders=0.90, arms=0.82, legs=0.84, neck=0.86, head=0.98), dict(nose=0.022, chin=0.012, jaw=-0.12, long=0.12, cheeks=-0.010, brow=0.006, ears=0.008),
        skin="d8b290", hair="1c1a1d", mark=0.5)
def cutter(s):
    tee(s, "cfc3ae", STRIPES)
    waistcoat(s, "4c3a57", BANDS)
    trousers(s, "2a2830", boot="1f1b1c")
    hair(s, full=False)
    moustache(s, "1c1a1d", 0.040, 0.0055)
    e = s.eye # a flat cap, pulled down
    rows = []
    for r, y, f in ((1.00, 0.040, 0.0), (1.17, 0.066, 0.012), (1.20, 0.092, 0.016), (1.00, 0.122, 0.012), (0.55, 0.136, 0.004), (0.03, 0.140, 0.0)):
        a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
        rows.append(np.stack([np.sin(a) * 0.097 * r, e[1] + y - 0.018 - 0.016 * np.cos(a), -0.047 - np.cos(a) * (0.116 * r) - f * np.maximum(np.cos(a), 0)], 1))
    s.grid(rows, "4a4650", closed=True, b="Head", pattern=BANDS)
    brim = []
    for k in (0.0, 0.5, 1.0):
        a = np.linspace(-0.95, 0.95, 11)
        brim.append(np.stack([np.sin(a) * (0.100 + 0.004 * k), np.full(11, e[1] + 0.016 - 0.014 * k) + 0.004 * np.cos(a), -0.050 - np.cos(a) * (0.112 + 0.050 * k)], 1))
    s.grid(brim, "3a3640", b="Head")
    buttons(s, (0.0,), (1.02, 1.08, 1.14, 1.20), STEEL, 0.007, 0.018)
    scarf(s, "b4872c", STRIPES, end=0.40, fat=0.024)
    at, way = s.J("HandL"), s.J("HandL") - s.J("ForearmL") # six watches, none of them right
    long = np.linalg.norm(way)
    way = way / long
    side = np.cross(way, A([0, 0, 1.0]))
    side = side / np.linalg.norm(side)
    for i, c in enumerate(("7a3b2a", INK, "4b5a38", "7a5a3a", "26364a", "5a2a3a")):
        m = at - way * (0.022 + 0.026 * i)
        r = 0.031 + 0.0024 * i
        s.tube([m - way * 0.008, m + way * 0.008], r + 0.003, c, sides=12, ends=False, b="ForearmL")
        for q in (1,):
            f = m + A([-0.6, 0.35, -0.72]) / np.linalg.norm([-0.6, 0.35, -0.72]) * (r + 0.005)
            s.disc(f, 0.0125, BRASS if i % 2 else STEEL, f - m, thick=0.007, many=10, b="ForearmL")
            s.disc(f + (f - m) / np.linalg.norm(f - m) * 0.004, 0.0095, "f1ead6", f - m, thick=0.002, many=10, b="ForearmL")
    s.box((0.62, 0.30, -0.10), (0.42, 0.60, 0.40), OAK, kind=GEAR, uv=WOOD, real=True) # a crate beside him with a lamp on it
    for y in (0.08, 0.52):
        s.box((0.62, y, -0.10), (0.44, 0.06, 0.42), "7a5236", kind=GEAR, uv=WOOD, real=True)
    s.disc((0.62, 0.62, -0.10), 0.075, "5a5f66", (0, 1, 0), 0.03, many=12, real=True)
    s.tube([(0.62, 0.63, -0.10), (0.62, 0.79, -0.10)], [0.055, 0.045], "ffe9a0", sides=10, pattern=7.0, real=True)
    s.disc((0.62, 0.80, -0.10), 0.060, "5a5f66", (0, 1, 0), 0.03, many=12, real=True)
    s.ring((0.62, 0.86, -0.10), 0.045, 0.045, 0.005, "5a5f66", turn=s.about(np.pi / 2), many=12, sides=4, real=True)


# ------------------------------------------------------------------ everybody else

@person("bev", "b", dict(tall=1.0, wide=1.10, belly=0.030, bum=0.03, arms=1.08, legs=1.04), dict(cheeks=0.010, nose=0.004, jaw=0.05), skin="e2ad8c", hair="b8432a", mark=1.6)
def bev(s): # sells whatever washed up
    tee(s, "f0e9d6", STRIPES)
    s.skirt(s.J("Spine")[1] + 0.01, 0.34, "2f6f73", flare=0.08)
    bare_legs(s)
    apron(s, "3d4f7a", bottom=0.42, flare=0.08)
    curls(s, "b8432a", 0.034)
    s.ring((0, s.eye[1] + 0.060, -0.045), 0.104, 0.120, (0.006, 0.016), "f2c84b", tilt=0.35, b="Head")


@person("harl", "a", dict(tall=0.97, wide=0.93, arms=0.86, legs=0.88, neck=0.86, belly=0.015), dict(nose=0.014, nose_wide=0.5, ears=0.014, long=0.05, brow=0.008), skin="c58a68", hair="e4e0d6", mark=1.0)
def harl(s): # mends nets
    jumper(s, "2f4568", KNIT)
    trousers(s, "5b5a4c")
    beard(s, grow=1.12)
    moustache(s, "e4e0d6", 0.044, 0.014)
    beanie(s, "b04a34")
    chair(s)
    p, rows = s.J("Hips"), []
    for i in range(7): # the net over his knees and down to the ground, on his hips and not on his hands
        k = i / 6
        z = -0.18 - 0.42 * min(k * 1.5, 1.0)
        y = 0.60 - 0.50 * max(k * 1.5 - 0.72, 0) - 0.03 * np.sin(k * 9)
        rows.append([[x + 0.03 * np.sin(k * 11 + x * 9), y + 0.02 * np.cos(x * 14 + k * 8) - 0.35 * max(abs(x) - 0.20, 0), z] for x in np.linspace(-0.34, 0.34, 9)])
    s.grid(rows, "3f8f7a", pattern=6.0, real=True, both=True)
    s.held("hold_1", "R", lambda s: s.tube([(0, 0, -0.10), (0, 0, 0.09)], [0.004, 0.006], "e8dcc0", sides=5))


@person("dags", "a", dict(tall=1.04, wide=1.10, shoulders=1.10, arms=1.14, belly=0.030, neck=1.12), dict(jaw=0.08, brow=0.006, nose=0.006, nose_wide=0.6), skin="8a5638", hair="1b1513", mark=0.2)
def dags(s): # plays cards, badly
    vest(s, "e8e2d2")
    shorts(s, "c98a2e")
    s.take("cap", "d8542e")
    s.take("HairLow", "1b1513")
    moustache(s, "1b1513", 0.034, 0.010)
    chair(s)
    s.held("hold_1", "L", _cards)


def _cards(s): # a fan of them
    for i in range(5):
        a = (i - 2) * 0.24
        at = A([0.0 + np.sin(a) * 0.050, 0.004 * i, -0.055 - np.cos(a) * 0.048])
        s.box(at, (0.056, 0.002, 0.084), "f4eede" if i % 2 else "ece2cc", turn=s.about(-a, 1))
        s.box(at + A([0, 0.0016, 0]), (0.016, 0.001, 0.020), "c4302a" if i % 2 else INK, turn=s.about(-a + 0.78, 1))


@person("pell", "b", dict(tall=0.90, wide=1.04, belly=0.02, bum=0.02, back=0.96, arms=0.95, neck=0.92), dict(nose=0.012, chin=0.008, cheeks=0.006, ears=0.010, jaw=-0.04), skin="d8a88c", hair="d9d6d0", mark=1.0)
def pell(s): # and wins
    jumper(s, "6a4a86", PATCHES)
    s.skirt(s.J("Spine")[1], 0.22, "4a4a52", flare=0.07)
    bare_legs(s)
    hair(s)
    bun(s, "d9d6d0", (0, 0.070, 0.055), 0.046)
    glasses(s, "a8322a")
    rows = [] # a shawl
    for k, (rx, rz, y) in enumerate(((0.085, 0.085, 1.375), (0.150, 0.110, 1.345), (0.215, 0.150, 1.27), (0.260, 0.180, 1.16))):
        a = np.linspace(0.25, 2 * np.pi - 0.25, 24)
        rows.append(np.stack([np.sin(a) * rx, y - 0.05 * np.maximum(-np.cos(a), 0) * k / 3, -np.cos(a) * rz], 1))
    p = A(rows).reshape(-1, 3)
    b, w = s.cling(p, ("shark_suit", "shark_suit_R", "shark_suit_L"))
    s.grid(rows, "c97a9a", b=b, w=w, pattern=KNIT, both=True)
    chair(s, 0.40)
    s.box((0, 0.31, -0.62), (0.52, 0.62, 0.46), OAK, kind=GEAR, uv=WOOD, real=True) # what they play on
    s.box((0, 0.62, -0.62), (0.62, 0.035, 0.56), "8a5a34", kind=GEAR, uv=WOOD, real=True)
    luck = np.random.default_rng(5)
    for i in range(7):
        s.box((luck.uniform(-0.14, 0.14), 0.640 + 0.0012 * i, -0.62 + luck.uniform(-0.10, 0.10)), (0.056, 0.002, 0.084), "f4eede", turn=s.about(luck.uniform(-1.5, 1.5), 1), real=True)
    s.tube([(0.22, 0.637, -0.74), (0.22, 0.73, -0.74)], 0.032, "3f7a5a", sides=10, real=True)
    s.held("hold_1", "L", _cards)


@person("olive", "b", dict(tall=1.02, wide=0.96, arms=0.95), dict(cheeks=0.005, chin=0.003), skin="a8704c", hair="2a1a14", mark=0.0)
def olive(s): # sweeps, and has opinions about shoes
    tee(s, "e8d9b0")
    trousers(s, "6d7a3a")
    s.take("work_shirt", "6d7a3a", plain=True, out=0.009, where=lambda p: p[:, 1] < 1.23)
    for q in (1, -1):
        s.tube([s.front(q * 0.070, 1.21, 0.018), s.front(q * 0.085, 1.31, 0.014), (q * 0.082, 1.375, 0.01), (q * 0.05, 1.20, 0.13)], 0.010, "6d7a3a", sides=5, flat=0.4, b="Chest")
    hair(s, tail=True)
    s.ring((0, s.eye[1] + 0.052, -0.045), 0.099, 0.116, (0.005, 0.017), "d8542e", tilt=0.30, b="Head")
    s.held("hold_1", "R", _broom)


def _broom(s):
    pole(1.42, 0.0125, OAK, 0.30)(s)
    z = 1.42 * 0.70
    s.box((0, 0, z), (0.30, 0.045, 0.05), OAK, kind=GEAR, uv=WOOD)
    s.box((0, 0, z + 0.075), (0.31, 0.05, 0.11), "d8b45a", kind=WEAR, uv=STRANDS)


@person("coop", "a", dict(tall=0.99, wide=1.02, belly=0.045, arms=0.98, legs=0.92), dict(nose=0.010, nose_wide=0.6, ears=0.010, cheeks=0.006), skin="b4734e", hair="8b8780", mark=0.9)
def coop(s): # fishes off the edge, and has never been seen to catch anything
    shirt(s, "a8c4b0")
    shorts(s, "8a7a5a")
    beard(s, grow=1.05)
    s.take("HairLow", "8b8780")
    s.take("palm_hat", "ffffff", "ffffff")
    s.held("hold_1", "R", _rod)


def _rod(s):
    n = 9
    z = np.linspace(0.22, -2.05, n)
    s.tube([(0, 0.10 * max((-q - 0.6) / 1.4, 0) ** 2 * -1.6, q) for q in z], np.linspace(0.013, 0.0035, n), "c98f4a", sides=6, kind=GEAR, uv=WOOD)
    s.disc((0, -0.035, -0.10), 0.032, STEEL, (1, 0, 0), 0.026)


@person("ida", "b", dict(tall=1.04, wide=1.0, arms=1.02), dict(nose=0.008, chin=0.006, jaw=0.05), skin="e0b08e", hair="c8a24a", mark=1.5)
def ida(s): # catches everything Coop does not
    shirt(s, "c86a5a")
    trousers(s, "3f5a4a", boot="2f4a3a")
    hair(s, full=False, tail=True)
    e = s.eye
    s.ring((0, e[1] + 0.036, -0.045), 0.125, 0.140, (0.036, 0.007), "8fa06a", tilt=0.14, b="Head")
    s.tube([(0, e[1] + 0.030, -0.045), (0, e[1] + 0.085, -0.042), (0, e[1] + 0.128, -0.040), (0, e[1] + 0.130, -0.040)], [0.108, 0.106, 0.096, 0.002], "8fa06a", sides=16, b="Head")
    s.held("hold_1", "R", _rod)


@person("ren", "b", dict(tall=1.03, wide=0.93, arms=0.90, legs=0.93), dict(chin=0.004, cheeks=0.003, long=0.03), skin="e6bd98", hair="17131a", mark=0.0)
def ren(s): # hangs up washing. Never their own
    tee(s, "8fb8d0")
    shorts(s, "e6dcc4", feet="")
    hair(s, tail=True)
    z = -0.46 # a line of their own to hang it on
    for x in (-0.95, 0.95):
        s.tube([(x, 0, z), (x, 1.86, z)], 0.022, OAK, sides=7, kind=GEAR, uv=WOOD, real=True)
        s.box((x, 0.03, z), (0.10, 0.06, 0.50), OAK, kind=GEAR, uv=WOOD, real=True)
    s.tube([(x, 1.80 - 0.05 * (1 - (x / 0.95) ** 2), z) for x in np.linspace(-0.95, 0.95, 9)], 0.005, "e8e0cc", sides=5, real=True)
    for x, w, h, c, q in ((-0.62, 0.44, 0.74, "e58fa8", STRIPES), (0.66, 0.34, 0.52, "e8c04a", FLOWERS), (0.30, 0.15, 0.30, "7fa3b8", 0.0)):
        s.grid([[[x + w * (u - 0.5), 1.775 - 0.02 * np.cos(u * 6.3) - h * k, z + 0.018 * np.sin(u * 11 + k * 4) * (0.3 + k)] for u in np.linspace(0, 1, 9)] for k in np.linspace(0, 1, 6)], c, pattern=q, real=True, both=True)
        for u in (0.08, 0.92):
            s.box((x + w * (u - 0.5), 1.775, z), (0.014, 0.050, 0.022), "d8543a", real=True)


@person("fitz", "a", dict(tall=1.0, wide=1.10, belly=0.075, arms=1.05, legs=1.0, neck=1.08), dict(nose=0.012, nose_wide=0.8, cheeks=0.010, jaw=0.08), skin="d99a78", hair="7a6a58", mark=0.7)
def fitz(s): # asleep. On watch, he says
    s.take("SkinTorso", kind=SKIN)
    s.take("singlet", "d8543a", plain=True, pattern=STRIPES)
    arms(s)
    shorts(s, "4a5a78")
    s.take("HairLow", "7a6a58")
    moustache(s, "7a6a58", 0.052, 0.017)
    bit = s.take("palm_hat", "ffffff", "ffffff") # down over his eyes
    c = s.eye + A([0, 0.05, 0.10])
    bit["p"] = (bit["p"] - c) @ s.about(-0.42).T + c + A([0, -0.022, -0.012])
    chair(s, 0.42, back=True)


@person("moss", "a", dict(tall=1.06, wide=1.06, shoulders=1.10, arms=1.12, legs=1.04), dict(jaw=0.05, chin=0.005, brow=0.004), skin="5f3d2b", hair="17120f", mark=0.0)
def moss(s): # carries things from one end to the other
    tee(s, "d8a23a")
    trousers(s, "4a5240")
    s.take("HairLow", "17120f")
    beanie(s, "3f7a5a", 0.012)
    _crate(s, "b8864e")


def _crate(s, colour, size=(0.44, 0.28, 0.32)): # in both arms, so it hangs on the chest
    at = A([0, 0.975 + size[1] / 2, -0.40])
    first = len(s.bits)
    s.box(at, size, colour, kind=GEAR, uv=WOOD, b="Chest", real=True)
    for y in (-0.09, 0.09):
        s.box(at + A([0, y, 0]), (size[0] + 0.02, 0.05, size[2] + 0.02), A(_rgb(colour)) * 0.78, kind=GEAR, uv=WOOD, b="Chest", real=True)
    for i, c in enumerate(("d8543a", "7fa34a", "e0b040", "6a8f3a")):
        s.ball(at + A([-0.14 + 0.095 * i, size[1] / 2 + 0.01, -0.04 + 0.07 * (i % 2)]), 0.055, c, many=8, b="Chest", real=True)


@person("sunny", "b", dict(tall=1.0, wide=0.95, arms=0.96, legs=0.97), dict(cheeks=0.008, nose=0.002, ears=0.006), skin="6e452f", hair="150f0e", mark=0.0)
def sunny(s): # the same, but quicker, and sings
    tee(s, "e8743a", FLOWERS)
    shorts(s, "3a6a8a", feet="boots", boot="6a4a34")
    curls(s, "150f0e", 0.040)
    s.ring((0, s.eye[1] + 0.050, -0.045), 0.105, 0.122, (0.006, 0.020), "f2d24b", tilt=0.35, b="Head")
    _crate(s, "8fa0a8", (0.38, 0.22, 0.30))


@person("kit", "a", dict(tall=1.02, wide=0.88, arms=0.84, legs=0.86, neck=0.88), dict(ears=0.012, long=0.05, nose=0.006, jaw=-0.06), skin="e8c0a0", hair="d8863a", mark=1.9)
def kit(s): # nineteen, leans on things
    tee(s, "e6e2da")
    waistcoat(s, "7a5236")
    trousers(s, "3a5a80")
    hair(s, grow=(1.10, 1.18, 1.08))


@person("wim", "a", dict(tall=1.01, wide=1.06, arms=1.10, belly=0.020), dict(nose=0.010, brow=0.006, chin=0.004, jaw=0.04), skin="c48a66", hair="4a3a2c", mark=0.4)
def wim(s): # hits things until they are straight
    shirt(s, "7a4a3a")
    trousers(s, "4a4a4e")
    beard(s)
    hair(s, full=False)
    apron(s, "8a5a34", bottom=0.46)
    s.take("welding_helmet", "ffffff", "ffffff", kind=GEAR, where=lambda p: p[:, 1] > 9) if False else goggles(s, "5a5f66", up=0.060)
    s.ring((0, s.eye[1] + 0.075, -0.045), 0.098, 0.114, (0.010, 0.030), "c4402f", tilt=0.10, b="Head", pattern=FLOWERS)
    s.held("hold_1", "R", lambda s: (pole(0.32, 0.012, OAK, 0.80)(s), s.box((0, 0, -0.255), (0.042, 0.115, 0.042), STEEL)))
    stand(s, 0.86, z=-0.56)
    s.box((0.02, 0.875, -0.56), (0.50, 0.012, 0.22), STEEL, turn=s.about(0.06, 2), real=True) # never quite flat
    s.box((-0.22, 0.90, -0.44), (0.07, 0.08, 0.06), "c4402f", real=True)


@person("lotte", "b", dict(tall=0.98, wide=1.06, bum=0.03, arms=1.04, legs=1.05), dict(cheeks=0.012, nose=0.006, chin=0.004), skin="cf9a78", hair="7a4a2a", mark=0.6)
def lotte(s): # grows tomatoes in a bathtub
    shirt(s, "9ab86a")
    trousers(s, "6a5a4a", boot="4a6a3a")
    s.take("palm_hat", "ffffff", "ffffff")
    hair(s, full=False, tail=True)
    apron(s, "4a7a4a", bottom=0.50, pattern=PATCHES)
    s.held("hold_1", "R", lambda s: s.tube([(0, 0, -0.09), (0, 0, 0.06), (0, 0.004, 0.17)], [0.012, 0.010, 0.028], STEEL, sides=7, flat=0.4))


@person("gus", "a", dict(tall=1.03, wide=1.12, belly=0.065, arms=1.08, neck=1.15, legs=1.02), dict(nose=0.014, nose_wide=0.9, jaw=0.12, cheeks=0.008), skin="d09070", hair="5a5048", mark=0.8)
def gus(s): # up at night
    jumper(s, "7a2f2f", KNIT)
    trousers(s, "33363f")
    s.take("cap", "33363f", "2a2a30")
    s.take("HairLow", "5a5048")
    beard(s, grow=1.08)
    s.held("thick", "R", mug("d8543a"))


@person("juno", "b", dict(tall=1.05, wide=0.94, arms=0.94, legs=0.96, neck=0.94), dict(chin=0.006, jaw=0.03, nose=0.006, brow=0.003), skin="4e3225", hair="1a1412", mark=0.0)
def juno(s): # fixes radios, only at night, when they work better
    tee(s, "3a3a44")
    s.take("life_jacket", "ffffff", "ffffff", kind=GEAR)
    trousers(s, "5a4a6a")
    curls(s, "1a1412", 0.026)
    s.ring((0, s.eye[1] + 0.070, -0.040), 0.110, 0.030, (0.006, 0.010), "3a3f46", turn=s.about(np.pi / 2), b="Head") # headphones
    for q in (1, -1):
        s.disc((q * 0.104, s.eye[1] - 0.012, -0.030), 0.036, "d8543a", (q, 0, 0), 0.030, b="Head")


@person("abe", "a", dict(tall=1.02, wide=1.0), dict(nose=0.007, chin=0.006, long=0.04), skin="9a6444", hair="2a201a", mark=0.3)
def abe(s): # only came for a rope, eleven years ago
    shirt(s, "4a7aa0")
    trousers(s, "7a6a50")
    beard(s, grow=0.98)
    s.take("cap", "7a6a50", "5a4a38")
    s.take("HairLow", "2a201a")
    s.take("backpack", "ffffff", "ffffff", kind=GEAR)
    for q in "RL":
        s.take("backpack_" + q, "ffffff", "ffffff", kind=GEAR)


@person("wren", "b", dict(tall=0.96, wide=1.0, bum=0.02), dict(cheeks=0.006, nose=0.003), skin="f0c8a8", hair="e0b860", mark=1.8)
def wren(s): # shops as if it were a sport
    jumper(s, "e8c04a", KNIT)
    s.skirt(s.J("Spine")[1], 0.40, "c84a5a", flare=0.09, pattern=FLOWERS)
    bare_legs(s)
    hair(s)
    bun(s, "e0b860", (0, 0.095, 0.02), 0.040)
    s.held("hold_1", "L", _basket)


def _basket(s):
    a = np.linspace(-1.25, 1.25, 11) # under the hand, which hangs down
    s.tube([(0, -0.17 + 0.17 * np.cos(q), 0.135 * np.sin(q)) for q in a], 0.008, "8a5a34", sides=6, side=(1, 0, 0))
    s.tube([(0, -0.28, 0), (0, -0.13, 0)], [0.105, 0.140], "ffffff", sides=12, kind=WEAR, uv=STRAW, ends=False)
    s.disc((0, -0.275, 0), 0.105, "c8a860", (0, 1, 0), 0.01)
    for i, c in enumerate(("d8543a", "7fa34a", "e8c04a")):
        s.ball((0.04 * (i % 2) - 0.02, -0.15, 0.06 * (i - 1)), 0.050, c, many=8)


@person("bram", "a", dict(tall=1.09, wide=1.08, shoulders=1.12, arms=1.05, legs=1.04, neck=1.10), dict(nose=0.012, jaw=0.10, chin=0.008, brow=0.008), skin="c98a6a", hair="3a3430", mark=0.6)
def bram(s): # the harbour watch
    trousers(s, "23262f", boot="1f1b1a")
    coat(s, "2f4a45", 0.52, wide=1.0)
    s.take("HairLow", "3a3430")
    s.take("cap", "2f4a45", "1f2a2a")
    moustache(s, "3a3430", 0.050, 0.015)
    s.box(s.eye + A([0, 0.066, -0.052]), (0.026, 0.024, 0.008), BRASS, b="Head")
    buttons(s, (-0.045, 0.045), (1.05, 1.13, 1.21), out=0.014)
    belt(s, s.J("Hips")[1] + 0.055, "2b211c", 0.022, 0.030)
    s.tube([s.front(0.06, 1.30, 0.016), s.front(0.0, 1.20, 0.028)], 0.003, "d9c37a", sides=4, b="Chest") # his whistle
    s.tube([s.front(-0.012, 1.19, 0.028), s.front(0.022, 1.19, 0.028)], 0.009, BRASS, sides=7, b="Chest")
    s.held("hold_1", "L", _lamp)


def _lamp(s): # hangs straight down from a hand held up, see "lamp" in workshop/build/folk_moves.gd
    first = len(s.bits)
    _lamp_upright(s)
    down = A([0.83, 0.55, 0.0]) / np.hypot(0.83, 0.55)
    R = np.stack([np.cross(down, [0, 0, 1.0]), down, A([0, 0, 1.0])], 1)
    for bit in s.bits[first:]:
        bit["p"], bit["n"] = bit["p"] @ R.T, bit["n"] @ R.T


def _lamp_upright(s):
    s.ring((0, 0.02, 0), 0.055, 0.055, 0.004, STEEL, turn=s.about(np.pi / 2, 2) @ s.about(np.pi / 2), many=14, sides=5)
    for y, r in ((0.075, 0.052), (0.215, 0.058)):
        s.disc((0, y, 0), r, "5a5f66", (0, 1, 0), 0.022, many=12)
    s.tube([(0, 0.085, 0), (0, 0.205, 0)], 0.040, "ffe9a0", sides=10, pattern=7.0)
    for i in range(4):
        a = i * np.pi / 2 + 0.4
        s.tube([(np.cos(a) * 0.050, 0.08, np.sin(a) * 0.050), (np.cos(a) * 0.050, 0.21, np.sin(a) * 0.050)], 0.004, STEEL, sides=4)




# ------------------------------------------------------------------ whoever was pulled out of the sea and stayed. Their own colours come later

def _guest(who, body, dress, build=None, face=None):
    def one():
        s = Somebody(body, dict(skin=(1, 0, 0), hair=(0, 0, 0)))
        s.guest = True
        dress(s)
        return s.finish(build or {}, face or {})
    one.body, one.more = body, {"tall": 1.68 if body == "a" else 1.64, "guest": True}
    PEOPLE[who] = one


def _guest_a(s):
    s.take("SkinHead", kind=SKIN)
    shirt(s, "ffffff")
    trousers(s, "ffffff")
    hair(s)
    beard(s)


def _guest_b(s):
    s.take("SkinHead", kind=SKIN)
    shirt(s, "ffffff")
    trousers(s, "ffffff")
    hair(s, tail=True)


_guest("guest_a", "a", _guest_a)
_guest("guest_b", "b", _guest_b)
