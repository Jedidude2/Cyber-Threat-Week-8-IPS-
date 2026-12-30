"""Cut the game's sounds out of real recordings, clean them up and set how loud they are.

Usage:  python make_sounds.py <folder for the recordings> <output folder> [family ...]       (needs ffmpeg and curl)
        The families are at the bottom. Name some and only those are made again, name none and everything is.

The recordings are fetched from the Internet Archive if they are not in the first folder yet. All of them are free
to use. CREDITS.md says who made them. Only the wind and the lantern are made from scratch.

Every short sound comes out equally loud to the ear, and so does every loop. How loud each one plays is then up to
the game: scripts/player_sounds.gd, scripts/world_sounds.gd and scripts/ambience.gd. Loudness here is measured the way broadcasters do it.
"""
import os
import re
import subprocess
import sys
import urllib.parse
import numpy as np

RATE = 44100
SHORT = -20.0  # loudness of the loudest eighth of a second of a short sound
LOOP = -26.0   # average loudness of a loop
rng = np.random.default_rng(11)

SOURCES = {  # short name: (item, file)
    "sand": ("Red_Library_Footsteps_4", "R19-19-Slow Footsteps Deep Dirt.wav"),
    "wood": ("Red_Library_Footsteps_4", "R22-31-Footsteps Wood Floor with Creaks.wav"),
    "scrub": ("Red_Library_Footsteps_2", "R10-45-Footsteps in Snow or Outdoor Terrain.wav"),
    "wade": ("Red_Library_Footsteps_2", "R10-31-Walking in Water.wav"),
    "plunge": ("Red_Library_Water_2", "R23-45-Jumping Into Water.wav"),
    "splash": ("Red_Library_Water_2", "R23-25-Water Splash.wav"),
    "swim": ("Red_Library_Water_2", "R23-24-Person Swimming.wav"),
    "creak": ("Red_Library_Creaks", "R29-31-Slow Wood Floor Creaks.wav"),
    "pier": ("aporee_32057_36818", None),    # small waves lapping a pier, Taiwan
    "beach": ("aporee_47915_54453", None),   # very close to small waves on a beach, Thailand
    "reef": ("aporee_44450_50539", None),    # a hydrophone off Crete
    "boat": ("aporee_49679_56648", None),    # contact microphones on a wooden boat, Lithuania
    # the raft: hook, hammer, pockets, spear and shark. People talk between the takes on some of these, so listen before you move a cut
    "whoosh": ("SSE_Library_WEAPONS", "WHIP/WEAPWhip_Whip whoosh_CS_USC.wav"),
    "blade": ("Red_Library_Weapons_Swords", "R26-28-Sword Whooshes.wav"),
    "rope": ("SSE_Library_BOATS", "MISC/BOATMisc-CREAKS_Boat creaking_CS_USC.wav"),
    "buckle": ("Red_Library_Foley_Props_1", "R12-59-Saddle and Tack Foley.wav"),
    "cloth": ("Red_Library_Foley_Props_3", "R26-10-Shaking Heavy Cloth.wav"),
    "bag": ("Red_Library_Foley_Props_1", "R17-26-Canvas Bag.wav"),
    "bowl": ("Red_Library_Foley_Props_1", "R16-12-Wooden Spoon and Bowl.wav"),
    "table": ("Red_Library_Foley_Props_2", "R19-09-Putting Objects onto Wooden Table.wav"),
    "drawer": ("Red_Library_Foley_Props_1", "R16-38-Drawers Open Shut.wav"),
    "hammer": ("Red_Library_Foley_Props_1", "R12-47-Hit or Hammer Wood.wav"),
    "board": ("Red_Library_Foley_Props_4", "R22-35-Wood Foley - Hollow Flat Surface.wav"),
    "splinter": ("Red_Library_Creaks", "R27-16-Wood Splinters and Creaks.wav"),
    "bubble": ("Red_Library_Water_2", "R25-04-Blow Bubbles with Straw.wav"),
    "glug": ("Red_Library_Water_1", "R23-22-Water Poured from Bottle.wav"),
    "padded": ("Red_Library_Fights", "R15-20-Padded Hits.wav"),
    "flesh": ("SSE_Library_WEAPONS", "ARROW/WEAPArro_Shooting person with arrow_CS_USC.wav"),
    "bell": ("SSE_Library_BELLS", "MISC/BELLMisc-NAVY_Ship?s time bells_CS_USC.wav"),
    "paper": ("Red_Library_Foley_Props_2", "R19-10-Sheet of Paper Movement and Crumple.wav"),
    "hollow": ("Red_Library_Impacts", "R28-55-Thumps on Large Hollow Wooden Surface.wav"),
    "iron": ("Red_Library_Weapons_Swords", "R19-45-Sword or Metal Objects hit Wood.wav"),
    "stick": ("Red_Library_Foley_Props_4", "R27-09-Sticks or Bones Break.wav"),
    "limb": ("Red_Library_Foley_Props_4", "R27-08-Snap and Break Large Stick or Limb.wav"),
    "poles": ("Red_Library_Foley_Props_5", "R29-30-Breaking Wooden Poles.wav"),
    "chop": ("Red_Library_Foley_Props_2", "R22-32-Chop and Smash Wood Objects.wav"),
    "ripple": ("Red_Library_Water_2", "R29-23-Rhythmic Movement of Water.wav"),
}


