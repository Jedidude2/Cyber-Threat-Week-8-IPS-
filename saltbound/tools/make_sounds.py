"""Cut the game's sounds out of real recordings, clean them up and set how loud they are.

Usage:  python make_sounds.py <folder for the recordings> <output folder>       (needs ffmpeg and curl)

The recordings are fetched from the Internet Archive if they are not in the first folder yet. All of them are free
to use. CREDITS.md says who made them. Only the wind and the lantern are made from scratch.

Every short sound comes out equally loud to the ear, and so does every loop. How loud each one plays is then up to
the game: scripts/player_sounds.gd and scripts/ambience.gd. Loudness here is measured the way broadcasters do it.
"""
import os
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
}


# ---------------------------------------------------------------- getting the recordings

def fetch(folder, name):
    item, title = SOURCES[name]
    for f in sorted(os.listdir(folder)):
        if f.startswith(item + ".") or (title and f == title.replace(" ", "_")):
            return os.path.join(folder, f)
    if title is None:
        listing = subprocess.run(["curl", "-sSf", "-L", "https://archive.org/metadata/%s/files" % item], capture_output=True, text=True, check=True)
        import json
        names = [f["name"] for f in json.loads(listing.stdout)["result"]]
        title = next(n for end in (".flac", ".mp3") for n in names if n.lower().endswith(end))
        path = os.path.join(folder, item + os.path.splitext(title)[1].lower())
    else:
        path = os.path.join(folder, title.replace(" ", "_"))
    subprocess.run(["curl", "-sSf", "-L", "--retry", "3", "-o", path, "https://archive.org/download/%s/%s" % (item, urllib.parse.quote(title))], check=True)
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
    """One recording, cleaned once, ready to be cut up."""

    def __init__(self, folder, name, strength=3.0):
        self.x = clean(load(fetch(folder, name))[0], strength)

    def cut(self, start, seconds, points=((20, 0),), into=0.004, out=0.10):
        a = int(start * RATE)
        return fade(eq(self.x[a:a + int(seconds * RATE)], points), into, out)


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


def main():
    recordings, folder = sys.argv[1:3]
    for f in (recordings, folder):
        os.makedirs(f, exist_ok=True)
    for old in os.listdir(folder):
        if old.endswith(".ogg"):
            os.remove(os.path.join(folder, old))
    for title, x in loops(recordings).items():
        print(save(folder, title, x, True, 4))
    for kind, sounds in short_sounds(recordings).items():
        for i, x in enumerate(sounds, 1):
            print(save(folder, "%s_%d" % (kind, i), x, False, 5))
    for on in (True, False):
        print(save(folder, "lantern_" + ("on" if on else "off"), lantern(on), False, 4))


if __name__ == "__main__":
    main()
