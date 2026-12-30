"""Measure recordings made by listen.sh the way broadcasters do, and say which are too loud or too quiet.

Usage:  python check_loudness.py <folder of .wav files>
"""
import os
import sys
import wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sounds as m

# What each place should measure. Music on a streaming service is about -14 and speech on television about -24.
# "steady" is the average. "loudest" is the loudest 0.4 seconds, which is how long a sound takes to register fully.
WANTED = {  # place: (steady from, steady to, loudest no more than)
    "raft_still": (-42, -34, -30),
    "raft_walking": (-39, -31, -27),
    "hook": (-39, -30, -26),
    "falling_in": (-36, -24, -21),
    "swimming": (-40, -31, -26),
    "under_water": (-42, -33, -27),
    "waters_edge_still": (-40, -33, -30),
    "sand_walking": (-39, -31, -27),
    "sand_sprinting": (-37, -29, -25),
    "island_still": (-50, -38, -33),
    "jump_and_land": (-42, -30, -25),
    "town_day": (-38, -30, -25),
    "town_walking": (-37, -29, -24),
    "town_night": (-40, -31, -26),
    "in_a_storm": (-33, -25, -17),
    "thunder_above": (-31, -20, -14),
}


def read(path):
    with wave.open(path) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float).reshape(-1, w.getnchannels()).T / 32768
        rate = w.getframerate()
    if rate != m.RATE:
        n = int(x.shape[1] * m.RATE / rate)
        x = np.array([np.interp(np.arange(n) * rate / m.RATE, np.arange(x.shape[1]), side) for side in x])
    return x


def main():
    folder, bad = sys.argv[1], 0
    print("  %-20s %7s %8s %7s" % ("place", "steady", "loudest", "peak"))
    for title in WANTED:
        path = os.path.join(folder, title + ".wav")
        if not os.path.exists(path):
            print("  %-20s missing" % title)
            bad += 1
            continue
        x = read(path)
        steady, loudest, peak = m.loudness(x), m.loudness(x, 0.4), 20 * np.log10(np.abs(x).max() + 1e-9)
        low, high, top = WANTED[title]
        word = "too quiet" if steady < low else "too loud" if steady > high or loudest > top else "ok"
        bad += word != "ok"
        print("  %-20s %7.1f %8.1f %7.1f  %s" % (title, steady, loudest, peak, word))
    print("SOUND LEVELS OK" if not bad else "%d OUT OF RANGE" % bad)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