# ---------------------------------------------------------------- getting the recordings

def plain(title):
    """The name a recording is kept under here: letters, digits, dots and dashes, and _ for anything else."""
    return re.sub("[^A-Za-z0-9.-]+", "_", title.split("/")[-1])


def fetch(folder, name):
    item, title = SOURCES[name]
    for f in sorted(os.listdir(folder)):
        if f.startswith(item + ".") or (title and f == plain(title)):
            return os.path.join(folder, f)
    if title is None:
        listing = subprocess.run(["curl", "-sSf", "-L", "-A", "asset-fetch/1.0", "https://archive.org/metadata/%s/files" % item], capture_output=True, text=True, check=True)
        import json
        names = [f["name"] for f in json.loads(listing.stdout)["result"]]
        title = next(n for end in (".flac", ".mp3") for n in names if n.lower().endswith(end))
        path = os.path.join(folder, item + os.path.splitext(title)[1].lower())
    else:
        path = os.path.join(folder, plain(title))
    subprocess.run(["curl", "-sSf", "-L", "-A", "asset-fetch/1.0", "--retry", "3", "-o", path, "https://archive.org/download/%s/%s" % (item, urllib.parse.quote(title))], check=True)
    return path


def load(path, channels=1, start=None, seconds=None):
    cut = (["-ss", str(start)] if start is not None else []) + (["-t", str(seconds)] if seconds else [])
    raw = subprocess.run(["ffmpeg", "-v", "error", *cut, "-i", path, "-ac", str(channels), "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float).reshape(-1, channels).T


# ---------------------------------------------------------------- shaping

def eq(x, points):
    """Turn pitches up or down. points: (pitch, decibels) pairs, with a smooth line drawn between them."""
    n = x.shape[-1]
    f = np.log2(np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0))
    gain = np.interp(f, np.log2([p for p, _ in points]), [d for _, d in points])
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (gain / 20), n)


def clean(x, strength=3.0, floor=0.05, n=1024):
    """Take out the steady hiss of the recording, judged from its quietest moments."""
    hop, w = n // 4, np.hanning(n + 1)[:-1]
    pad = np.pad(x, (n, n + hop))
    count = (len(pad) - n) // hop + 1
    f = np.fft.rfft(pad[np.arange(n)[None] + hop * np.arange(count)[:, None]] * w, axis=1)
    power = np.abs(f) ** 2
    busy = power.sum(axis=1)
    hiss = np.mean(power[(busy > 0) & (busy <= np.percentile(busy[busy > 0], 15))], axis=0)
    keep = np.clip(1 - strength * hiss / np.maximum(power, 1e-20), 0, 1)
    keep = np.sqrt(np.maximum(sum(np.roll(np.roll(keep, a, 0), b, 1) for a in (-1, 0, 1) for b in (-1, 0, 1)) / 9, floor ** 2))
    out, total = np.zeros(len(pad)), np.zeros(len(pad))
    for i, frame in enumerate(np.fft.irfft(f * keep, n, axis=1)):
        out[i * hop:i * hop + n] += frame * w
        total[i * hop:i * hop + n] += w ** 2
    return (out / np.maximum(total, 1e-3))[n:n + len(x)]


