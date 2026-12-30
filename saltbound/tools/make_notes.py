"""The paper that notes about jobs are written on, one sort for each of the people who write them, and what they look like from
far off, pinned to the board.

  notes.webp         four sheets, 2 x 2: an order pad (top left), brown card (top right), squared paper (bottom left), a letterhead (bottom right)
  notes_pinned.webp  three notes with writing too small to read, side by side, and a fourth, blank, for one that has gone

Run:  python tools/make_notes.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "textures")
N = 512
dice = np.random.default_rng(11)


def noise(size, soft):
    n = gaussian_filter(dice.standard_normal((size, size)), soft, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def sheet(base, rough=1.0, torn=(0, 0, 0, 0), inset=10):
    """A bit of paper with worn edges. torn: how ragged the top, right, bottom and left edges are, 0 to 1."""
    paper = np.ones((N, N, 3)) * np.array(base)
    paper += (noise(N, 1.0) * 0.010 + noise(N, 6) * 0.014 + noise(N, 40) * 0.028)[..., None] * rough
    y, x = np.mgrid[0:N, 0:N].astype(float)
    alpha = np.ones((N, N))
    lines = []
    for side, how in enumerate(torn):
        wander = gaussian_filter(dice.standard_normal(N), 14, mode="nearest") * 26 * how + gaussian_filter(dice.standard_normal(N), 2.2, mode="nearest") * 7 * how
        wander += gaussian_filter(dice.standard_normal(N), 60, mode="nearest") * 22
        edge = inset + np.clip(wander, -inset + 2, 26)
        d = [y - edge[None, :], (N - 1 - x) - edge[:, None], (N - 1 - y) - edge[None, :], x - edge[:, None]][side]
        lines.append(d)
    d = np.minimum.reduce(lines)
    alpha = np.clip(d + 0.5, 0, 1)
    worn = np.exp(-np.clip(d, 0, None) / 16.0)
    paper *= (1 - 0.16 * worn)[..., None] * np.array([1.0, 0.985, 0.95]) ** worn[..., None]
    rim = np.clip(1.0 - np.abs(d - 2.0) / 2.6, 0, 1)
    paper = paper * (1 - rim[..., None] * 0.80) + np.array([0.10, 0.08, 0.07]) * rim[..., None] * 0.80
    return paper, alpha, d


def draw_on(paper, draw_it, strength=1.0, soft=0.6):
    """Lets PIL draw dark on white, and puts that on the paper as ink."""
    big = Image.new("RGB", (N * 2, N * 2), "white")
    draw_it(ImageDraw.Draw(big))
    ink = np.asarray(big.resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(soft)), float) / 255.0
    return paper * (1 - strength + strength * ink)


def stain(paper, cx, cy, r, colour, how=0.35, ring=True):
    y, x = np.mgrid[0:N, 0:N].astype(float)
    far = np.hypot(x - cx, y - cy) + noise(N, 9) * r * 0.05
    a = np.clip(1 - np.abs(far - r) / (r * 0.10), 0, 1) if ring else np.clip((r - far) / (r * 0.35), 0, 1)
    if ring:
        a = np.maximum(a * (0.5 + 0.5 * np.clip(noise(N, 24), -1, 1)), np.clip((r - far) / r, 0, 1) * 0.10)
    return paper * (1 - (a * how)[..., None] * (1 - np.array(colour)))


def folds(paper, at_x, at_y):
    y, x = np.mgrid[0:N, 0:N].astype(float)
    for line, where in [(x, w) for w in at_x] + [(y, w) for w in at_y]:
        off = line - where - noise(N, 30) * 1.2
        paper = paper * (1 - 0.10 * np.exp(-(off / 1.6) ** 2) + 0.06 * np.exp(-((off - 4) / 3.0) ** 2))[..., None]
    return paper


def pad():
    paper, a, _ = sheet((0.965, 0.925, 0.80), torn=(0.9, 0.05, 0.05, 0.05))
    def ruled(d):
        for i in range(20):
            d.line([(16, 150 + i * 46), (1010, 150 + i * 46 + 2)], fill=(168, 196, 214), width=3)
        d.line([(120, 40), (118, 1000)], fill=(226, 160, 150), width=3)
        for i in range(14): # the holes it was torn off by
            d.ellipse([(50 + i * 70, 26), (70 + i * 70, 46)], fill=(120, 100, 86))
    paper = draw_on(paper, ruled, 0.75)
    paper = stain(paper, 408, 420, 58, (0.72, 0.52, 0.28), 0.5)
    paper = stain(paper, 150, 455, 30, (0.86, 0.74, 0.46), 0.6, ring=False) # fish oil
    return folds(paper, [], [258]), a


def card():
    paper, a, d = sheet((0.74, 0.615, 0.44), rough=1.9, torn=(0.25, 0.9, 0.5, 0.3))
    y, x = np.mgrid[0:N, 0:N].astype(float)
    paper *= (1 + 0.022 * np.sin(y * 0.62 + noise(N, 50) * 0.6))[..., None] # the ribs inside it
    flecks = np.clip(noise(N, 0.8) - 2.3, 0, 1)
    paper *= (1 - flecks * 0.5)[..., None]
    def print_(d):
        for i, h in enumerate((150, 118, 86)): # this way up
            d.line([(866, 880 - i * 0), (866, 880 - 150)], fill=(150, 90, 70), width=9)
        for dx in (0, 74):
            d.line([(830 + dx, 900), (830 + dx, 760)], fill=(150, 90, 70), width=10)
            d.polygon([(800 + dx, 770), (830 + dx, 712), (860 + dx, 770)], fill=(150, 90, 70))
        d.line([(790, 924), (944, 924)], fill=(150, 90, 70), width=10)
    paper = draw_on(paper, print_, 0.55, 1.2)
    return stain(paper, 90, 440, 70, (0.35, 0.27, 0.20), 0.38, ring=False), a


def squared():
    paper, a, _ = sheet((0.93, 0.955, 0.955), torn=(0.05, 0.05, 0.05, 0.75))
    def grid(d):
        for i in range(0, 1024, 37):
            d.line([(i, 0), (i + 2, 1024)], fill=(178, 206, 222), width=2)
            d.line([(0, i), (1024, i + 1)], fill=(178, 206, 222), width=2)
        d.line([(960, 0), (962, 1024)], fill=(232, 176, 170), width=4)
    paper = draw_on(paper, grid, 0.8)
    def smudge(d):
        for i in range(5):
            d.line([(700 + i * 16, 930), (790 + i * 14, 900 - i * 5)], fill=(196, 200, 214), width=15)
    return folds(draw_on(paper, smudge, 0.5, 5.0), [262], []), a


def letterhead():
    paper, a, _ = sheet((0.972, 0.960, 0.915), rough=0.8, torn=(0.02, 0.02, 0.02, 0.02), inset=7)
    def head(d):
        for i, w in enumerate((5, 2)):
            d.line([(70, 146 + i * 12), (954, 146 + i * 12)], fill=(60, 60, 70), width=w)
        cx, cy, r = 512, 84, 44 # an anchor between two ropes
        d.line([(cx, cy - r * 0.5), (cx, cy + r * 0.8)], fill=(50, 50, 62), width=8)
        d.ellipse([(cx - 11, cy - r * 0.86), (cx + 11, cy - r * 0.40)], outline=(50, 50, 62), width=6)
        d.line([(cx - 24, cy - r * 0.16), (cx + 24, cy - r * 0.16)], fill=(50, 50, 62), width=7)
        d.arc([(cx - 38, cy - 30), (cx + 38, cy + r * 0.84)], 20, 160, fill=(50, 50, 62), width=8)
        for s in (-1, 1):
            for k in range(9):
                x = cx + s * (70 + k * 34)
                d.arc([(x - 17, cy - 9 + (k % 2) * 4), (x + 17, cy + 13 + (k % 2) * 4)], 0 if k % 2 else 180, 180 if k % 2 else 360, fill=(120, 116, 118), width=5)
    return folds(draw_on(paper, head, 0.92, 0.5), [], [174, 344]), a


def save(name, rgb, alpha=None, quality=88):
    rgb = np.clip(rgb, 0, 1)
    if alpha is not None:
        rgb = np.dstack([rgb, np.clip(alpha, 0, 1)])
    Image.fromarray((rgb * 255).round().astype(np.uint8)).save(os.path.join(OUT, name + ".webp"), quality=quality, method=6)
    print(name, rgb.shape, os.path.getsize(os.path.join(OUT, name + ".webp")) // 1024, "KB")


def scribble(d, x, y, long, ink, high=9, width=4):
    """A line of writing from far off."""
    at = x
    while at < x + long:
        word = dice.uniform(18, 58)
        pts = [(at + t, y + np.sin(t * 0.55 + dice.uniform(0, 6)) * high * dice.uniform(0.3, 1.0)) for t in np.arange(0, word, 5.0)]
        if len(pts) > 1:
            d.line(pts, fill=ink, width=width, joint="curve")
        at += word + 14


def pinned(sheets):
    out = np.zeros((N, N * 2, 3))
    inks = [(60, 34, 84), (26, 30, 32), (22, 66, 128)]
    for i, (paper, a) in enumerate(sheets[:3]):
        ink = inks[i]
        def write(d, ink=ink):
            scribble(d, 90, 130, 640, ink, 20, 12)
            for k in range(6):
                scribble(d, 90, 226 + k * 58, 800 if k < 5 else 420, ink, 11, 6)
            d.rectangle([(80, 620), (560, 940)], outline=ink, width=8)
            for k in range(5):
                x, y = dice.uniform(130, 500), dice.uniform(660, 900)
                r = dice.uniform(14, 44)
                d.ellipse([(x - r, y - r * 0.7), (x + r, y + r * 0.7)], outline=ink, width=6)
            x, y = dice.uniform(180, 460), dice.uniform(690, 870)
            for s in (-1, 1):
                d.line([(x - 24, y - 24 * s), (x + 24, y + 24 * s)], fill=(160, 30, 22), width=13)
            for k in range(3): # what it pays
                d.line([(640 + k * 88, 790), (690 + k * 88, 900)], fill=(160, 30, 22), width=24)
                d.line([(690 + k * 88, 790), (640 + k * 88, 900)], fill=(160, 30, 22), width=20)
        inked = draw_on(paper * a[..., None] + (1 - a[..., None]) * 0.25, write, 1.0, 0.8)
        small = Image.fromarray((np.clip(inked, 0, 1) * 255).astype(np.uint8)).resize((256, 512), Image.LANCZOS)
        out[:, i * 256:(i + 1) * 256] = np.asarray(small, float) / 255
    blank = sheets[3][0] * sheets[3][1][..., None] + (1 - sheets[3][1][..., None]) * 0.25
    out[:, 768:] = np.asarray(Image.fromarray((np.clip(blank, 0, 1) * 255).astype(np.uint8)).resize((256, 512), Image.LANCZOS), float) / 255
    save("notes_pinned", out)


if __name__ == "__main__":
    all_of_them = [pad(), card(), squared(), letterhead()]
    rgb = np.vstack([np.hstack([all_of_them[0][0], all_of_them[1][0]]), np.hstack([all_of_them[2][0], all_of_them[3][0]])])
    alpha = np.vstack([np.hstack([all_of_them[0][1], all_of_them[1][1]]), np.hstack([all_of_them[2][1], all_of_them[3][1]])])
    save("notes", rgb, alpha)
    pinned(all_of_them)
