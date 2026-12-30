"""The rattle of cups and lamp glass in a crate that has had a knock. Made from nothing but numbers: each clink is a few high tones
that don't fit together and die away fast, the way they do in glass and china.

Run:  python tools/make_rattle.py       (needs ffmpeg)
"""
import os
import subprocess
import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "audio")


def clink(dice, high, long):
    """One cup against another."""
    t = np.arange(int(RATE * long * 6)) / RATE
    out = np.zeros_like(t)
    for ratio, much in ((1.0, 1.0), (1.47, 0.7), (2.09, 0.55), (2.56, 0.35), (3.39, 0.22)):
        f = high * ratio * dice.uniform(0.985, 1.015)
        if f < 15000:
            out += much * np.sin(2 * np.pi * f * t + dice.uniform(0, 6.28)) * np.exp(-t / (long * dice.uniform(0.6, 1.1) / ratio ** 0.5))
    tap = dice.standard_normal(len(t)) * np.exp(-t / 0.0012) * 0.5
    return out * np.minimum(t / 0.0004, 1.0) + tap


def rattle(seed):
    dice = np.random.default_rng(seed)
    whole = np.zeros(int(RATE * 0.95))
    at = 0.0
    for i in range(dice.integers(7, 11)):
        one = clink(dice, dice.uniform(1500, 3600), dice.uniform(0.022, 0.060)) * dice.uniform(0.35, 1.0) * np.exp(-at * 3.2)
        start = int(at * RATE)
        end = min(start + len(one), len(whole))
        whole[start:end] += one[:end - start]
        at += dice.uniform(0.018, 0.085)
    knock_t = np.arange(int(RATE * 0.12)) / RATE # the crate itself
    whole[:len(knock_t)] += 1.3 * np.sin(2 * np.pi * 172 * knock_t) * np.exp(-knock_t / 0.022)
    whole[-2000:] *= np.linspace(1, 0, 2000)
    return whole / np.abs(whole).max() * 0.55


for i in range(4):
    raw = (rattle(40 + i) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3",
        os.path.join(OUT, "glass_rattle_%d.ogg" % (i + 1))], input=raw, check=True)
    print("glass_rattle_%d" % (i + 1))