def fade(x, start, end):
    x = np.array(x, float)
    a, b = max(1, int(start * RATE)), max(1, int(end * RATE))
    x[..., :a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    x[..., -b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def slower(x, factor):
    """Play it slower and so deeper, for a heavier sound."""
    return np.interp(np.arange(0, len(x) - 1, 1 / factor), np.arange(len(x)), x)


def layers(seconds, *parts):
    """Put sounds on top of each other. parts: (sound, when, how loud)."""
    out = np.zeros(int(seconds * RATE))
    for x, at, level in parts:
        i = int(at * RATE)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n] * level
    return out


def thump(pitch, decay):
    """The low push of something heavy arriving. Felt more than heard."""
    t = np.arange(int(decay * 5 * RATE)) / RATE
    return np.sin(2 * np.pi * np.cumsum(pitch * (1 + 0.5 * np.exp(-t / 0.02))) / RATE) * np.exp(-t / decay) * np.clip(t / 0.004, 0, 1)


# ---------------------------------------------------------------- loudness

def by_ear(x):
    """The sound as the ear weighs it: rumble counts for less, the middle and top for more (ITU-R BS.1770)."""
    n = x.shape[-1]
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n, 1 / RATE) / 48000)
    shelf = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z ** 2) / (1 - 1.69065929318241 * z + 0.73248077421585 * z ** 2)
    rumble = (1 - 2 * z + z ** 2) / (1 - 1.99004745483398 * z + 0.99007225036621 * z ** 2)
    return np.fft.irfft(np.fft.rfft(x) * np.abs(shelf * rumble), n)


def loudness(x, window=None):
    """Average loudness, or that of the loudest stretch of this many seconds."""
    p = np.atleast_2d(by_ear(np.atleast_2d(x)) ** 2).sum(axis=0)
    if window:
        n = min(int(window * RATE), len(p))
        c = np.cumsum(np.insert(p, 0, 0))
        level = ((c[n:] - c[:-n]) / n).max()
    else:
        level = p.mean()
    return -0.691 + 10 * np.log10(level + 1e-12)


def even_out(x, limit=0.89):
    """Round off the few tallest peaks instead of letting them clip."""
    over = np.abs(x) > limit * 0.7
    y = x.copy()
    y[over] = np.sign(x[over]) * limit * (0.7 + 0.3 * np.tanh((np.abs(x[over]) / limit - 0.7) / 0.3))
    return y


# ---------------------------------------------------------------- short sounds

class Cuts:
    """One recording, cleaned once, ready to be cut up. first and seconds: use only this stretch of it."""

    def __init__(self, folder, name, strength=3.0, first=None, seconds=None):
        self.first = first or 0.0
        self.x = clean(load(fetch(folder, name), 1, first, seconds)[0], strength)

    def cut(self, start, seconds, points=((20, 0),), into=0.004, out=0.10):
        a = int((start - self.first) * RATE)
        return fade(eq(self.x[a:a + int(seconds * RATE)], points), into, out)

    def even(self, *how, speed=1.0, **more):
        """A cut set to the usual loudness, so that layers can be weighed against each other. speed: faster is higher."""
        x = self.cut(*how, **more)
        return usual(x if speed == 1.0 else slower(x, 1 / speed))


def usual(x):
    return x * 10 ** ((SHORT - loudness(x, 0.125)) / 20)


