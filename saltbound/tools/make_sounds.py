"""Make every sound in the game from scratch: noise, short tones and a lot of shaping. No recordings.

Usage:  python make_sounds.py <output folder>        (needs ffmpeg to write the .ogg files)
"""
import os
import subprocess
import sys
import numpy as np

RATE = 44100
rng = np.random.default_rng(7)


# ---------------------------------------------------------------- building blocks

def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(n, low, high, soft=0.35, tilt=0.0):
    """Noise between two pitches. It joins up end to end, so it can loop with no click."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    f[0] = 1e-3
    lf = np.log2(f)
    shape = 1 / (1 + np.exp(-(lf - np.log2(low)) / soft * 3)) / (1 + np.exp((lf - np.log2(high)) / soft * 3))
    shape = shape * f ** tilt
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-9)


def slow(n, cycles, low=0.0, power=1.0):
    """A slow swell that repeats exactly over the loop. cycles: list of whole numbers of swells."""
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (c * t + rng.random())) / (i + 1) ** 0.5 for i, c in enumerate(cycles))
    x = (x - x.min()) / (x.max() - x.min())
    return low + (1 - low) * x ** power


def hit(seconds, attack, decay):
    t = t_of(seconds)
    return np.clip(t / max(attack, 1e-4), 0, 1) * np.exp(-np.clip(t - attack, 0, None) / decay)


def ring(seconds, pitches, decays, levels):
    t = t_of(seconds)
    return sum(l * np.sin(2 * np.pi * p * t + rng.random() * 0.6) * np.exp(-t / d) for p, d, l in zip(pitches, decays, levels))


def blip(seconds, start, end, level=1.0):
    """One bubble: a short tone that slides up in pitch."""
    t = t_of(seconds)
    f = start * (end / start) ** (t / seconds)
    return level * np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.6 * np.exp(-t / seconds * 2.2)


def lay(track, x, at, level=1.0, wrap=False):
    i = int(at * RATE)
    if wrap:
        idx = (np.arange(len(x)) + i) % len(track)
        np.add.at(track, idx, x * level)
    else:
        n = min(len(x), len(track) - i)
        if n > 0:
            track[i:i + n] += x[:n] * level


def soften(x, cutoff):
    """Take the edge off: roll away everything above a pitch."""
    n = len(x) * 2
    f = np.fft.rfftfreq(n, 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x, n) / (1 + (f / cutoff) ** 4), n)[:len(x)]


def slosh(seconds, low, high):
    """Water slapping something: noise whose pitch slides."""
    n = int(seconds * RATE)
    a, b = band(n, low, low * 2.2, 0.5), band(n, high, high * 2.2, 0.5)
    t = np.linspace(0, 1, n)
    return (a * (1 - t) + b * t) * np.sin(np.pi * t ** 0.55) ** 1.6


# ---------------------------------------------------------------- loops

def sea():
    n = 24 * RATE
    out = []
    swell = slow(n, [4, 3, 7], 0.45, 1.1)
    for side in range(2):
        low = band(n, 45, 260, 0.6, -0.35) * swell
        mid = band(n, 300, 1100, 0.6, -0.4) * np.roll(swell, int(0.35 * RATE)) ** 1.6 * 0.42
        high = band(n, 1600, 5200, 0.7, -0.5) * np.roll(swell, int(0.6 * RATE)) ** 2.4 * 0.11
        out.append(low * 0.62 + mid + high)
    x = np.array(out)
    for i in range(34):   # little slaps along the hull
        s = slosh(rng.uniform(0.18, 0.5), rng.uniform(220, 420), rng.uniform(420, 900))
        pan, at, level = rng.uniform(0.15, 0.85), rng.uniform(0, 24), rng.uniform(0.25, 0.85)
        lay(x[0], s, at, level * np.sqrt(1 - pan), True); lay(x[1], s, at, level * np.sqrt(pan), True)
    for i in range(26):
        b = blip(rng.uniform(0.03, 0.09), rng.uniform(260, 520), rng.uniform(560, 1150))
        pan, at, level = rng.uniform(0.2, 0.8), rng.uniform(0, 24), rng.uniform(0.12, 0.4)
        lay(x[0], b, at, level * np.sqrt(1 - pan), True); lay(x[1], b, at, level * np.sqrt(pan), True)
    return x


def wind():
    n = 20 * RATE
    out = []
    a, b, c = slow(n, [2, 3, 5], 0.2, 1.3), slow(n, [1, 4, 7], 0.1, 1.6), slow(n, [3, 5, 8], 0.0, 2.2)
    for side in range(2):
        out.append(band(n, 90, 320, 0.5, -0.4) * a + band(n, 330, 720, 0.35, -0.2) * b * 0.42 + band(n, 800, 1500, 0.3) * c * 0.10)
    return np.array(out)


def shore():
    """Waves running up a beach, one after another, then hissing back down."""
    seconds = 21.0
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    x = band(n, 60, 300, 0.6, -0.3) * 0.12
    rumble, wash, fizz = band(n, 70, 380, 0.5, -0.3), band(n, 420, 2200, 0.6, -0.45), band(n, 2600, 8500, 0.6, -0.5)
    for at, size in ((0.8, 1.0), (6.4, 0.72), (11.2, 0.92), (16.6, 0.62)):
        d = (t - at) % seconds
        up = np.clip(d / 1.1, 0, 1) ** 2
        x += size * (rumble * up * np.exp(-np.clip(d - 1.1, 0, None) / 0.8) * 0.75
                     + wash * np.clip((d - 0.5) / 1.2, 0, 1) ** 1.5 * np.exp(-np.clip(d - 1.7, 0, None) / 1.0) * 0.62
                     + fizz * np.clip((d - 1.2) / 1.0, 0, 1) * np.exp(-np.clip(d - 2.2, 0, None) / 1.25) * 0.26)
    return x[None]


def under():
    n = 18 * RATE
    out = np.array([band(n, 32, 150, 0.5, -0.5) * slow(n, [2, 3, 5], 0.5) + band(n, 180, 420, 0.4, -0.5) * slow(n, [1, 4], 0.1, 2) * 0.16 for _ in range(2)])
    for i in range(420):   # the crackle of a living reef: tiny snapping shrimp
        c = band(256, 2200, 7000, 0.4) * np.exp(-np.arange(256) / 26.0)
        pan, at, level = rng.random(), rng.uniform(0, 18), rng.uniform(0.01, 0.055)
        lay(out[0], c, at, level * np.sqrt(1 - pan), True); lay(out[1], c, at, level * np.sqrt(pan), True)
    for i in range(7):     # a string of bubbles now and then
        at, pan = rng.uniform(0, 18), rng.uniform(0.2, 0.8)
        for k in range(rng.integers(3, 8)):
            b = blip(rng.uniform(0.04, 0.10), rng.uniform(240, 420), rng.uniform(500, 900))
            lay(out[0], b, at, 0.35 * np.sqrt(1 - pan), True); lay(out[1], b, at, 0.35 * np.sqrt(pan), True)
            at += rng.uniform(0.05, 0.14)
    return out


# ---------------------------------------------------------------- short sounds

def step_wood(force=1.0):
    x = np.zeros(int(0.42 * RATE))
    p = rng.uniform(0.9, 1.12)
    for at, level in ((0.0, 1.0), (rng.uniform(0.075, 0.105), rng.uniform(0.28, 0.42))):
        t = t_of(0.3)
        thump = np.sin(2 * np.pi * np.cumsum(72 * p + 85 * np.exp(-t / 0.018)) / RATE) * np.exp(-t / (0.050 * force))
        board = ring(0.3, [228 * p, 412 * p, 655 * p, 1120 * p], [0.040, 0.028, 0.020, 0.010], [0.42, 0.26, 0.15, 0.09])
        tick = band(len(t), 1200, 4200, 0.5) * hit(0.3, 0.0008, 0.0045) * 0.16
        scuff = band(len(t), 900, 3600, 0.6, -0.3) * hit(0.3, 0.012, 0.030) * 0.045
        lay(x, thump * 0.9 + board + tick + scuff, at, level)
    return soften(x, 5200)


def crunch(seconds, grains, low, high, attack, decay, thump=0.4):
    """Sand or grass: a cloud of tiny grains."""
    x = np.zeros(int((seconds + 0.05) * RATE))
    when = np.minimum(rng.gamma(1.8, decay / 1.8, grains) + rng.random(grains) * attack, seconds)
    for at in when:
        n = rng.integers(60, 200)
        lay(x, band(n, low, high, 0.5) * np.hanning(n), at, rng.uniform(0.2, 1.0) * np.exp(-at / (decay * 2.2)))
    t = t_of(seconds)
    lay(x, np.sin(2 * np.pi * 86 * t) * hit(seconds, 0.006, 0.035), 0.0, thump * np.sqrt(grains) * 0.22)
    return x


def step_water():
    x = np.zeros(int(0.55 * RATE))
    lay(x, band(int(0.5 * RATE), 500, 3400, 0.6, -0.35) * hit(0.5, 0.010, 0.075), 0, 0.8)
    lay(x, slosh(0.32, 300, 800), 0.05, 0.5)
    for i in range(6):
        lay(x, blip(rng.uniform(0.02, 0.05), rng.uniform(400, 900), rng.uniform(900, 1900)), rng.uniform(0.04, 0.32), rng.uniform(0.1, 0.35))
    return x


def splash(big):
    seconds = 1.7 if big else 0.8
    x = np.zeros(int(seconds * RATE))
    n = len(x)
    if big:
        t = t_of(0.5)
        lay(x, np.sin(2 * np.pi * np.cumsum(58 + 70 * np.exp(-t / 0.04)) / RATE) * np.exp(-t / 0.11), 0, 1.5)
    lay(x, band(n, 180, 1500, 0.6, -0.4) * hit(seconds, 0.006, 0.16 if big else 0.07), 0, 1.0)
    lay(x, band(n, 1500, 7000, 0.7, -0.45) * hit(seconds, 0.02, 0.24 if big else 0.10), 0, 0.42)
    lay(x, band(n, 700, 3800, 0.6, -0.4) * hit(seconds, 0.22, 0.34) * (0.6 if big else 0.2), 0, 0.5)
    for i in range(70 if big else 18):   # drops falling back
        at = rng.uniform(0.10, seconds * 0.8)
        lay(x, blip(rng.uniform(0.012, 0.045), rng.uniform(500, 1500), rng.uniform(1200, 3000)), at, rng.uniform(0.05, 0.30) * np.exp(-at * 1.3))
    if big:
        for i in range(12):              # air coming back up
            lay(x, blip(rng.uniform(0.05, 0.12), rng.uniform(150, 300), rng.uniform(320, 600)), rng.uniform(0.18, 1.1), rng.uniform(0.15, 0.4))
    return x


def stroke():
    x = np.zeros(int(0.95 * RATE))
    lay(x, slosh(rng.uniform(0.6, 0.8), 260, 520), 0.0, 0.9)
    lay(x, slosh(0.4, 700, 1500), 0.12, 0.28)
    for i in range(7):
        lay(x, blip(rng.uniform(0.02, 0.06), rng.uniform(300, 700), rng.uniform(700, 1500)), rng.uniform(0.1, 0.7), rng.uniform(0.08, 0.25))
    return x


def creak(seconds, slow_rate, fast_rate, pitch):
    """Timber complaining: it sticks and slips many times a second, and every slip rings the wood."""
    n = int(seconds * RATE)
    pulses = np.zeros(n)
    at = 0.0
    while at < seconds - 0.02:
        u = at / seconds
        rate = slow_rate + (fast_rate - slow_rate) * np.sin(np.pi * u) ** 1.5
        pulses[int(at * RATE)] = rng.uniform(0.6, 1.0) * np.sin(np.pi * min(u * 1.05, 1)) ** 0.7
        at += (1 / rate) * rng.uniform(0.86, 1.14)
    body = ring(0.08, [310 * pitch, 545 * pitch, 890 * pitch, 1480 * pitch, 2150 * pitch], [0.020, 0.014, 0.010, 0.006, 0.004], [0.7, 1.0, 0.7, 0.4, 0.2])
    m = n + len(body)
    x = np.fft.irfft(np.fft.rfft(pulses, m) * np.fft.rfft(body, m), m)[:n]
    return soften(x, 3600)


def climb():
    x = np.zeros(int(0.8 * RATE))
    lay(x, step_wood(), 0.02, 0.6)
    lay(x, step_wood(), 0.40, 0.9)
    lay(x, band(int(0.45 * RATE), 500, 2600, 0.6, -0.3) * hit(0.45, 0.12, 0.10), 0.08, 0.07)
    return x


def lantern(on):
    x = np.zeros(int(0.5 * RATE))
    lay(x, ring(0.25, [2150, 3380, 5200], [0.030, 0.020, 0.012], [0.5, 0.35, 0.2]), 0.0, 0.7)
    lay(x, ring(0.25, [1480, 2650], [0.024, 0.016], [0.5, 0.3]), 0.055, 0.8)
    lay(x, band(int(0.4 * RATE), 300, 1600 if on else 900, 0.6, -0.4) * hit(0.4, 0.05 if on else 0.01, 0.09), 0.07, 0.22 if on else 0.14)
    return x


# ---------------------------------------------------------------- writing

def save(folder, title, x, loop=False, quality=4):
    x = np.atleast_2d(np.asarray(x, float))
    x = x - x.mean(axis=1, keepdims=True)
    if loop:
        x = x / np.sqrt(np.mean(x ** 2)) * 10 ** (-22 / 20)            # loops: same average loudness
        x = np.tanh(x * 1.1) / 1.1
    else:
        fade = int(0.012 * RATE)
        x[:, -fade:] *= np.linspace(1, 0, fade)
        x[:, :32] *= np.linspace(0, 1, 32)
        x = x / np.abs(x).max() * 10 ** (-2 / 20)                      # one-offs: same peak
    data = (np.clip(x.T, -1, 1) * 32767).astype('<i2').tobytes()
    path = os.path.join(folder, title + ".ogg")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", str(x.shape[0]), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", path], input=data, check=True)
    return title, x


def main():
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    for title, make in (("sea", sea), ("wind", wind), ("shore", shore), ("under", under)):
        save(folder, title, make(), True, 3)
    for i in range(1, 6):
        save(folder, f"step_wood_{i}", step_wood())
        save(folder, f"step_sand_{i}", crunch(0.24, 110, 1300, 5200, 0.03, 0.050))
        save(folder, f"step_grass_{i}", crunch(0.30, 90, 2200, 7800, 0.05, 0.070, 0.3))
    for i in range(1, 5):
        save(folder, f"step_water_{i}", step_water())
        save(folder, f"swim_{i}", stroke())
    for i, a in enumerate(((1.3, 17, 52, 0.85), (0.8, 24, 74, 1.1), (1.7, 11, 38, 0.7), (0.6, 30, 96, 1.35), (1.1, 15, 60, 1.0)), 1):
        save(folder, f"creak_{i}", creak(*a))
    for i in range(1, 3):
        save(folder, f"land_wood_{i}", step_wood(1.7))
        save(folder, f"land_sand_{i}", crunch(0.34, 190, 900, 4600, 0.02, 0.075, 0.9))
        save(folder, f"splash_big_{i}", splash(True))
        save(folder, f"splash_small_{i}", splash(False))
        save(folder, f"climb_{i}", climb())
    save(folder, "lantern_on", lantern(True))
    save(folder, "lantern_off", lantern(False))
    files = os.listdir(folder)
    print(len([f for f in files if f.endswith('.ogg')]), "sounds,", sum(os.path.getsize(os.path.join(folder, f)) for f in files if f.endswith('.ogg')) // 1024, "KB")


if __name__ == "__main__":
    main()
