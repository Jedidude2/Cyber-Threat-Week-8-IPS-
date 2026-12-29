"""Draw the game's icon: a raft with a red flag in front of the sun. Usage: python make_icon.py <out.png>"""
import math
import sys
from PIL import Image, ImageDraw

N = 1024                      # drawn big, then shrunk so the edges are smooth
INK = (16, 20, 28, 255)


def blob(d, pts, fill, line=26):
    d.polygon(pts, fill=fill)
    d.line(pts + [pts[0], pts[1]], fill=INK, width=line, joint="curve")


im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
back = Image.new("RGBA", (N, N), (0, 0, 0, 0))
b = ImageDraw.Draw(back)
b.rectangle((0, 0, N, N), fill=(120, 178, 196, 255))
b.polygon([(0, 180), (420, 120), (N, 230), (N, 330), (500, 250), (0, 300)], fill=(196, 214, 210, 255))
b.ellipse((560, 210, 900, 550), fill=(250, 198, 92, 255))
b.ellipse((620, 270, 840, 490), fill=(255, 228, 150, 255))
b.rectangle((0, 560, N, N), fill=(18, 106, 116, 255))
for k, (y, c) in enumerate(((640, (22, 128, 134, 255)), (760, (12, 84, 98, 255)), (880, (8, 62, 78, 255)))):
    b.polygon([(x, y + 26 * math.sin(x / 74 + k * 1.7)) for x in range(0, N + 1, 8)] + [(N, N), (0, N)], fill=c)
for x, y, w in ((90, 720, 190), (700, 700, 230), (380, 930, 260), (60, 880, 150)):
    b.line([(x + t * w, y - 16 * math.sin(t * math.pi)) for t in (i / 12 for i in range(13))], fill=(236, 240, 226, 255), width=20)
mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(mask).rounded_rectangle((14, 14, N - 14, N - 14), 200, fill=255)
im.paste(back, (0, 0), mask)
for x in (250, 450, 650):     # drums
    d.rounded_rectangle((x, 690, x + 165, 800), 44, fill=(34, 92, 178, 255), outline=INK, width=26)
blob(d, [(488, 150), (532, 150), (540, 660), (480, 660)], (150, 96, 56, 255))
blob(d, [(532, 168), (800, 208), (742, 292), (812, 372), (532, 356)], (206, 44, 36, 255))
d.line([(505, 190), (232, 640)], fill=INK, width=18)
d.line([(515, 190), (820, 640)], fill=INK, width=18)
blob(d, [(168, 630), (872, 630), (900, 712), (140, 712)], (186, 122, 70, 255))
for x in (300, 440, 584, 724):
    d.line([(x, 636), (x + (x - 520) * 0.05, 706)], fill=INK, width=14)
ImageDraw.Draw(im).rounded_rectangle((14, 14, N - 14, N - 14), 200, outline=INK, width=30)
im.resize((256, 256), Image.LANCZOS).save(sys.argv[1], optimize=True)