def short_sounds(folder):
    sand, wood, scrub, wade = (Cuts(folder, n) for n in ("sand", "wood", "scrub", "wade"))
    plunge, splash, swim, creak = Cuts(folder, "plunge"), Cuts(folder, "splash"), Cuts(folder, "swim", 2.0), Cuts(folder, "creak")
    on_sand = ((30, -40), (70, -6), (140, 0), (1500, 0), (3000, 3), (7000, 2), (12000, -4))
    on_wood = ((30, -40), (60, -3), (120, 0), (1800, 0), (3500, -4), (8000, -10))
    on_scrub = ((40, -40), (110, -4), (300, 0), (2500, 0), (5000, 2), (10000, 0))
    on_water = ((60, -40), (180, -4), (400, 0), (6000, 0), (11000, -6))
    made = {}
    made["step_sand"] = [sand.cut(a, s, on_sand) for a, s in ((0.80, .34), (1.55, .34), (2.64, .36), (4.86, .36), (6.99, .30), (9.15, .30), (10.03, .32), (15.42, .34))]
    made["step_wood"] = [wood.cut(a, s, on_wood, 0.002) for a, s in ((2.683, .34), (3.953, .34), (6.068, .36), (9.318, .36), (9.885, .34), (5.47, .30), (15.19, .30))]
    made["step_grass"] = [scrub.cut(a, s, on_scrub) for a, s in ((4.62, .34), (6.63, .34), (8.17, .34), (9.68, .34), (14.79, .34), (15.57, .36), (24.73, .32), (2.29, .34))]
    made["step_water"] = [layers(0.46, (wade.cut(a, .42, on_water, 0.003, 0.14), 0, 1.0), (swim.cut(b, .40, on_water, 0.03, 0.22), 0.01, 0.30))
                          for a, b in ((1.93, 4.50), (6.49, 7.95), (15.60, 17.60), (18.46, 24.60), (11.52, 6.10), (19.14, 14.30))]
    made["land_sand"] = [layers(0.60, (slower(sand.cut(a, .42, on_sand), 1.18), 0, 1.0), (thump(62, 0.045), 0, 0.10)) for a in (18.30, 2.64, 0.80)]
    made["land_wood"] = [layers(0.62, (wood.cut(a, .55, on_wood, 0.002, 0.25), 0, 1.0), (thump(70, 0.05), 0, 0.10)) for a in (12.80, 17.77, 9.318)]
    made["splash_big"] = [plunge.cut(a, s, ((30, -30), (60, 0), (5000, 0), (12000, -4)), 0.004, 0.6) for a, s in ((1.035, 1.70), (4.63, 1.60), (7.09, 1.05))]
    made["splash_small"] = [splash.cut(a, s, on_water, 0.05, 0.35) for a, s in ((1.80, .70), (3.30, .80), (6.15, .95), (7.70, .72))]
    under_arm = ((80, -30), (250, 0), (1800, 0), (4500, -7), (12000, -18))
    made["swim"] = [layers(1.05, (swim.cut(a, 1.0, under_arm, 0.25, 0.55), 0, 1.0), (splash.cut(b, .75, on_water, 0.15, 0.40), 0.12, 0.45))
                    for a, b in ((4.40, 2.62), (7.80, 4.20), (6.00, 5.45), (17.48, 9.80), (14.20, 11.20))]
    made["creak"] = [creak.cut(a, s, ((60, -30), (140, 0), (5000, 0)), 0.03, 0.20) for a, s in ((1.42, .95), (3.50, .70), (5.38, 1.10), (7.25, 1.25), (10.86, 1.05))]
    drips = ((8.41, .70), (19.00, .70))
    made["climb"] = [layers(1.0, (swim.cut(a, .55, on_water, 0.05, 0.3), 0, 0.8), (wood.cut(b, .34, on_wood, 0.004), 0.12, 0.5), (wood.cut(c, .36, on_wood, 0.002), 0.46, 0.9), (wade.cut(d, s, on_water, 0.02, 0.4), 0.25, 0.5))
                     for (a, b, c), (d, s) in zip(((4.45, 5.47, 9.318), (17.55, 15.19, 6.068)), drips)]
    return made


