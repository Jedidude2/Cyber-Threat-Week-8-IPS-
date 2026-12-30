"""Make the animals that have a name in the harbour, bigger than their kind and marked by the life they have had.
They are the sharks from make_dangers.py with other fins, more scars and what is stuck in them.

Usage:  python make_hunt.py <game folder> [name ...] [--look folder]
"""
import sys
import numpy as np
from make_dangers import hammerhead, tiger_shark
from shark_kit import FIN, INK, bite_scar, look, on_skin, save, scar, smooth


def swap(f, title, root, tip, **more):
    """Another fin in the place of one of the shark's own."""
    old = next(i for i, fin in enumerate(f.fins) if fin.name == title)
    f.foil(title, root=root, tip=tip, **more)
    new = f.fins.pop()
    f.fins[old] = new


def old_rags():
    """A tiger shark of more than five metres. Her back fin hangs in rags, and there is half a century of old wounds on her."""
    f = tiger_shark()
    f.name, f.long = "old_rags", 5.32
    swap(f, "dorsal", root=[(.288, .086), (.395, .078)],
         tip=[(.386, .1600), (.3780, .1655), (.3860, .1560), (.3700, .1290), (.3960, .1420), (.3990, .1330), (.3760, .1130), (.4060, .1190), (.4080, .1100), (.3900, .0960), (.4190, .0830)],
         thick=.0085, cols=22, rows=7, size=(230, 170), curl=[(0, .11), (.4, .02), (1, 0)])
    swap(f, "low lobe", root=[(.738, -.0165), (.785, -.0055)],
         tip=[(.804, -.0800), (.8000, -.0700), (.8160, -.0700), (.8170, -.0540), (.8080, -.0400), (.8190, -.0200), (.826, .0060)],
         thick=.0070, cols=12, rows=5, size=(170, 170), kind=f.fins[next(i for i, q in enumerate(f.fins) if q.name == "low lobe")].kind, curl=[(0, -.08), (1, 0)])
    plain = f.paint

    def paint(p):
        plain(p)
        if p.part != "body":
            return
        # three long lines along her side, from the pump platform's steel, and what a rope has left behind her gills
        for pts in ([(.232, .046), (.30, .034), (.372, .040), (.43, .030)], [(.240, .030), (.31, .018), (.38, .024), (.42, .016)], [(.262, .014), (.32, .004), (.37, .008)]):
            scar(p, pts, .0050)
        scar(p, [(.215, .070), (.222, .030), (.219, -.010), (.226, -.040)], .0060, (.80, .66, .60))
        bite_scar(p, .560, .012, r=.030, turn=.2)
        bite_scar(p, .330, -.026, r=.026, turn=1.1)
        scar(p, [(.030, .024), (.052, .034), (.078, .046), (.092, .060)], .0046)
        scar(p, [(.046, .014), (.070, .010), (.090, .016)], .0034)
        # round the old iron, high on her back
        on_skin(p, lambda q: q.shape([(.442, .052), (.452, .062), (.464, .060), (.468, .048), (.458, .040), (.446, .042)], (.46, .27, .24), 0))
        scar(p, [(.436, .050), (.450, .068), (.470, .062), (.476, .046)], .0036)
    f.paint = paint
    return f


def carpenter():
    """A great hammerhead of nearly six metres, with a piece out of his tall fin and the broken spines of a hundred rays in his jaw."""
    f = hammerhead()
    f.name, f.long = "carpenter", 5.80
    swap(f, "dorsal", root=[(.226, .0770), (.318, .0760)],
         tip=[(.338, .2360), (.3390, .2180), (.3335, .1960), (.3060, .1880), (.3020, .1700), (.3250, .1560), (.3260, .1350), (.3310, .1000), (.3460, .0740)],
         thick=.0095, cols=16, rows=9, size=(230, 200), curl=[(0, .13), (.4, .05), (1, 0)])
    plain = f.paint

    def paint(p):
        plain(p)
        if p.part != "body":
            return
        for i in range(5):                                          # where the rays have hit him, round the mouth and on the cheeks
            x = .066 + .014 * i
            scar(p, [(x, -.012 - .003 * (i % 2)), (x + .007, -.020 - .004 * (i % 3)), (x + .010, -.030)], .0026)
        for pts in ([(.150, .040), (.19, .030), (.236, .034)], [(.158, .026), (.20, .015), (.240, .019)]):
            scar(p, pts, .0044)
        bite_scar(p, .470, .010, r=.024, turn=.7)
        p.fill((.93, .92, .88), smooth(.20, .02, np.hypot(p.wx - .372, (p.wy - .052) * 1.4) / .06) * .30)
    f.paint = paint
    return f


ALL = [old_rags, carpenter]

if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    folder = sys.argv[sys.argv.index("--look") + 1] if "--look" in sys.argv else None
    names = [a for a in args[1:] if a != folder]
    for make in ALL:
        if not names or make.__name__ in names:
            animal = make()
            art = save(animal, args[0])
            if folder:
                look(animal, art, f"{folder}/{animal.name}.png")