def raft_sounds(folder):
    """The hook, building, pockets, needs, the crafting list and the shark."""
    def rec(name, first=None, seconds=None, strength=3.0):
        return Cuts(folder, name, strength, first, seconds)

    cloth, bag, ripple, splash, rope, iron = rec("cloth"), rec("bag"), rec("ripple"), rec("splash"), rec("rope"), rec("iron", 5, 11)
    board, hollow, splinter, limb, chop, padded = rec("board", 0, 14), rec("hollow"), rec("splinter"), rec("limb"), rec("chop"), rec("padded", 2.4, 5.0)
    bowl, blade = rec("bowl"), rec("blade", 2, 20)
    wet = ((120, -40), (350, -4), (700, 0), (6000, 0), (11000, -8))
    timber = ((50, -40), (90, -2), (160, 0), (2500, 0), (5000, -5), (10000, -14))
    torn = ((50, -40), (100, 0), (1500, 1), (4000, -3), (8000, -9), (12000, -18))
    soft = ((90, -40), (200, -3), (400, 0), (2500, 0), (5000, -7), (10000, -18))
    hand = ((250, -40), (450, -6), (800, 0), (3000, 0), (6000, -8), (11000, -20))
    line = ((350, -40), (600, -6), (1000, 0), (2600, 0), (5000, -10), (9000, -24))
    dull = ((40, -40), (70, 0), (300, 0), (900, -8), (2500, -20), (8000, -40))
    air = ((160, -40), (320, -4), (600, 0), (3500, 0), (6000, -6), (12000, -20))
    clink = ((800, -40), (1800, -4), (3000, 0), (6000, -8), (12000, -20))
    made = {}

    # the hook and its line
    whoosh, buckle = rec("whoosh"), rec("buckle", 27, 4)
    made["throw"] = [layers(0.60, (w.even(a, .36, air, 0.03, 0.20, speed=v), 0, 1.0), (cloth.even(b, .32, hand, 0.05, 0.18), 0.12, 0.35), (rope.even(c, .32, line, 0.05, 0.16), 0.14, 0.20), (buckle.even(28.798, .10, clink, 0.002, 0.06, speed=0.85), 0.02, 0.08))
                     for w, a, v, b, c in ((blade, 8.84, .64, 7.80, 1.27), (blade, 11.51, .64, 10.40, 1.90), (whoosh, 9.74, .70, 68.62, 4.40))]
    made["tug"] = [layers(0.44, (x.even(a, s, hand, 0.05, 0.16), 0.02, 0.8), (rope.even(b, .32, line, 0.04, 0.16), 0.03, 0.6), (ripple.even(c, .36, wet, 0.05, 0.2), 0.05, 0.9))
                   for x, a, s, b, c in ((cloth, 7.80, .30, 3.28, 20.60), (bag, 36.87, .24, 1.90, 39.95), (cloth, 4.86, .30, 1.27, 42.85), (cloth, 68.62, .30, 2.36, 32.62))]
    made["catch"] = [layers(0.62, (w.even(a, .50, wet, 0.008, 0.30), 0, 1.0), (iron.even(b, .22, timber, 0.002, 0.16), 0.015, 0.45), (rope.even(c, .30, line, 0.03, 0.16), 0.14, 0.30))
                     for w, a, b, c in ((splash, 4.20, 14.422, 4.46), (ripple, 60.10, 8.145, 1.34), (splash, 9.80, 13.019, 2.40), (ripple, 42.85, 10.565, 1.90))]
    made["knock"] = [layers(0.50, (iron.even(a, .48, timber, 0.002, 0.25), 0, 1.0), (board.even(b, .22, timber, 0.002, 0.14), 0, 0.35), (buckle.even(c, .10, clink, 0.002, 0.06, speed=0.8), 0.012, 0.12))
                     for a, b, c in ((5.776, 4.207, 28.798), (9.279, 6.189, 28.957), (11.742, 7.823, 28.798), (14.422, 5.827, 28.957))]

    # building
    hammer, creak = rec("hammer"), rec("creak")
    def knocks(*hits):
        return layers(hits[-1][0] + 0.30, *[(layers(0.28, (hammer.even(a, .16, timber, 0.002, 0.08), 0, 0.8), (board.even(b, .26, timber, 0.002, 0.16), 0, 0.7)), at, level) for at, a, b, level in hits])
    made["build"] = [knocks((0, 1.833, 2.383, 0.8), (0.21, 6.338, 3.331, 0.9), (0.41, 4.047, 9.361, 1.0)),
                     knocks((0, 4.047, 6.819, 0.9), (0.24, 8.909, 7.823, 1.0)),
                     knocks((0, 8.909, 8.423, 0.75), (0.19, 1.833, 1.134, 0.9), (0.40, 6.338, 1.458, 1.0))]
    made["undo"] = [layers(1.06, (creak.even(a, .38, timber, 0.02, 0.10), 0, 0.8), (splinter.even(b, .40, torn, 0.002, 0.15), 0.29, 0.9), (board.even(c, .36, timber, 0.002, 0.25), at, 0.7))
                    for a, b, c, at in ((10.86, 56.12, 12.609, 0.66), (5.38, 28.99, 4.761, 0.60))]
    made["craft"] = [layers(1.25, (rope.even(a, .70, line, 0.12, 0.10), 0, 0.5), (bag.even(b, .36, hand, 0.10, 0.20), 0.10, 0.6), (bag.even(b, .36, hand, 0.10, 0.20, speed=0.9), 0.36, 0.7), (board.even(c, .22, timber, 0.002, 0.14), 0.72, 0.8), (board.even(d, .26, timber, 0.002, 0.16), 0.93, 1.0))
                     for a, b, c, d in ((2.36, 12.65, 4.761, 12.609), (4.40, 18.05, 7.823, 9.361))]

    # pockets, chest, bottle
    table, drawer, bubble, glug = rec("table", 0, 27), rec("drawer"), rec("bubble"), rec("glug")
    made["pop"] = [layers(0.24, (bag.even(a, .20, soft, 0.006, 0.12), 0, 0.75), (bowl.even(b, .14, soft, 0.002, 0.09, speed=v), 0.012, 0.65))
                   for a, b, v in ((0.256, 10.376, 1.03), (1.059, 19.085, 1.06), (2.282, 6.019, 1.03), (14.49, 0.832, 1.10))]
    made["stow"] = [layers(1.0, (table.even(a, .30, timber, 0.002, 0.2), 0, 0.55), (table.even(b, .26, timber, 0.002, 0.18), 0.15, 0.40), (cloth.even(c, .30, soft, 0.05, 0.18), 0.28, 0.25), (drawer.even(26.858, .45, timber, 0.002, 0.3, speed=v), 0.50, 1.0))
                    for a, b, c, v in ((11.096, 7.703, 69.32, 0.80), (7.703, 4.0, 10.40, 0.72))]
    throat = ((90, -40), (170, -4), (300, 0), (1200, 0), (2400, -10), (5000, -26), (10000, -40))
    made["drink"] = [layers(0.74, *[(layers(0.32, (bubble.even(a, s, throat, 0.015, 0.04, speed=0.72), 0, 1.0), (glug.even(11.404, .12, throat, 0.004, 0.08, speed=0.6), 0.01, 0.35)), at, level) for at, a, s, level in gulps])
                     for gulps in (((0, 9.40, .13, 1.0), (0.42, 8.05, .14, 0.85)), ((0, 9.545, .14, 1.0), (0.40, 10.00, .12, 0.85)))]
    drop = ((250, -40), (500, -3), (800, 0), (3000, 0), (6000, -8), (12000, -24))
    def drips(*falls):
        return layers(falls[-1][0] + 0.14, *[(x.even(a, s, drop, 0.002, s / 2, speed=v), at, level) for at, x, a, s, v, level in falls])
    made["drip"] = [drips((0, ripple, 26.838, .070, 1.0, 0.8), (0.21, ripple, 26.838, .070, 1.25, 0.55), (0.52, ripple, 26.838, .070, 0.85, 1.0)),
                    drips((0, glug, 14.722, .120, 1.35, 1.0), (0.31, bubble, 10.03, .080, 1.05, 0.75))]

    # the spear and the shark: a bite is five or six cracks, close together
    flesh, stick, poles = rec("flesh"), rec("stick"), rec("poles", 22, 18)
    made["stab"] = [blade.even(a, .30, air, 0.015, 0.16, speed=0.85) for a in (2.458, 14.452, 19.968)]
    made["stab_hit"] = [layers(0.62, (flesh.even(a, .42, timber, 0.003, 0.25), 0, 1.0), (padded.even(b, .30, dull, 0.003, 0.2), 0, 0.4), (ripple.even(c, .45, wet, 0.004, 0.28), 0.015, w))
                        for a, b, c, w in ((2.500, 3.150, 60.10, 0.6), (3.397, 5.775, 20.60, 0.8), (4.650, 4.965, 37.35, 0.6))]
    made["hurt"] = [layers(0.62, (padded.even(a, .40, soft, 0.003, 0.25), 0, 1.0), (cloth.even(b, .34, hand, 0.02, 0.2), 0, 0.30), (ripple.even(c, .50, wet, 0.02, 0.3), 0.05, 0.50))
                    for a, b, c in ((4.965, 9.04, 37.35), (5.775, 4.86, 20.60), (3.150, 7.80, 28.10))]
    gnaw = ((60, -40), (110, 0), (1500, 1), (3000, -3), (6000, -12), (10000, -26))
    def crunch(speed, low, water, *cracks):
        return layers(0.62, *[(x.even(a, .22, gnaw, 0.003, 0.15, speed=speed), at, level) for x, a, at, level in cracks],
                      (hollow.even(low, .30, dull, 0.002, 0.2), 0, 0.45), (ripple.even(water, .45, wet, 0.05, 0.28), 0.12, 0.28))
    made["bite"] = [crunch(0.82, 3.402, 60.10, (poles, 38.848, 0, 1.0), (poles, 38.536, 0.04, 0.59), (limb, 5.368, 0.09, 0.53), (stick, 2.728, 0.14, 0.74), (limb, 9.742, 0.20, 0.62), (limb, 15.794, 0.24, 0.57)),
                    crunch(0.75, 3.402, 28.10, (poles, 37.026, 0, 1.0), (limb, 9.828, 0.09, 0.85), (limb, 2.416, 0.16, 0.64), (stick, 5.148, 0.21, 0.61), (limb, 13.162, 0.30, 0.48)),
                    crunch(0.90, 14.882, 60.10, (poles, 25.984, 0, 1.0), (stick, 4.902, 0.07, 0.55), (splinter, 32.466, 0.13, 0.89), (limb, 0.222, 0.19, 0.56), (splinter, 48.568, 0.23, 0.53))]
    made["break"] = [layers(1.40, (poles.even(a, 1.30, torn, 0.003, 0.4), 0, 1.0), (chop.even(23.43, .90, torn, 0.003, 0.35, speed=0.9), at, level), (hollow.even(b, .40, dull, 0.002, 0.25), 0, 0.45), (ripple.even(c, .60, wet, 0.05, 0.35), 0.62, 0.22))
                     for a, at, level, b, c in ((35.49, 0, 0.8, 12.083, 37.35), (24.14, 0.16, 0.9, 2.687, 60.10))]
    made["fin"] = [layers(1.30, (ripple.even(a, .95, wet, 0.10, 0.45, speed=0.8), 0, 1.0), (ripple.even(b, .75, wet, 0.20, 0.4, speed=0.6), 0.03, 0.5))
                   for a, b in ((70.7, 56.15), (60.5, 36.2), (53.9, 59.3))]

    # the crafting list and the goals
    bell, paper = rec("bell", 0, 4.4), rec("paper", 9.8, 14)
    ring = bell.even(0.622, 1.5, ((300, -40), (560, 0), (720, 0), (1000, -6), (1400, -9), (2300, -16), (4000, -30), (9000, -50)), 0.006, 0.6, speed=0.9)
    made["done"] = [ring * np.exp(-np.arange(len(ring)) / RATE / 0.34)]
    sheet = ((150, -40), (300, -4), (600, 0), (3000, 0), (6000, -4), (10000, -10), (15000, -24))
    made["page"] = [layers(0.42, (paper.even(a, .36, sheet, 0.03, 0.18), 0, 0.9), (bag.even(b, .36, sheet, 0.03, 0.18), 0.02, 0.6)) for a, b in ((20.50, 12.65), (12.40, 18.05))]
    made["tick"] = [layers(0.16, (bowl.even(a, .10, soft, 0.002, 0.06, speed=v), 0, 1.0)) for a, v in ((6.019, 1.65), (10.376, 1.60))]
    low = ((60, -40), (110, -6), (220, 0), (400, 3), (900, 0), (2200, -12), (8000, -36))
    made["cant"] = [layers(0.40, (hollow.even(a, .38, low, 0.002, 0.22), 0, 1.0)) for a in (14.882, 9.184)]
    return made


# ---------------------------------------------------------------- loops

def loop(folder, name, start, seconds, points, channels=2, join=3.0, strength=None):
    """A stretch of a recording whose end melts into its beginning, so it can play for ever."""
    path = fetch(folder, name)
    x = load(path, channels, start, seconds + join)
    if strength:
        x = np.array([clean(side, strength, 0.12) for side in x])
    x = eq(x, points)
    n, j = int(seconds * RATE), int(join * RATE)
    t = np.linspace(0, np.pi / 2, j)
    out = x[:, :n].copy()
    out[:, :j] = x[:, :j] * np.sin(t) + x[:, n:n + j] * np.cos(t)
    return out


def noise(n, low, high, soft=0.5, tilt=0.0):
    """Noise between two pitches. It joins up end to end."""
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1e-3)
    lf = np.log2(f)
    shape = f ** tilt / (1 + np.exp(-(lf - np.log2(low)) / soft * 3)) / (1 + np.exp((lf - np.log2(high)) / soft * 3))
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
    return x / np.sqrt(np.mean(x ** 2))


def swell(n, cycles, low, power):
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (c * t + rng.random())) / (i + 1) ** 0.5 for i, c in enumerate(cycles))
    return low + (1 - low) * ((x - x.min()) / (x.max() - x.min())) ** power


def wind():
    n = 32 * RATE
    a, b, c = swell(n, [2, 3, 5], 0.25, 1.3), swell(n, [1, 4, 7], 0.05, 1.6), swell(n, [3, 5, 8], 0.0, 2.2)
    return np.array([noise(n, 110, 380, 0.7, -0.3) * a * 0.7 + noise(n, 380, 1100, 0.7, -0.5) * b * 0.45 + noise(n, 1200, 3600, 0.8, -0.6) * c * 0.12 for _ in range(2)])


def loops(folder):
    return {
        "sea": loop(folder, "pier", 78, 42, ((40, -40), (110, -6), (300, 0), (4000, 0), (9000, -5), (15000, -12))),
        "shore": loop(folder, "beach", 60, 42, ((40, -40), (120, -6), (300, 0), (6000, 0), (14000, -8))),
        "under": loop(folder, "reef", 82, 44, ((20, -30), (45, 0), (300, 3), (3000, 0), (9000, -3))),
        "hull": loop(folder, "boat", 98, 40, ((25, -40), (55, -8), (120, 0), (300, 8), (1000, 14), (3000, 12), (6000, 0)), 1),
        "wind": wind(),
    }


def lantern(on):
    """Two small clinks of metal, and the flame catching or going out."""
    def clink(pitches, decays, levels):
        t = np.arange(int(0.25 * RATE)) / RATE
        return sum(l * np.sin(2 * np.pi * p * t + rng.random()) * np.exp(-t / d) for p, d, l in zip(pitches, decays, levels))
    n = int(0.4 * RATE)
    t = np.arange(n) / RATE
    puff = noise(n, 300, 1600 if on else 900, 0.6, -0.4) * np.clip(t / (0.05 if on else 0.01), 0, 1) * np.exp(-t / 0.09)
    return layers(0.5, (clink([2150, 3380, 5200], [0.030, 0.020, 0.012], [0.5, 0.3, 0.12]), 0.0, 0.6), (clink([1480, 2650], [0.024, 0.016], [0.5, 0.3]), 0.055, 0.8), (puff, 0.07, 0.22 if on else 0.14))


# ---------------------------------------------------------------- writing

def save(folder, title, x, is_loop, quality):
    x = np.atleast_2d(x)
    x = x - x.mean(axis=1, keepdims=True)
    x = even_out(x * 10 ** (((LOOP - loudness(x)) if is_loop else (SHORT - loudness(x, 0.125))) / 20))
    data = (np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(folder, title + ".ogg")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", str(x.shape[0]), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", path], input=data, check=True)
    return "  %-15s %5.2f s  loudness %6.1f  peak %5.1f dB  %4d KB" % (title, x.shape[1] / RATE, loudness(x) if is_loop else loudness(x, 0.125),
                                                                     20 * np.log10(np.abs(x).max()), os.path.getsize(path) // 1024)


def lanterns(_folder):
    return {"lantern": {"on": lantern(True), "off": lantern(False)}}


FAMILIES = {"places": loops, "steps": short_sounds, "raft": raft_sounds, "lantern": lanterns}


def main():
    """A family gives back {name: versions}: a list is numbered from 1, a dictionary has names, anything else is a loop."""
    recordings, folder, wanted = sys.argv[1], sys.argv[2], sys.argv[3:]
    import more_sounds # the sounds of the later stages, which are cut with the tools in this file
    import town_sounds
    families, quality = {**FAMILIES, **more_sounds.FAMILIES, **town_sounds.FAMILIES}, {**more_sounds.QUALITY, **town_sounds.QUALITY}
    for f in (recordings, folder):
        os.makedirs(f, exist_ok=True)
    for family in wanted or families:
        for kind, sounds in families[family](recordings).items():
            named = {"": sounds} if not isinstance(sounds, (list, dict)) else {"_%s" % n: x for n, x in (sounds.items() if isinstance(sounds, dict) else enumerate(sounds, 1))}
            for old in os.listdir(folder):
                if re.fullmatch(re.escape(kind) + r"(_\d+)?\.ogg", old):
                    os.remove(os.path.join(folder, old))
            for end, x in named.items():
                print(save(folder, kind + end, x, end == "", quality.get(kind, 4 if end == "" or family == "lantern" else 5)))


if __name__ == "__main__":
    main()
