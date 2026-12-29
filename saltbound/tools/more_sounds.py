"""The sounds of stages 2, 3 and 4: felling trees, digging, fishing, doors and machines, sailing, diving, weather and animals.

Usage:  python make_sounds.py <folder for the recordings> <output folder> [name ...]      this file is used by that one

Everything is cut from real recordings in the same way as the first sounds. CREDITS.md says where they come from.
Each entry is a list of versions. The numbers are: where to start in the recording, how long, and how loud next to the others.
"""
import numpy as np
import make_sounds as m
from make_sounds import RATE, Cuts, fade, eq, layers, slower, thump, usual

m.SOURCES.update({
    # felling trees, logs, digging
    "axe": ("SSE_Library_WOOD", "IMPACT/WOODImpt_Two people chopping a tree with axes_CS_USC.wav"),
    "thud": ("Red_Library_Tools", "R15-11-Axe Thuds.wav"),
    "anvil": ("SSE_Library_METAL", "IMPACT/METLImpt_Blacksmith hitting anvil with hammer; two_CS_USC.wav"),
    "golf": ("Red_Library_Sports", "R15-01-Golf Swings.wav"),
    "gate": ("Red_Library_Creaks", "R26-05-Very Large Door Creaks.wav"),
    "groan": ("Red_Library_Creaks", "R29-47-Giant Door Creaks and Rattles.wav"),
    "felled": ("Red_Library_Nature_Rain", "R22-33-Tree Falls and Hits Ground.wav"),
    "timber": ("Red_Library_Nature_Rain", "R22-44-Tree Falls and Hits Ground.wav"),
    "twigs": ("Red_Library_Foley_Props_3", "R22-38-Crush Leaves and Twigs.wav"),
    "leaves": ("Red_Library_Footsteps_2", "R10-44-Footsteps in Leaves.wav"),
    "snow": ("SSE_Library_SNOW", "IMPACT/SNOWImpt_Body falls in hard snow_CS_USC.wav"),
    "beam": ("Red_Library_Foley_Props_3", "R26-06-Large Wood Object Put onto Wood Floor.wav"),
    "shovel": ("Red_Library_Tools", "R08-57-Digging with Shovel.wav"),
    "rustle": ("Red_Library_Foley_Props_2", "R18-06-Straw or Brush Rattles and Crackles.wav"),
    "spade": ("Red_Library_Tools", "R17-56-Metal Shovel.wav"),
    "stakes": ("Red_Library_Tools", "R28-41-Hammer Metal Stakes or Nails.wav"),
    "heave": ("Red_Library_Foley_Props_5", "R30-08-Big Wooden Scrape and Quick Movement.wav"),
    "sawing": ("Red_Library_Foley_Props_3", "R23-26-Sawing Sound.wav"),
    "latch": ("Red_Library_Machines_2", "R18-26-Open and Close Latches on Wooden Case.wav"),
    "ram": ("SSE_Library_WOOD", "IMPACT/WOODImpt_Battering ram bangs against heavy door_CS_USC.wav"),
    # fishing. People talk at the start of the tub, the whip and the bubbling
    "ratchet": ("Red_Library_Tools", "R18-01-Large Ratchet Turn and Spin.wav"),
    "spool": ("Red_Library_Machines_2", "R18-19-Fishing Reel Spins.wav"),
    "twang": ("Red_Library_Crashes", "R27-15-String Twang - Wood Crash.wav"),
    "tub": ("Red_Library_Water_2", "R27-11-Water Splash Into and Out of Tub..wav"),
    "claps": ("SSE_Library_ANIMALS", "AQUATIC/ANMLAqua_Seal call and flipper claps_CS_USC.wav"),
    "pail": ("Red_Library_Footsteps_4", "R11-47-Footsteps and Metal Bucket Drop.wav"),
    "bubbling": ("Red_Library_Water_2", "R23-30-Water Bubbling.wav"),
    "straw": ("Red_Library_Water_2", "R25-04-Blow Bubbles with Straw.wav"),
    "door": ("Red_Library_Creaks", "R09-15-Creaky Door.wav"),
    "crack": ("Red_Library_Weapons_Misc", "R24-10-Whip Cracks.wav"),
    # doors, metal, the generator and the radio
    "stairs": ("Red_Library_Footsteps_2", "R10-56-Footsteps on Metal Staircase.wav"),
    "jail": ("SSE_Library_DOORS", "PRISON/DOORPrisn_Jail door squeak; could be other large door_CS_USC.wav"),
    "slam": ("Red_Library_Doors", "R09-01-Metal Door Slam.wav"),
    "bang": ("Red_Library_Impacts", "R19-29-Banging, Open and Close Large Metal Door.wav"),
    "girders": ("SSE_Library_METAL", "MOVEMENT/METLMvmt-GIRDERS_Steel girders wrench and tear; creaking metal_CS_USC.wav"),
    "sunk": ("SSE_Library_AMBIENCE", "UNDERWATER/AMBUndwtr_Underwater metal clanking_CS_USC.wav"),
    "lights": ("SSE_Library_MECHANICAL", "SWITCH/MECHSwtch_Footsteps; turning off several light switches_CS_USC.wav"),
    "recorder": ("Red_Library_Machines_2", "R19-49-Old Tape Recorder On and Off.wav"),
    "arcs": ("SSE_Library_ELECTRICITY", "ARC/ELECArc_Electrical arcing and sparking_CS_USC.wav"),
    "zap": ("SSE_Library_ELECTRICITY", "ARC/ELECArc_Electrical arcs; arcing metal vibration squeals_CS_USC.wav"),
    "portable": ("aporee_55258_63151", None),   # a small generator in a field, Missouri
    "humming": ("SSE_Library_ELECTRICITY", "BUZZ & HUM/ELECBuzz_Tesla coil hum_CHS_USC.wav"),
    "shortwave": ("SSE_Library_COMMUNICATIONS", "STATIC/COMStatic_Shortwave radio with electrical noises &_CS_USC.wav"),
    "tuner": ("Red_Library_Communications", "R18-23-Shortwave Radio Tunes Randomly.wav"),
    "squeal": ("Red_Library_Metal", "R16-29-Squeaky Wheel.wav"),
    "scraping": ("Red_Library_Metal", "R04-50-Metal Scraping.wav"),
    # sailing and diving. Someone talks at the start of the oar, the tarp and the big creaks, and again after 38 seconds of those
    "flapping": ("Red_Library_Foley_Props_3", "R26-10-Shaking Heavy Cloth.wav"),
    "tarp": ("Red_Library_Foley_Props_3", "R24-18-Tent or Tarp Whoosh.wav"),
    "flutter": ("Red_Library_Foley_Props_5", "R27-32-Heavy Cloth Fluttering or Torch.wav"),
    "bow": ("SSE_Library_BOATS", "BOW WASH/BOATWash_Excursion boat with water surges on bow;_CS_USC.wav"),
    "hauled": ("Red_Library_Foley_Props_1", "R10-52-Large Object Dragged on Ground.wav"),
    "dragged": ("Red_Library_Foley_Props_3", "R26-07-Large Wooden Object Dragged on Wood Floor.wav"),
    "bigcreak": ("Red_Library_Foley_Props_3", "R22-45-Big Wood Creaks.wav"),
    "oar": ("Red_Library_Water_2", "R23-38-Oar Splash.wav"),
    "cable": ("SSE_Library_BOATS", "MECHANISM/BOATMech_Anchor drops over side of boat_CS_USC.wav"),
    "chains": ("Red_Library_Metal", "R16-33-Chains Dragging.wav"),
    "breath": ("Red_Library_Voices_Men_1", "R15-52-Man Breathing In and Out.wav"),
    "panting": ("Red_Library_Voices_Women", "R15-55-Woman Breathing.wav"),
    "clicks": ("SSE_Library_MECHANICAL", "CLICK/MECHClik_Metal clicks; several takes_CS_USC.wav"),
    "handpump": ("Red_Library_Machines_1", "R16-26-Water Pump.wav"),
    "blast": ("SSE_Library_AIR", "BURST/AIRBrst_Steam or fire extinguisher blasts_CS_USC.wav"),
    "ballast": ("SSE_Library_BOATS", "SUBMARINE/BOATSub_Submarine ballast tubes blowing out quickly;_CS_USC.wav"),
    # animals and weather
    "neargull": ("Red_Library_Animals_Birds", "R01-71-Close up Seagull.wav"),
    "gulls": ("Red_Library_Animals_Birds", "R04-46-Seagulls at Beach.wav"),
    "terns": ("aporee_64534_74477", None),      # Arctic terns on the shore, Svalbard
    "nesting": ("aporee_59157_67885", None),    # red billed gulls on their nests
    "shells": ("Red_Library_Foley_Props_4", "R21-39-Nut Shells Breaking.wav"),
    "crickets": ("Red_Library_Animals_Misc", "R01-42-Night Time Crickets.wav"),
    "chirps": ("Red_Library_Animals_Misc", "R24-14-Cricket Chirps Outside.wav"),
    "roof": ("Red_Library_Nature_Rain", "R30-24-Rain on Roof and Concrete.wav"),
    "searain": ("Red_Library_Nature_Rain", "R30-25-Strange Rain into Water.wav"),
    "farclap": ("SSE_Library_WEATHER", "THUNDER/THUN_Thunderclap; strong; distant; could be explo_CS_USC.wav"),
    "thunderclaps": ("SSE_Library_WEATHER", "THUNDER/THUN_Thunder claps with long ring out; variation_CS_USC.wav"),
    "rolling": ("SSE_Library_WEATHER", "THUNDER/THUN_Thunder; long distant rolling sound_CS_USC.wav"),
    "blustery": ("Red_Library_Nature_Wind", "R22-11-Blustery Wind Loop.wav"),
    "coldwind": ("Red_Library_Nature_Wind", "R03-03-Cold Wind on Ship.wav"),
    "gusts": ("Red_Library_Nature_Rain", "R23-35-Rain with Wind.wav"),
    "rocks": ("aporee_28059_32337", None),      # a rocky beach, Sao Vicente
    # spear fishing and what bites back
    "stretch": ("SSE_Library_CARTOON", "STRETCH/TOONStrch_Stretching bow or balloon_CS_USC.wav"),
    "band": ("Red_Library_Foley_Props_3", "R25-13-Pluck Rubber Band.wav"),
    "bigband": ("Red_Library_Foley_Props_3", "R25-15-Pluck Giant Rubber Band.wav"),
    "chisel": ("Red_Library_Tools", "R26-21-Metal Hand Tools on Stone.wav"),
    "heart": ("Red_Library_Voices_Mixed", "R15-45-Heart Beat.wav"),
    "zipper": ("Red_Library_Machines_2", "R23-47-Zipper being Zipped.wav"),
    "saddle": ("Red_Library_Foley_Props_4", "R26-20-Foley Saddle Leather and Chains.wav"),
    "bigcat": ("SSE_Library_CREATURES", "MONSTER/CREAMnstr_Deep throated growls of a big cat slowed_CS_USC.wav"),
    # benches, fires and the forge
    "match": ("Red_Library_Foley_Props_1", "R16-13-Match Being Struck and Lit.wav"),
    "whoof": ("Red_Library_Fire", "R09-72-Lighting of Torch.wav"),
    "woodfire": ("Red_Library_Fire", "R30-09-Fires Burns Wood and Metal Crackling.wav"),
    "campfire": ("aporee_27776_32009", None),   # a crackling fire, Devon
    "frying": ("frying-pan-01", None),
    "furnace": ("Red_Library_Fire", "R09-60-Furnace Flame.wav"),
    "foundry": ("Red_Library_Ambience_3", "R22-40-Factory Ambience - Large Furnace.wav"),
    "lava": ("SSE_Library_GEOTHERMAL", "LAVA/GEOLava_Scifi lava bubbling_CS_USC.wav"),
    "steam": ("Red_Library_Air_Industry", "R19-37-Steam Hiss.wav"),
    "sliding": ("Red_Library_Footsteps_2", "R10-54-Sliding Footsteps.wav"),
    "cycle": ("SSE_Library_VEHICLES", "BICYCLE/VEHBike_10 speed bicycle; very close_CS_USC.wav"),
    "loom": ("Red_Library_Machines_2", "R18-52-Rhythmic Wooden Machine Clicks.wav"),
    "shuttle": ("Red_Library_Machines_2", "R18-21-Rhythmic Wooden Machine Clicks and Slides.wav"),
    "carousel": ("SSE_Library_MACHINES", "MECHANISM/MACHMech_Merry go round carousel ? take 2 wooden machine_CS_USC.wav"),
    "knife": ("Red_Library_Foley_Props_2", "R19-36-Chopping with Knife.wav"),
    "glassbell": ("SSE_Library_BELLS", "HANDBELL/BELLHand_Glass bell; medium size_CS_USC.wav"),
    # picking things up, wearing them and eating them. Someone talks before and between the takes of the coat
    "boulder": ("SSE_Library_ROCKS", "CRASH & DEBRIS/ROCKCrsh_Heavy stone falling onto stone_CS_USC.wav"),
    "coat": ("Red_Library_Foley_Props_2", "R18-05-Put On and Take Off Coat.wav"),
    "gear": ("Red_Library_Foley_Props_5", "R27-43-Metal Gear Rattles on Army.wav"),
    "chewing": ("Red_Library_Voices_Mixed", "R15-28-Chewing Sounds.wav"),
    # boats that come to trade
    "whistle": ("Red_Library_Bells_Horns_Whistles", "R24-21-Haunting Boat Whistles.wav"),
    "diesel": ("Red_Library_Boats", "R05-51-Large Boat Motor Idling.wav"),
    "dieselboat": ("aporee_58944_67644", None), # a diesel boat, Poland
    "coinbox": ("SSE_Library_COMMUNICATIONS", "TELEPHONE/COMTelph_Coin return from pay telephone_CS_USC.wav"),
    "guitars": ("loc-jukebox-11821-hawaiian-waltz-medley", None),
    "frog": ("Red_Library_Animals_Misc", "R01-47-Frog Ribbets.wav"),
})

QUALITY = {"radio_music": 1, "furnace": 2, "engine_run": 2, "engine_idle": 2, "sizzle": 2, "fire": 3, "rain": 2, "rain_sea": 2, "wind_strong": 2, "waves_rocks": 2, "hull_run": 2, "colony": 2, "thunder": 3} # name: how finely a sound is stored, where the usual (4 for loops, 5 for short ones) would only make the game bigger

_recs = {}


def recording(folder):
    """Gives back a function that opens a recording once and keeps it, cleaned, for every sound that is cut from it."""
    def rec(name, first=None, seconds=None, strength=3.0):
        key = (folder, name, first, seconds, strength)
        if key not in _recs:
            _recs[key] = Cuts(folder, name, strength, first, seconds)
        return _recs[key]
    return rec


def shaped(x, *points):
    """Turn a sound up and down over its length. points: (part of the way through, loudness from 0 to 1)."""
    at, level = zip(*points)
    return x * np.interp(np.linspace(0, 1, len(x)), at, level)


def ringing(x, decay):
    """Let a sound die away in about this many seconds."""
    return x * np.exp(-np.arange(len(x)) / RATE / decay)


def mix(seconds, *parts):
    """Layers with a soft end, so that nothing is cut off."""
    return fade(layers(seconds, *parts), 0.0004, min(0.30, seconds * 0.2))


def around(seconds, *parts):
    """Layers on a ring: what runs past the end comes in again at the start, so the loop has no seam."""
    out = np.zeros(int(seconds * RATE))
    for x, when, level in parts:
        np.add.at(out, (int(when * RATE) + np.arange(len(x))) % len(out), x * level)
    return out


def endless(x, join=0.5):
    """Melt the end of a stretch into its beginning, so that it can play for ever."""
    j = int(join * RATE)
    n, t = len(x) - j, np.linspace(0, np.pi / 2, j)
    out = x[:n].copy()
    out[:j] = x[:j] * np.sin(t) + x[n:] * np.cos(t)
    return out


def settled(x, much=0.5, seconds=0.6):
    """Bring the loud and the quiet stretches of a loop nearer to each other, so that nothing in it stands out each time round."""
    n = len(x)
    round_it = np.exp(-0.5 * (np.minimum(np.arange(n), n - np.arange(n)) / (seconds * RATE / 2)) ** 2)
    level = np.sqrt(np.maximum(np.fft.irfft(np.fft.rfft(m.by_ear(x) ** 2) * np.fft.rfft(round_it / round_it.sum()), n), 1e-12))
    return x * (level / np.sqrt(np.mean(level ** 2))) ** -much


def revving(x, seconds, *points):
    """Play a sound at a changing speed. points: (part of the way through, speed), so an engine can start, race or die."""
    at, speed = zip(*points)
    place = np.cumsum(np.interp(np.linspace(0, 1, int(seconds * RATE)), at, speed))
    return np.interp(place, np.arange(len(x)), x, right=0.0)


# how each family is toned. The pairs are (pitch, decibels)
BITE = ((60, -40), (110, -3), (200, 0), (2500, 1), (6000, 1), (9000, -4), (13000, -16))
BODY = ((45, -40), (80, 0), (300, 1), (900, 0), (2000, -6), (5000, -16), (10000, -34))
BLADE = ((1200, -40), (2200, -3), (3200, 0), (7000, 0), (10000, -6), (15000, -24))
CHIPS = ((500, -40), (1200, -4), (2500, 0), (7000, 0), (12000, -12))
WOODEN = ((50, -40), (90, -2), (160, 0), (2500, 0), (5000, -4), (10000, -14))
LOW = ((28, -40), (45, 0), (160, 0), (400, -8), (1200, -24), (5000, -40))
LEAFY = ((250, -40), (600, -4), (1200, 0), (7000, 0), (11000, -5), (15000, -18))
AIR = ((90, -40), (200, -3), (450, 0), (2500, 0), (6000, -8), (12000, -24))
SANDY = ((150, -40), (400, -4), (900, 0), (6000, 0), (12000, -8))


def trees(folder):
    """Swinging, biting in, the trunk giving way, the fall, and what is left on the ground."""
    rec = recording(folder)
    axe, thud, anvil, blade = rec("axe"), rec("thud"), rec("anvil", 10, 5), rec("blade", 2, 20)
    golf = rec("golf")
    splinter, limb, poles = rec("splinter"), rec("limb"), rec("poles", 22, 32)
    ram, beam, heave, rustle = rec("ram"), rec("beam"), rec("heave"), rec("rustle")
    gate, groan, felled, timber = rec("gate"), rec("groan", 7, 36), rec("felled", 4.8, 20), rec("timber", 7.4, 19)
    twigs, leaves, snow, cloth, sand = rec("twigs", 4.5, 12.8), rec("leaves"), rec("snow", 3.6, 22), rec("cloth"), rec("sand")
    made = {}

    whoosh = ((130, -40), (260, -8), (500, 0), (2600, 0), (6000, -6), (12000, -22))
    made["axe_swing"] = [mix(0.50, (x.even(a, s, whoosh, 0.05, 0.16, speed=v), 0, 1.0), (cloth.even(b, .34, ((250, -40), (500, -4), (900, 0), (2500, -2), (6000, -14)), 0.08, 0.18), 0.02, 0.30))
                         for x, a, s, v, b in ((golf, 11.91, .36, .70, 7.80), (blade, 14.40, .36, .66, 10.40), (golf, 18.12, .42, .76, 68.62))]

    def chop(hit, body, ring, chips, weight=0.10):
        return mix(0.60, (axe.even(hit, .17, BITE, 0.001, 0.10), 0.004, 1.0), (thud.even(body, .30, BODY, 0.002, 0.2), 0.004, 0.62),
                      (ringing(anvil.even(ring, .5, BLADE, 0.002, 0.2), 0.10), 0.006, 0.24), (axe.even(chips, .36, CHIPS, 0.02, 0.18), 0.12, 0.12), (thump(82, 0.035), 0.002, weight))
    made["chop"] = [chop(*h) for h in ((0.611, 7.549, 10.479, 0.74), (1.780, 9.261, 12.597, 1.90), (3.062, 10.851, 13.099, 3.20), (4.761, 7.549, 11.849, 4.90), (7.642, 9.261, 10.479, 7.74), (14.647, 10.851, 12.597, 14.72))]

    def deep(hit, body, crack, chips, give, late):
        return mix(1.0, (axe.even(hit, .17, BITE, 0.001, 0.10), 0.004, 0.9), (thud.even(body, .42, BODY, 0.002, 0.28, speed=0.82), 0.004, 0.95), (limb.even(crack, .34, CHIPS, 0.004, 0.2, speed=0.8), 0.03, 0.30),
                   (ringing(anvil.even(10.479, .5, BLADE, 0.002, 0.2), 0.08), 0.006, 0.12), (ram.even(2.22, .5, LOW, 0.003, 0.3), 0, 0.30), (thump(58, 0.06), 0.002, 0.20), (axe.even(chips, .36, CHIPS, 0.02, 0.18), 0.16, 0.14),
                   (gate.even(give, .50, WOODEN, 0.06, 0.2, speed=0.8), late, 0.17))
    made["chop_deep"] = [deep(*h) for h in ((10.497, 1.530, 3.23, 10.62, 5.98, .26), (15.480, 4.781, 9.75, 15.60, 34.55, .30), (9.338, 9.261, 12.95, 9.46, 58.00, .22))]

    # it groans and grows: slow slips of the wood, deeper than any door, over a low moan of the whole trunk
    slips = ((60, -40), (120, 0), (300, 2), (1200, 0), (3500, -2), (8000, -10))
    moan = ((45, -40), (80, 0), (350, 0), (900, -8), (2500, -22), (6000, -40))
    def creaking(at, long, speed, other, low, ticks):
        whole = long / speed
        return mix(whole + 0.30, (shaped(gate.even(at, long, slips, 0.10, 0.25, speed=speed), (0, .3), (.45, .65), (.8, 1), (1, 1)), 0, 1.0),
                   (shaped(gate.even(other, long * .62, slips, 0.15, 0.3, speed=speed * .62), (0, .3), (.7, 1), (1, .8)), 0.06, 0.55),
                   (shaped(groan.even(low, long, moan, 0.25, 0.4, speed=speed), (0, .2), (.7, 1), (1, 1)), 0, 0.62), *[(limb.even(t, .12, CHIPS, 0.002, 0.08, speed=0.8), whole * w, 0.20) for t, w in ticks])
    made["tree_creak"] = [creaking(21.00, 1.70, .84, 13.50, 36.30, ((3.24, .62),)), creaking(56.10, 1.80, .80, 37.35, 13.00, ((9.70, .50), (5.30, .80))),
                          creaking(29.60, 2.05, .76, 21.10, 24.00, ((12.90, .70),)), creaking(64.30, 2.35, .74, 0.95, 8.10, ((3.24, .45), (15.65, .72), (9.70, .88)))]

    # the trunk tears: one great crack, then splinters all the way through, the low half of it as big as the tree
    tear = ((45, -40), (80, 0), (300, 1), (3000, 0), (6500, -2), (11000, -10), (15000, -24))
    def tearing(first, real, a, b, speed, *snaps):
        (x1, t1), (x2, t2, l2), (x3, t3, l3) = first, a, b
        return mix(2.5, (x1.even(t1, .50, tear, 0.001, 0.3, speed=0.80), 0, 1.35), (poles.even(36.75, .45, tear, 0.001, 0.3, speed=0.70), 0.012, 0.80), (ram.even(3.84, .8, LOW, 0.003, 0.5), 0.005, 0.70), (thump(48, 0.09), 0.004, 0.30),
                   (shaped(felled.even(real, 2.15, tear, 0.004, 0.7, speed=speed), (0, .5), (.12, .4), (.25, 1), (.6, .8), (1, .4)), 0.02, 0.80),
                   (shaped(x2.even(t2, l2, tear, 0.05, 0.5, speed=0.82), (0, .5), (.4, 1), (1, .5)), 0.14, 0.55), (x3.even(t3, l3, tear, 0.01, 0.4, speed=0.78), 0.72, 0.45),
                   (groan.even(36.35, 1.6, moan, 0.1, 0.8, speed=0.72), 0.05, 0.30), *[(limb.even(t, .30, tear, 0.001, 0.16, speed=v), at, level) for t, v, at, level in snaps])
    made["tree_crack"] = [tearing((limb, 9.70), 5.20, (poles, 49.90, 1.9), (splinter, 41.92, 1.1), .95, (12.90, .82, .30, .85), (6.55, .76, .52, .75), (3.24, .85, .71, .60), (15.80, .75, 1.02, .55), (5.30, .8, 1.32, .35)),
                          tearing((limb, 3.24), 18.68, (splinter, 48.18, 1.5), (poles, 28.90, 1.3), .92, (15.63, .80, .24, .80), (9.70, .72, .42, .90), (12.90, .80, .78, .60), (5.30, .85, .93, .45), (6.55, .7, 1.25, .40)),
                          tearing((limb, 15.63), 5.50, (poles, 28.30, 1.9), (splinter, 57.62, 1.2), .88, (9.70, .78, .34, .85), (3.24, .74, .60, .70), (6.55, .82, .74, .55), (12.90, .72, 1.12, .50), (15.80, .8, 1.40, .30))]

    # the crown rushing down through the air: starts as a sigh and is loudest just before it lands
    rush = ((70, -40), (150, -4), (400, 0), (5000, 0), (9000, -4), (14000, -18))
    made["tree_fall"] = [mix(2.6, (shaped(felled.even(a, 2.2, rush, 0.4, 0.30, speed=0.88), (0, .25), (.5, .6), (.8, 1), (1, .9)), 0, 1.0),
                                (shaped(leaves.even(b, 2.5, LEAFY, 0.6, 0.25), (0, .1), (.4, .35), (.85, 1), (1, .8)), 0, 0.55), (shaped(cloth.even(c, 1.5, AIR, 0.5, 0.4, speed=0.62), (0, .3), (.8, 1), (1, .7)), 0.1, 0.35))
                         for a, b, c in ((7.75, 25.80, 43.40), (21.10, 51.90, 29.30))]

    # a whole tree on sand: the blow you feel, the branches breaking under it, then sand and leaves coming to rest
    ground = ((32, -40), (48, 0), (200, 1), (700, 0), (2500, -3), (7000, -8), (12000, -24))
    def landing(body, real, settle, trickle, bounce, again):
        return mix(2.5, (snow.even(body, .85, ground, 0.002, 0.45, speed=0.72), 0, 1.0), (ram.even(5.41, .75, LOW, 0.002, 0.45, speed=0.75), 0, 0.62), (thump(41, 0.12), 0, 0.30),
                   (limb.even(bounce, .34, tear, 0.003, 0.2, speed=0.62), 0.015, 0.42), (beam.even(35.27, .62, ground, 0.004, 0.4, speed=0.66), again, 0.40), (thump(47, 0.07), again, 0.10),
                   (timber.even(real, 1.8, tear, 0.03, 0.8, speed=0.95), 0.01, 0.75), (sand.even(18.30, .42, SANDY, 0.004, 0.2, speed=0.7), 0.02, 0.35),
                   (shaped(leaves.even(settle, 2.1, LEAFY, 0.05, 0.9), (0, 1), (.35, .5), (.7, .25), (1, .1)), 0.10, 0.45), (shaped(sand.even(trickle, .60, SANDY, 0.1, 0.4, speed=0.6), (0, .6), (1, .3)), 0.70, 0.14))
    made["tree_thump"] = [landing(5.12, 11.02, 26.40, 7.30, 9.70, .23), landing(10.75, 22.42, 52.50, 9.40, 3.24, .28), landing(16.70, 11.10, 45.60, 10.35, 12.90, .20)]

    made["leaves"] = [layers(l + .05, (x.even(a, l, LEAFY, 0.04, l * .55), 0, 1.0), (rustle.even(b, l * .9, LEAFY, 0.06, l * .5), 0.03, 0.35))
                      for x, a, l, b in ((twigs, 12.76, .60, 13.02), (leaves, 11.40, .55, 7.90), (twigs, 9.45, .75, 19.68), (leaves, 17.80, .70, 11.90))]

    # logs
    sandy = ((90, -40), (200, -4), (500, 0), (5000, 0), (11000, -10))
    def knock_down(at, step, speed, low):
        return mix(0.85, (beam.even(at, .62, WOODEN, 0.002, 0.35, speed=speed), 0, 1.0), (thump(low, 0.055), 0.002, 0.22), (sand.even(step, .34, sandy, 0.004, 0.2, speed=0.8), 0.01, 0.30))
    made["log_drop"] = [knock_down(*a) for a in ((7.33, 2.64, .86, 62), (15.45, 4.86, .82, 57), (26.17, 6.99, .88, 64), (35.27, 0.80, .84, 60))]
    made["log_roll"] = [mix(1.75, (heave.even(a, 1.62, ((50, -40), (85, 0), (500, 0), (1200, -5), (4000, -16)), 0.10, 0.5), 0, 1.0), *[(beam.even(t, .34, BODY, 0.004, 0.2, speed=.8), w, l) for t, w, l in bumps], *[(sand.even(t, .34, sandy, 0.05, 0.2, speed=.75), w, .30) for t, w in steps])
                        for a, bumps, steps in ((13.10, ((50.08, .16, .30), (54.38, .62, .42), (58.84, 1.10, .34)), ((2.64, .10), (4.86, .55), (6.99, 1.02))), (2.30, ((67.28, .10, .34), (72.92, .50, .30), (54.38, .98, .40)), ((9.15, .05), (0.80, .48), (4.86, .95))))]
    made["log_pick"] = [mix(0.72, (heave.even(a, l, ((70, -40), (130, 0), (900, 0), (3000, -8), (8000, -24)), 0.03, 0.15), 0, 0.8), (cloth.even(b, .34, ((200, -40), (450, -4), (900, 0), (3000, 0), (7000, -14)), 0.05, 0.18), 0.16, 0.40), (beam.even(c, .26, WOODEN, 0.003, 0.16), 0.34, 0.45), (sand.even(d, .30, sandy, 0.02, 0.18), 0.05, 0.30))
                        for a, l, b, c, d in ((5.52, .34, 7.80, 50.08, 9.15), (6.99, .36, 4.86, 58.84, 10.03))]
    return made


def ashore(folder):
    """Sawing, stakes and thatch, digging and the chest you dig up."""
    rec = recording(folder)
    rustle, sawing, heave, hammer, stakes, thud, sand = rec("rustle"), rec("sawing"), rec("heave"), rec("hammer"), rec("stakes"), rec("thud"), rec("sand")
    leaves, cloth, shovel, spade, hollow, iron, latch, creak, beam = rec("leaves"), rec("cloth"), rec("shovel"), rec("spade"), rec("hollow"), rec("iron", 5, 11), rec("latch"), rec("creak"), rec("beam")
    made = {}

    # one stroke away from you and one back, twice
    teeth = ((300, -40), (700, -5), (1300, 0), (5000, 0), (8000, -6), (13000, -24))
    plank = ((120, -40), (240, -2), (450, 0), (1200, 0), (2600, -8), (6000, -24))
    def stroke(edge, wood, speed):
        return layers(0.40, (rustle.even(edge, .26, teeth, 0.05, 0.10, speed=speed * .78), 0, 1.0), (heave.even(wood, .36, plank, 0.07, 0.14, speed=speed), 0, 0.75), (sawing.even(0.05 + wood % .5, .30, plank, 0.05, 0.12, speed=speed * .9), 0, 0.45))
    made["saw"] = [mix(1.62, *[(stroke(e, w, v), t, l) for e, w, v, t, l in strokes])
                   for strokes in (((2.93, 0.90, 1.0, 0, 1.0), (3.23, 1.42, 1.1, .38, .75), (3.56, 2.42, .97, .78, 1.0), (4.13, 2.96, 1.08, 1.17, .7)), ((19.60, 3.50, .96, 0, .95), (19.86, 4.05, 1.12, .37, .7), (20.08, 0.90, 1.0, .75, 1.0), (20.42, 1.96, 1.07, 1.14, .75)))]

    sandy = ((90, -40), (200, -4), (500, 0), (5000, 0), (11000, -10))
    made["stake"] = [mix(0.55, (hammer.even(a, .18, WOODEN, 0.002, 0.10, speed=v), 0, 1.0), (stakes.even(b, .30, BODY, 0.002, 0.2), 0, 0.60), (thud.even(c, .30, BODY, 0.002, 0.2, speed=v), 0, 0.50), (thump(74, 0.045), 0, 0.18), (sand.even(d, .34, sandy, 0.004, 0.2), 0.015, 0.32))
                     for a, b, c, d, v in ((4.047, 20.080, 10.851, 2.64, .84), (8.909, 20.624, 7.549, 4.86, .80), (6.338, 34.863, 9.261, 6.99, .88))]
    dry = ((350, -40), (800, -5), (1600, 0), (6500, 0), (11000, -6), (15000, -20))
    made["thatch"] = [mix(0.85, (rustle.even(a, .40, dry, 0.06, 0.18, speed=.9), 0, 1.0), (rustle.even(b, .34, dry, 0.05, 0.18), 0.34, 0.85), (leaves.even(c, .62, LEAFY, 0.08, 0.3), 0.06, 0.45), (cloth.even(d, .34, ((200, -40), (450, -4), (900, 0), (3000, 0), (7000, -14)), 0.05, 0.18), 0.30, 0.30))
                      for a, b, c, d in ((8.05, 19.62, 25.90, 7.80), (12.78, 20.10, 51.95, 4.86), (16.60, 3.23, 17.90, 10.40))]

    # the spade goes in with a crunch, then the load comes up and slides off
    bite = ((90, -40), (180, -3), (500, 0), (6000, 0), (10000, -5), (15000, -20))
    def spadeful(cut, long, edge, slide, step):
        return mix(0.95, (shovel.even(cut, long, bite, 0.003, 0.16), 0, 1.0), (spade.even(edge, .20, SANDY, 0.004, 0.10, speed=0.82), 0.012, 0.42), (thump(80, 0.03), 0.004, 0.10),
                   (shaped(sand.even(slide, .42, SANDY, 0.10, 0.25, speed=0.72), (0, .4), (.4, 1), (1, .5)), 0.34, 0.42), (sand.even(step, .30, SANDY, 0.03, 0.2), 0.52, 0.22))
    made["dig"] = [spadeful(*a) for a in ((0.776, .42, 2.458, 2.60, 7.00), (3.088, .42, 6.242, 4.82, 9.16), (5.653, .42, 13.007, 6.95, 10.04), (13.006, .42, 24.520, 15.38, 0.80), (20.013, .42, 31.661, 0.78, 2.64))]
    made["dig_done"] = [mix(0.95, (hollow.even(a, .55, WOODEN, 0.002, 0.3), 0, 1.0), (iron.even(b, .40, WOODEN, 0.002, 0.25), 0, 0.55), (spade.even(27.99, .30, ((900, -40), (1800, -3), (3000, 0), (7000, -4), (12000, -20)), 0.003, 0.2), 0, 0.20), (shovel.even(c, .34, bite, 0.003, 0.18), 0, 0.35),
                            (hollow.even(d, .40, WOODEN, 0.002, 0.25), at, 0.50), (iron.even(b, .30, WOODEN, 0.002, 0.2, speed=1.08), at, 0.25), (thump(66, 0.05), 0, 0.15))
                        for a, b, c, d, at in ((3.402, 5.776, 5.653, 12.083, .34), (12.083, 9.279, 7.927, 2.687, .30))]

    # a catch, a stiff hinge, the lid against the back
    made["chest"] = [mix(1.75, (latch.even(43.30, .24, WOODEN, 0.002, 0.12), 0, 0.60), (latch.even(35.18, .16, WOODEN, 0.002, 0.1), 0.16, 0.30), (shaped(creak.even(a, l, ((90, -40), (180, 0), (4500, 0), (9000, -8)), 0.06, 0.2, speed=v), (0, .6), (1, 1)), 0.34, 0.75),
                         (latch.even(b, .50, WOODEN, 0.002, 0.3, speed=.86), at, 1.0), (beam.even(c, .40, BODY, 0.002, 0.25), at, 0.45), (thump(78, 0.04), at, 0.10))
                     for a, l, v, b, c, at in ((7.25, .80, .86, 3.478, 50.08, 1.16), (5.38, .78, .80, 10.845, 54.38, 1.22))]
    return made


def fishing(folder):
    """The rod, the float, the line and the fish at the end of it."""
    rec = recording(folder)
    ratchet, spool, twang, tub, claps, golf, blade = rec("ratchet"), rec("spool"), rec("twang"), rec("tub", 4, 50.7), rec("claps", 18.9, 5), rec("golf"), rec("blade", 2, 20)
    ripple, splash, glug, flesh, board, hollow, cloth, rope, pail, bell = rec("ripple"), rec("splash"), rec("glug"), rec("flesh"), rec("board", 0, 14), rec("hollow"), rec("cloth"), rec("rope"), rec("pail"), rec("bell", 0, 4.4)
    latch, crack = rec("latch"), rec("crack", 5.3, 10)
    whip = ((160, -40), (320, -5), (650, 0), (3500, 0), (7000, -8), (12000, -24))
    wet = ((110, -40), (300, -4), (650, 0), (6000, 0), (11000, -8))
    click = ((500, -40), (1000, -5), (1700, 0), (3500, 0), (5500, -5), (9000, -14), (14000, -30))
    low_plop = ((55, -40), (100, 0), (600, 2), (1500, -2), (5000, -8), (10000, -20))
    made = {}

    ticks = (11.213, 11.382, 11.536, 11.659, 11.753, 11.840, 11.930, 12.005, 12.082, 12.176)
    made["cast"] = [mix(1.25, (x.even(a, .34, whip, 0.05, 0.16, speed=v), 0, 1.0), (rope.even(b, .32, whip, 0.05, 0.16), 0.02, 0.18),
                        (shaped(ratchet.even(c, 1.10, click, 0.02, 0.4, speed=w), (0, .9), (.4, .6), (1, .15)), 0.20, 0.40), (shaped(spool.even(d, .56, click, 0.05, 0.3, speed=.8), (0, 1), (1, .2)), 0.18, 0.22))
                    for x, a, v, b, c, w, d in ((golf, 11.91, .92, 1.27, 4.74, 1.25, .60), (blade, 14.40, .80, 1.90, 4.90, 1.32, 5.02), (golf, 21.13, .95, 2.36, 4.74, 1.40, .62))]
    made["plop"] = [mix(0.75, (tub.even(17.752, .40, low_plop, 0.002, 0.25, speed=v), 0, 1.0), (x.even(a, .50, wet, 0.02, 0.32), 0.03, w), (ripple.even(26.838, .07, wet, 0.002, 0.04, speed=.9), t, 0.30), (ripple.even(26.838, .07, wet, 0.002, 0.04, speed=1.2), t + .13, 0.16))
                    for v, x, a, w, t in ((1.15, ripple, 60.10, .42, .24), (1.32, splash, 4.20, .30, .20), (1.02, ripple, 42.85, .45, .29))]
    # a bite you can count: a small dip of the float and one tick of the line
    made["nibble"] = [mix(0.42, *[(ripple.even(26.838, .07, wet, 0.002, 0.045, speed=v), t, l) for v, t, l in dips], *[(ratchet.even(a, .06, click, 0.001, 0.04), t, .30) for a, t in tick], (ripple.even(b, .34, wet, 0.08, 0.2), 0.02, .30))
                      for dips, tick, b in ((((1.0, 0, 1.0), (1.3, .13, .6)), ((11.213, .008),), 20.60), (((.85, 0, 1.0),), ((11.536, .01), (11.840, .11)), 39.95), (((1.15, 0, .8), (.95, .10, 1.0)), ((11.930, .108),), 32.62))]
    # the rod whips up and the line goes tight
    made["strike"] = [mix(0.95, (x.even(a, .32, whip, 0.03, 0.14, speed=1.15), 0, 0.85), (twang.even(4.450, .27, ((90, -40), (180, 0), (3000, 0), (7000, -8), (12000, -24)), 0.001, 0.12, speed=v), 0.13, 0.80), (tub.even(c, .62, wet, 0.01, 0.4), 0.17, 0.75), (rope.even(b, .32, whip, 0.02, 0.16), 0.13, 0.35))
                      for x, a, v, b, c in ((golf, 18.12, 1.35, 3.28, 4.13), (blade, 11.51, 1.18, 4.40, 31.86))]
    made["line_snap"] = [mix(0.80, (crack.even(5.63, .28, ((300, -40), (700, -3), (1500, 0), (6000, 0), (10000, -8), (15000, -26)), 0.001, 0.16, speed=1.1), 0, 1.0), (ringing(twang.even(4.450, .27, ((150, -40), (300, 0), (4000, 0), (9000, -10)), 0.001, 0.12, speed=1.9), .07), 0.004, 0.75),
                             (blade.even(8.84, .30, whip, 0.03, 0.18, speed=1.3), 0.03, 0.45), (cloth.even(7.80, .32, whip, 0.03, 0.2, speed=1.2), 0.16, 0.25))]

    # a wet body slaps the boards, tail first
    def slaps(water, low, *hits):
        return mix(0.70, *[(layers(0.34, (flesh.even(a, .30, ((70, -40), (130, 0), (2500, 0), (6000, -6), (11000, -20)), 0.002, 0.2, speed=v), 0, 0.9), (claps.even(b, .14, ((250, -40), (500, 0), (4000, 0), (9000, -8), (14000, -22)), 0.001, 0.1, speed=v * .85), 0, 1.0),
                                             (board.even(c, .24, BODY, 0.002, 0.16, speed=.9), 0.002, 0.22)), at, level) for a, b, c, v, at, level in hits], (hollow.even(low, .30, LOW, 0.002, 0.2), 0, 0.18), (ripple.even(water, .50, wet, 0.02, 0.3), 0.02, 0.32))
    made["fish_flop"] = [slaps(60.10, 3.402, (2.500, 19.012, 2.383, 1.0, 0, 1.0), (3.397, 19.215, 3.331, 1.1, .19, .65)), slaps(28.10, 14.882, (4.650, 20.911, 9.361, .92, 0, .9), (2.500, 19.428, 6.819, 1.0, .14, .75), (3.397, 19.865, 7.823, 1.15, .27, .5)),
                         slaps(37.35, 3.402, (3.397, 19.215, 8.423, .95, 0, 1.0)), slaps(20.60, 14.882, (2.500, 21.119, 1.458, 1.05, 0, .6), (4.650, 19.012, 2.383, .9, .16, 1.0))]
    # the tail beats the top of the water white
    made["fish_splash"] = [mix(1.05, (tub.even(a, l, wet, 0.005, l * .5, speed=v), 0, 1.0), (x.even(b, .62, wet, 0.03, 0.35), at, 0.70), (claps.even(c, .14, wet, 0.001, 0.1, speed=.8), 0, 0.35), (claps.even(d, .14, wet, 0.001, 0.1, speed=.75), at, 0.28))
                           for a, l, v, x, b, at, c, d in ((4.13, .95, 1.0, splash, 9.80, .24, 19.012, 19.428), (31.86, .90, 1.05, splash, 4.20, .30, 20.911, 19.215), (17.95, .95, 1.0, tub, 4.13, .20, 19.215, 21.119), (53.73, .58, 1.0, splash, 6.15, .28, 19.428, 20.911))]

    # a small brass tune for a fish you never had before
    note = ((250, -40), (520, 0), (800, 0), (1200, -7), (2000, -12), (4000, -24), (9000, -46))
    def strike(speed, decay):
        x = bell.even(0.622, 1.6, note, 0.004, 0.6, speed=speed)
        return ringing(x, decay)
    made["new_catch"] = [mix(1.9, (strike(1.0, .30), 0, 0.60), (strike(1.26, .30), 0.14, 0.62), (strike(1.498, .32), 0.28, 0.70), (strike(2.0, .50), 0.44, 0.85))]

    # a bucket with water in it, put down
    tin = ((120, -40), (220, 0), (900, 0), (2500, -4), (6000, -12), (11000, -26))
    made["bucket"] = [mix(1.10, (ringing(pail.even(a, .50, tin, 0.002, 0.3, speed=v), .13), 0, 0.90), (tub.even(b, .95, wet, 0.05, 0.5), 0.03, 0.65), (board.even(c, .24, BODY, 0.002, 0.16), 0, 0.45), (glug.even(14.722, .12, low_plop, 0.004, 0.08), 0.30, 0.30))
                      for a, v, b, c in ((0.385, 1.0, 36.45, 2.383), (16.835, 1.12, 21.20, 9.361), (0.385, .90, 37.60, 6.819))]
    made["gate"] = [mix(1.15, (latch.even(43.30, .24, WOODEN, 0.002, 0.12, speed=1.1), 0, 0.70), (shaped(rec("door").even(a, .55, ((250, -40), (500, -2), (900, 0), (3000, 0), (6000, -6), (10000, -18)), 0.06, 0.2, speed=v), (0, .4), (.6, 1), (1, .6)), 0.16, 0.60), (latch.even(b, .40, WOODEN, 0.002, 0.25), at, 1.0), (board.even(c, .24, BODY, 0.002, 0.16), at, 0.5))
                    for a, v, b, c, at in ((15.35, .85, 10.845, 2.383, .74), (16.10, .78, 3.478, 9.361, .78))]

    # loops. Winding in is a steady tick that hurries a little with each turn of the handle, a running fish makes it scream
    turns, beats = 8, 9
    def winding():
        rng = np.random.default_rng(5)
        for turn in range(turns):
            for beat in range(beats):
                at = (turn + (beat + 0.16 * np.sin(2 * np.pi * beat / beats)) / beats) * 0.62 + rng.uniform(0, 0.006)
                yield ratchet.even(ticks[rng.integers(len(ticks))], .075, click, 0.0006, 0.05, speed=rng.uniform(.97, 1.05)), at, (0.80 + 0.20 * np.cos(2 * np.pi * beat / beats)) * rng.uniform(.8, 1)
    hum = spool.even(5.02, .52, ((200, -40), (500, 0), (2000, -2), (4000, -12), (8000, -30)), 0.12, 0.12, speed=.5)
    made["reel"] = around(turns * 0.62, *winding(), *[(hum, k * 0.62, 0.10) for k in range(turns)])
    whirr = ((400, -40), (900, -4), (1700, 0), (3300, -1), (5000, -8), (9000, -18), (14000, -34))
    fast = [(ratchet.even(a, l + .06, whirr, 0.06, 0.06, speed=v), l / v, w) for a, l, v, w in ((28.30, .62, 1.30, 1.0), (28.42, .52, 1.36, .95), (28.24, .70, 1.27, 1.0), (28.36, .60, 1.33, .9), (28.30, .66, 1.38, 1.0), (28.40, .52, 1.29, .95), (28.26, .64, 1.34, 1.0))]
    parts, at = [], 0.0
    for x, long, level in fast:
        parts.append((x, at, level))
        at += long
    made["line_run"] = around(at, *parts, *[(spool.even(a, .50, whirr, 0.1, 0.1, speed=.85), k * at / 5, 0.35) for k, a in enumerate((.60, 5.02, 2.60, .64, 5.06))])
    soft_bubbles = ((130, -40), (260, -3), (500, 0), (2600, 0), (6000, -6), (11000, -20))
    air_stone = endless(rec("straw", 0, 9).cut(0.3, 7.8, ((200, -40), (400, -4), (800, 0), (3000, 0), (7000, -10), (12000, -26)), 0.0, 0.0), 0.8)
    made["tank"] = usual(np.concatenate([air_stone, air_stone])) * 0.7 + 0.5 * usual(m.even_out(usual(endless(rec("bubbling", 60, 62).cut(100.0, 17.0, soft_bubbles, 0.0, 0.0), 3.0)) * 2.0, 0.35))
    return made


def metal(folder):
    """The wreck: decks, doors, old steel giving, switches, the generator and the radio."""
    rec = recording(folder)
    stairs, jail, slam, bang, girders, sunk, groan = rec("stairs"), rec("jail"), rec("slam"), rec("bang"), rec("girders"), rec("sunk"), rec("groan", 7, 36)
    lights, recorder, arcs, zap, squeal, scraping, iron, bell = rec("lights"), rec("recorder", 6, 70), rec("arcs"), rec("zap", 0, 2), rec("squeal"), rec("scraping"), rec("iron", 5, 11), rec("bell", 0, 12.5)
    made = {}
    plate = ((55, -40), (100, 0), (2500, 0), (5000, -4), (9000, -14), (14000, -28))
    made["metal_step"] = [mix(0.50, (stairs.even(a, .42, plate, 0.002, 0.28), 0, 1.0), (bang.even(4.200, .40, LOW, 0.002, 0.25, speed=v), 0, 0.30), (ringing(iron.even(b, .34, plate, 0.002, 0.2, speed=.8), .06), 0.004, 0.18))
                          for a, v, b in ((1.206, 1.2, 5.776), (1.732, 1.1, 9.279), (2.250, 1.25, 11.742), (2.779, 1.05, 14.422), (3.315, 1.15, 5.776), (3.857, 1.3, 8.145))]

    # the hinge screams, the door swings, and all of the ship hears it land
    hinge = ((120, -40), (250, -3), (600, 0), (2600, 0), (4500, -8), (8000, -20))
    steel = ((38, -40), (60, 0), (500, 0), (2000, -3), (5000, -10), (10000, -24))
    def ship_door(squeak, long, speed, shut, at, low):
        return mix(at + 1.60, (jail.even(squeak, long, hinge, 0.15, 0.2, speed=speed), 0, 0.55), (shaped(groan.even(low, long * .9, steel, 0.2, 0.4, speed=speed), (0, .3), (.7, 1), (1, .7)), 0.05, 0.38), (iron.even(9.279, .40, plate, 0.002, 0.25), 0, 0.40),
                   (jail.even(shut, .80, steel, 0.002, 0.5, speed=.85), at, 1.0), (slam.even(1.066, .60, steel, 0.002, 0.4, speed=.8), at, 0.60), (shaped(bang.even(.55, 2.3, steel, 0.01, 1.4), (0, 1), (1, .15)), at + .02, 0.30), (thump(46, 0.09), at, 0.25))
    made["metal_door"] = [ship_door(5.05, 1.40, .95, 6.524, 1.42, 24.10), ship_door(15.75, 1.45, 1.0, 17.306, 1.50, 36.40)]

    # a hull settling on the sea bed, far off and all around you
    deep = ((36, -40), (60, -3), (150, 0), (1300, 1), (2400, -6), (4500, -18), (9000, -40))
    def settling(long, *parts):
        whole = mix(long, *parts)
        return layers(long + .8, (whole, 0, 1.0), (whole, 0.19, 0.42), (whole, 0.43, 0.26), (whole, 0.71, 0.15))
    made["metal_groan"] = [settling(3.4, (groan.even(23.75, 1.9, deep, 0.4, 0.8, speed=.74), 0, 1.0), (girders.even(2.25, 1.5, deep, 0.3, 0.6, speed=.62), 0.4, 0.60)),
                           settling(3.2, (girders.even(8.55, 1.6, deep, 0.3, 0.7, speed=.60), 0, 1.0), (sunk.even(11.31, 2.0, deep, 0.01, 1.2), 0.9, 0.55)),
                           settling(3.6, (groan.even(36.40, 2.2, deep, 0.5, 0.8, speed=.70), 0, 1.0), (girders.even(48.30, 1.8, deep, 0.4, 0.6, speed=.60), 0.3, 0.60)),
                           settling(3.0, (sunk.even(33.78, 1.9, deep, 0.01, 1.2, speed=.85), 0, 0.80), (girders.even(17.25, 1.6, deep, 0.3, 0.6, speed=.66), 0.25, 0.85)),
                           settling(3.3, (girders.even(24.00, 1.8, deep, 0.4, 0.7, speed=.62), 0, 0.9), (groan.even(29.40, 1.9, deep, 0.4, 0.7, speed=.72), 0.5, 0.7))]

    snap = ((250, -40), (500, -3), (1000, 0), (5000, 0), (9000, -8), (14000, -24))
    made["switch"] = [mix(0.34, (lights.even(a, .20, snap, 0.001, 0.12), 0, 1.0), (recorder.even(6.712, .12, snap, 0.001, 0.07, speed=v), 0.002, 0.50)) for a, v in ((2.279, 1.0), (3.081, .92), (3.831, 1.08))]

    # short spits of current. The top is taken down, for it is the harsh part
    spit = ((300, -40), (700, -3), (1500, 0), (3800, -1), (6000, -9), (12000, -26))
    def spits(*bursts):
        return mix(0.62, (ringing(zap.even(0.898, .40, spit, 0.001, 0.2), .07), 0, 0.85), *[(arcs.even(a, l, spit, 0.001, l * .6, speed=.78), at, level) for a, l, at, level in bursts])
    made["spark"] = [spits((5.74, .06, .02, .7), (6.10, .13, .10, .9), (3.10, .05, .29, .5), (6.40, .08, .38, .35)), spits((3.75, .16, .01, .9), (5.80, .05, .22, .6), (7.20, .09, .31, .5)), spits((7.60, .05, .03, .6), (5.10, .05, .11, .8), (6.20, .20, .18, .8), (3.90, .04, .44, .3))]

    # two pulls of the cord, a cough, and it catches
    motor = ((42, -40), (75, 0), (300, 0), (1500, -3), (4000, -11), (9000, -26))
    engine = m.load(m.fetch(folder, "portable"), 1, 40, 18)[0]
    engine = eq(engine, motor)
    cord = ((200, -40), (450, -2), (900, 0), (3000, 0), (5500, -8), (10000, -24))
    pull = rec("ratchet").even(29.98, .72, cord, 0.08, 0.3, speed=.9)
    made["generator_start"] = [mix(4.4, (pull, 0, 0.45), (revving(usual(engine), .55, (0, .5), (.4, .42), (1, .15)) * np.linspace(1, 0, int(.55 * RATE)) ** 1.5, 0.30, 0.60), (pull, 0.85, 0.50),
                                     (shaped(revving(usual(engine), 3.10, (0, .35), (.12, .6), (.35, 1.22), (.55, .97), (1, 1.0)), (0, .5), (.1, .9), (.3, 1), (.7, .8), (1, .0)), 1.18, 1.0), (rec("recorder", 6, 70).even(74.64, .30, plate, 0.002, 0.2, speed=.8), 0, 0.30))]
    made["generator"] = endless(engine[:int(14.5 * RATE)], 2.5)

    # a big switch goes over, the hum comes up, and the lamps tick as they warm
    hum = ((45, -40), (85, 0), (500, 0), (1200, -8), (4000, -22), (9000, -40))
    swell = rec("humming", 0, 6).even(0.2, 2.4, hum, 0.5, 0.9, speed=.55)[:int(2.2 * RATE)]
    made["power_on"] = [mix(2.4, (recorder.even(74.64, .36, plate, 0.001, 0.2, speed=.72), 0, 1.0), (thump(60, 0.05), 0, 0.15), (shaped(swell, (0, .1), (.35, 1), (.6, .8), (1, 0)), 0.06, 0.55), *[(lights.even(a, .16, snap, 0.001, 0.1, speed=1.3), t, l) for a, t, l in ((2.279, .42, .30), (3.081, .66, .24), (3.831, .78, .30), (4.445, 1.05, .20))])]

    # nobody is talking. A small speaker full of static and whistles that wander off
    speaker = ((260, -40), (450, -3), (800, 0), (2200, 0), (3200, -6), (5000, -20), (9000, -40))
    air = usual(eq(m.load(m.fetch(folder, "shortwave"), 1, 0.9, 10.8)[0], speaker))
    drift = usual(eq(m.load(m.fetch(folder, "tuner"), 1, 13.6, 10.8)[0], speaker))
    made["radio"] = endless(m.even_out(usual(air[:int(10.7 * RATE)] + 0.35 * drift[:int(10.7 * RATE)]) * 1.6, 0.5), 1.5)

    brass = ((300, -40), (550, -1), (900, 0), (4000, -3), (8000, -10), (13000, -24))
    made["ship_bell"] = [mix(3.2, (bell.even(4.965, 3.1, brass, 0.001, 1.6), 0, 1.0)), mix(3.4, (bell.even(8.257, 3.3, brass, 0.001, 1.4), 0, 1.0))]
    grind = ((90, -40), (180, 0), (1500, 0), (4000, -5), (9000, -18))
    cry = ((300, -40), (600, 0), (2200, 0), (3500, -10), (7000, -26))
    made["valve"] = [mix(1.05, (scraping.even(a, .60, grind, 0.04, 0.2, speed=v), 0, 1.0), (squeal.even(b, l, cry, 0.05, 0.12, speed=.55), 0.10, w), (iron.even(c, .30, plate, 0.002, 0.2), .62, 0.45))
                     for a, v, b, l, w, c in ((1.90, .85, 7.12, .36, .30, 14.422), (4.02, .80, 9.82, .30, .26, 8.145), (5.45, .88, 13.45, .30, .30, 10.565))]
    return made


def sailing(folder):
    """Paddle, anchor, sail, tiller, and the water going by under you."""
    rec = recording(folder)
    tub, swim, oar, ripple, splash, plunge, rope, creak, board = rec("tub", 4, 50.7), rec("swim", strength=2.0), rec("oar"), rec("ripple"), rec("splash"), rec("plunge"), rec("rope"), rec("creak"), rec("board", 0, 14)
    cable, chains, ratchet, cloth, flapping, tarp, dragged, hauled, bigcreak, hollow, sand, iron = rec("cable"), rec("chains"), rec("ratchet"), rec("cloth"), rec("flapping", 0, 24), rec("tarp", 3, 15.8), rec("dragged", 5, 20), rec("hauled", 0, 26), rec("bigcreak", 14, 24.3), rec("hollow"), rec("sand"), rec("iron", 5, 11)
    wet = ((110, -40), (300, -4), (650, 0), (6000, 0), (11000, -8))
    dip = ((55, -40), (100, 0), (600, 2), (1500, -2), (5000, -8), (10000, -20))
    made = {}

    # in, pull, and the drips off the blade as it comes out
    def stroke(v, pull, swirl, lift, drops):
        return mix(1.35, (tub.even(17.752, .34, dip, 0.004, 0.22, speed=v), 0, 0.62), (shaped(swim.even(pull, .85, wet, 0.12, 0.4), (0, .5), (.35, 1), (1, .3)), 0.05, 1.0), (oar.even(swirl, .50, wet, 0.10, 0.25, speed=.85), 0.12, 0.60),
                   (splash.even(lift, .50, wet, 0.08, 0.3), 0.62, 0.38), (board.even(2.383, .24, BODY, 0.004, 0.16, speed=.8), 0.02, 0.10), *[(ripple.even(26.838, .07, wet, 0.002, 0.04, speed=w), t, l) for t, w, l in drops])
    made["paddle"] = [stroke(.90, 4.45, .44, 4.20, ((.90, 1.0, .20), (1.02, 1.3, .14))), stroke(1.0, 7.85, 1.70, 9.80, ((.86, .9, .18), (1.10, 1.15, .12))), stroke(.84, 6.05, .50, 6.15, ((.95, 1.2, .20),)),
                      stroke(.95, 17.55, 1.62, 2.62, ((.84, 1.1, .16), (.98, .85, .18), (1.12, 1.35, .10))), stroke(1.06, 14.25, .40, 11.20, ((.92, 1.0, .18),))]

    links = ((250, -40), (500, -3), (1000, 0), (3500, 0), (6000, -7), (11000, -20))
    made["anchor_down"] = [mix(3.3, (plunge.even(a, 1.05, ((40, -40), (70, 0), (4000, 0), (9000, -10)), 0.004, 0.6), 0.42, 1.0), (thump(52, 0.08), 0.42, 0.18), (shaped(cable.even(b, 2.5, links, 0.05, 1.0, speed=.92), (0, 1), (.2, .8), (1, .25)), 0, 0.62), (iron.even(9.279, .30, WOODEN, 0.002, 0.2), 0, 0.35), (bubbles, 1.3, 0.35))
                           for a, b, bubbles in ((1.035, 1.10, rec("straw", 0, 9).even(.6, .9, dip, 0.1, 0.5, speed=.6)), (4.63, 3.30, rec("straw", 0, 9).even(3.1, .9, dip, 0.1, 0.5, speed=.55)))]
    hand = ((300, -40), (600, -4), (1100, 0), (3000, 0), (6000, -8), (11000, -20))
    made["anchor_up"] = [mix(2.6, *[(chains.even(a, .52, links, 0.03, 0.2, speed=v), t, l) for a, v, t, l in hauls], *[(ratchet.even(a, .07, hand, 0.001, 0.05, speed=.8), t, .42) for a, t in pawl], (ripple.even(c, .70, wet, 0.1, 0.4), 1.55, 0.50), (rope.even(d, .32, hand, 0.05, 0.16), 0.30, 0.25))
                         for hauls, pawl, c, d in ((((7.60, .92, 0, .9), (8.22, .88, .62, 1.0), (8.55, .95, 1.22, .9), (1.02, .9, 1.80, .6)), ((11.213, .10), (11.536, .44), (11.753, .74), (12.082, 1.08), (12.176, 1.36), (11.659, 1.72)), 60.5, 1.27),
                                                   (((8.40, .90, 0, 1.0), (4.30, .94, .58, .85), (7.75, .86, 1.16, 1.0), (4.70, .92, 1.75, .55)), ((12.005, .08), (11.382, .40), (11.930, .70), (12.176, 1.02), (11.536, 1.34), (11.213, 1.66)), 53.9, 1.90))]

    canvas = ((60, -40), (110, 0), (1800, 0), (4000, -4), (8000, -14), (13000, -30))
    squeak = ((350, -40), (600, -4), (1000, 0), (2600, 0), (5000, -10), (9000, -24))
    made["sail_up"] = [mix(2.4, *[(rope.even(a, .32, squeak, 0.05, 0.16, speed=v), t, .30) for a, v, t in pulls], (shaped(tarp.even(b, l, canvas, 0.15, 0.4, speed=.9), (0, .5), (.6, 1), (1, .7)), 0.10, 0.70), (flapping.even(c, .45, canvas, 0.03, 0.25, speed=.80), 1.05, 0.75), (flapping.even(6.040, .40, canvas, 0.01, 0.28, speed=.68), 1.62, 1.0), (board.even(2.383, .24, WOODEN, 0.002, 0.16, speed=.8), 1.66, 0.25))
                       for pulls, b, l, c in ((((1.27, 1.0, 0), (1.90, 1.08, .42), (2.36, .95, .84)), 4.25, 1.35, 2.00), (((3.28, 1.05, 0), (4.40, .95, .40), (1.27, 1.12, .86)), 12.70, 1.45, 7.21))]
    made["sail_down"] = [mix(1.9, (rope.even(1.90, .55, squeak, 0.05, 0.2, speed=1.2), 0, 0.35), (shaped(tarp.even(12.70, 1.40, canvas, 0.08, 0.6, speed=.95), (0, 1), (1, .4)), 0.10, 1.0), (cloth.even(68.62, .34, canvas, 0.06, 0.2, speed=.8), 0.85, 0.40), (hollow.even(3.402, .40, BODY, 0.002, 0.25), 0.62, 0.40), (flapping.even(9.020, .40, canvas, 0.03, 0.25, speed=.75), 0.95, 0.45))]
    made["sail_flap"] = [mix(l, *[(flapping.even(a, .36, canvas, 0.012, 0.22, speed=v), t, w) for a, v, t, w in flaps])
                         for l, flaps in ((.95, ((4.915, .80, 0, 1.0), (2.02, .85, .36, .45))), (1.05, ((6.055, .74, 0, 1.0), (7.225, .82, .30, .55), (14.20, .9, .56, .35))), (.90, ((13.590, .78, 0, 1.0), (4.915, .92, .28, .5))))]
    drum = ((60, -40), (105, 0), (700, 0), (1800, -4), (4500, -13), (9000, -28))
    full = endless(rec("flutter").cut(9.0, 15.0, drum, 0.0, 0.0), 3.0)
    made["sail_full"] = usual(settled(full, 0.6)) + around(12.0, *[(rope.even(a, .32, squeak, 0.08, 0.18, speed=v), t, .16) for a, v, t in ((1.27, .8, 1.7), (3.28, .75, 5.4), (4.40, .85, 9.6))])

    old = ((60, -40), (120, 0), (900, 0), (2400, -2), (5000, -9), (10000, -24))
    made["tiller"] = [mix(1.10, (bigcreak.even(a, l, old, 0.05, 0.2, speed=v), 0, 1.0), (rope.even(b, .32, squeak, 0.06, 0.16, speed=.9), 0.12, 0.30), (hollow.even(9.184, .34, BODY, 0.004, 0.2), 0.02, 0.22))
                      for a, l, v, b in ((21.38, .78, .88, 1.27), (35.55, .72, .84, 2.36), (37.52, .60, .82, 4.40))]
    made["hull_run"] = endless(rec("bow", strength=1.0).cut(8.0, 17.0, ((130, -40), (280, -3), (600, 0), (3500, 0), (7000, -7), (12000, -20)), 0.0, 0.0), 3.0)
    gravel = ((70, -40), (130, -1), (400, 0), (3000, 0), (6000, -6), (12000, -20))
    made["scrape"] = [mix(2.2, (shaped(hauled.even(a, 1.7, gravel, 0.30, 0.7, speed=.92), (0, .5), (.25, 1), (1, .2)), 0, 1.0), (shaped(dragged.even(b, 1.0, ((45, -40), (80, 0), (700, 0), (2500, -8), (7000, -24)), 0.20, 0.6, speed=.75), (0, .6), (.3, 1), (1, .3)), 0, 0.55), (thump(55, 0.08), 0.02, 0.08), (creak.even(c, .55, old, 0.04, 0.2, speed=.8), 0.75, 0.25))
                      for a, b, c in ((.75, 14.15, 5.38), (15.2, 10.05, 10.86))]
    return made


def diving(folder):
    """Breath, bubbles, the torch, the hand pump and its hose, and air going into a bag."""
    rec = recording(folder)
    breath, panting, straw, bubbling, clicks, handpump, blast, ballast, splash, iron, scraping = rec("breath", 1, 6), rec("panting"), rec("straw", 0, 9), rec("bubbling", 60, 62), rec("clicks", 4, 12), rec("handpump", 8.8, 11), rec("blast"), rec("ballast"), rec("splash"), rec("iron", 5, 11), rec("scraping")
    made = {}
    mouth = ((250, -40), (450, -4), (800, 0), (3500, 0), (6000, -6), (11000, -20))
    made["breath_in"] = [mix(1.15, (shaped(breath.even(a, l, mouth, 0.08, 0.10, speed=v), (0, .3), (.7, 1), (1, .7)), 0, 1.0)) for a, l, v in ((1.68, .92, .95), (5.10, .90, 1.0))]
    # up through the surface: what was held goes out, a big one comes in
    made["gasp"] = [mix(1.75, (splash.even(a, .60, ((110, -40), (300, -4), (650, 0), (6000, 0), (11000, -8)), 0.02, 0.4), 0, 0.45), (b.even(c, l, mouth, 0.03, 0.16, speed=v), 0.05, 0.75), (d.even(e, f, mouth, 0.05, 0.10, speed=w), 0.05 + l / v + .06, 1.0), (b.even(c, l, mouth, 0.05, 0.25, speed=v * .9), 0.05 + l / v + f / w + .14, 0.45))
                    for a, b, c, l, v, d, e, f, w in ((4.20, breath, 2.80, .55, 1.30, breath, 1.70, .88, 1.55), (6.15, panting, 4.02, .42, 1.05, panting, 3.48, .42, .92))]

    under = ((90, -40), (170, 0), (1100, 0), (2300, -6), (5000, -24), (9000, -44))
    made["bubbles"] = [mix(1.2, (shaped(straw.even(a, .75, under, 0.03, 0.3, speed=v), (0, 1), (.6, .7), (1, .2)), 0, 1.0), (bubbling.even(b, .60, under, 0.02, 0.4, speed=.9), 0.18, 0.60), (shaped(straw.even(c, .55, under, 0.05, 0.3, speed=v * 1.35), (0, .8), (1, .2)), 0.55, 0.35))
                       for a, v, b, c in ((.35, .72, 102.9, 2.3), (2.10, .66, 107.6, 4.1), (4.40, .78, 111.5, 6.0), (6.30, .70, 105.0, 1.1))]
    snap = ((300, -40), (600, -3), (1100, 0), (4500, 0), (8000, -10), (13000, -28))
    made["torch_on"] = [mix(0.30, (clicks.even(8.180, .20, snap, 0.001, 0.1), 0, 1.0))]
    made["torch_off"] = [mix(0.30, (clicks.even(10.485, .18, snap, 0.001, 0.1, speed=.86), 0, 1.0))]

    # down goes the handle and the air goes with it
    shaft = ((60, -40), (120, 0), (1800, 0), (4000, -5), (9000, -20))
    puff = ((250, -40), (500, -2), (900, 0), (2200, -3), (4500, -12), (9000, -30))
    made["pump"] = [mix(0.90, (handpump.even(a, .55, shaft, 0.005, 0.25, speed=v), 0, 1.0), (shaped(blast.even(b, .45, puff, 0.10, 0.2, speed=.62), (0, .4), (.5, 1), (1, .1)), 0.06, 0.40))
                    for a, v, b in ((9.755, .95, .16), (13.790, 1.0, 1.34), (17.055, .96, 2.48), (17.715, 1.02, 3.54))]
    made["hose"] = [mix(1.15, (scraping.even(a, .40, shaft, 0.03, 0.12, speed=1.05), 0, 0.50), (iron.even(b, .26, shaft, 0.002, 0.16), 0.34, 0.75), (clicks.even(8.180, .20, snap, 0.001, 0.1, speed=.75), 0.36, 0.60), (shaped(blast.even(c, .55, puff, 0.02, 0.3, speed=.8), (0, 1), (.3, .5), (1, .05)), 0.44, 0.55))
                    for a, b, c in ((4.02, 14.422, 4.57), (1.92, 8.145, 6.63))]
    rush = ((55, -40), (100, 0), (900, 0), (2200, -5), (5000, -16), (10000, -36))
    made["bag_fill"] = [mix(2.7, (shaped(ballast.even(a, 2.1, rush, 0.2, 0.7, speed=.9), (0, .4), (.5, 1), (1, .5)), 0, 0.60), (straw.even(b, 1.5, under, 0.1, 0.5, speed=.7), 0.10, 0.95), (rec("flapping", 0, 24).even(c, .40, rush, 0.05, 0.25, speed=.6), 1.35, 0.60))
                        for a, b, c in ((1.2, .5, 6.055), (2.9, 4.2, 13.590))]
    return made


def animals(folder):
    """Gulls, terns and their nests, crabs on the rocks, and crickets after dark."""
    rec = recording(folder)
    near, gulls, shells, sand = rec("neargull"), rec("gulls"), rec("shells", 8, 20), rec("sand")
    made = {}
    call = ((500, -40), (900, -4), (1300, 0), (3600, 0), (5000, -4), (8000, -12), (13000, -28))
    made["gull"] = [mix(1.35, (near.even(3.58, 1.12, call, 0.03, 0.12), 0, 1.0)), mix(1.35, (gulls.even(1.72, 1.12, call, 0.03, 0.12), 0, 1.0)), mix(2.25, (gulls.even(5.72, .90, call, 0.03, 0.10), 0, 1.0), (gulls.even(6.78, .95, call, 0.03, 0.12), 1.06, .9)),
                    mix(1.05, (gulls.even(8.36, .80, call, 0.03, 0.12), 0, 1.0)), mix(1.25, (near.even(1.84, 1.0, call, 0.03, 0.14), 0, 1.0)), mix(1.75, (near.even(.58, .52, call, 0.02, 0.10), 0, .8), (gulls.even(9.98, .96, call, 0.03, 0.12), .56, 1.0))]
    thin = ((1500, -40), (2100, -8), (2700, 0), (4800, 0), (7000, -7), (12000, -20))
    shore = rec("terns", 0, 66, strength=2.0)
    made["tern"] = [mix(2.0, (shore.even(61.56, 1.75, thin, 0.03, 0.15), 0, 1.0)), mix(2.3, (shore.even(3.82, 2.05, thin, 0.03, 0.15), 0, 1.0)), mix(1.9, (shore.even(63.38, 1.65, thin, 0.03, 0.15), 0, 1.0))]
    flock = endless(m.load(m.fetch(folder, "nesting"), 1, 379.5, 15.0)[0], 3.0)
    made["colony"] = settled(eq(flock, ((250, -40), (500, -8), (900, -2), (1500, 0), (4500, 0), (7000, -8), (12000, -24))), 0.35)

    # eight small feet on stone
    foot = ((700, -40), (1300, -4), (2200, 0), (5500, 0), (8500, -8), (13000, -24))
    tips = (9.078, 9.322, 9.412, 9.541, 9.692, 9.742)
    def scuttle(steps, trail):
        rng = np.random.default_rng(int(trail * 10))
        at, parts = 0.0, []
        for i in range(steps):
            parts.append((shells.even(tips[rng.integers(len(tips))], .05, foot, 0.0006, 0.035, speed=rng.uniform(.95, 1.35)), at, rng.uniform(.45, 1.0) * (1 - .45 * i / steps)))
            at += rng.uniform(.018, .050)
        return mix(at + .20, *parts, (shaped(sand.even(trail, .60, SANDY, 0.05, 0.3, speed=.8), (0, 1), (1, .2)), 0, 0.12))
    made["crab"] = [scuttle(19, 7.3), scuttle(24, 9.4)]

    made["crab_claw"] = [m.even_out(usual(mix(.34, *[(shells.even(a, .05, foot, 0.0006, 0.035, speed=v), t, l) for a, v, t, l in snaps])), .5) for snaps in (((9.078, .80, 0, 1.0), (9.412, .90, .012, .5), (9.078, .86, .135, .8)), ((9.541, .75, 0, .8), (9.078, .78, .10, 1.0), (9.322, .9, .112, .5)))]
    # quick feet through dry leaves, in two or three rushes
    def skitter(*rushes):
        return mix(rushes[-1][1] + .42, *[(shaped(rec("twigs", 4.5, 12.8).even(a, l, LEAFY, 0.01, l * .5, speed=1.35), (0, 1), (.2, .5), (.35, 1), (.55, .4), (.7, .9), (1, .2)), t, w) for a, t, l, w in rushes])
    made["lizard"] = [skitter((12.76, 0, .24, .8), (9.45, .16, .30, 1.0), (13.20, .42, .26, .6)), skitter((9.80, 0, .30, 1.0), (13.02, .30, .22, .5), (12.76, .44, .30, .8))]
    ribbit = ((700, -40), (1200, -4), (1600, 0), (3000, 0), (4500, -8), (8000, -26))
    frog = rec("frog")
    made["frog"] = [mix(.55, (frog.even(1.33, .38, ribbit, 0.01, 0.08, speed=.80), 0, 1.0)), mix(.95, (frog.even(7.21, .38, ribbit, 0.01, 0.08, speed=.86), 0, .8), (frog.even(8.50, .32, ribbit, 0.01, 0.08, speed=.80), .46, 1.0))]

    # a quiet night: far crickets all the time and one near you that comes and goes. The sharp top is taken down
    dusk = ((900, -40), (1700, -6), (2600, 0), (4300, -2), (5500, -10), (9000, -26))
    far = endless(rec("crickets", strength=1.5).cut(20.6, 17.0, dusk, 0.0, 0.0), 3.0)
    one = endless(rec("chirps", 27, 20).cut(28.2, 17.0, dusk, 0.0, 0.0), 3.0)
    made["cricket_night"] = usual(far) + 0.45 * usual(one) * m.swell(len(one), [1, 2, 3], 0.15, 1.4)
    return made


def weather(folder):
    """Rain on wood and on the sea, thunder, a strong wind, and surf on rocks."""
    made = {}
    def bed(name, start, seconds, points, much=0.4, join=3.0):
        x = endless(m.load(m.fetch(folder, name), 1, start, seconds + join)[0], join)
        return settled(eq(x, points), much) if much else eq(x, points)
    made["rain"] = bed("roof", 51.0, 13.0, ((110, -40), (220, -6), (500, -1), (1000, 0), (5000, 0), (8000, -5), (13000, -16)))
    drops = ((130, -40), (280, -5), (600, 0), (5000, 0), (8000, -5), (13000, -16))
    made["rain_sea"] = usual(bed("searain", 12.0, 13.0, drops)) + 0.8 * usual(bed("gusts", 14.0, 13.0, drops))
    clap = ((28, -40), (42, 0), (2500, 0), (5000, -5), (9000, -18))
    def peal(name, start, seconds, into, out, strength=1.5):
        return fade(eq(recording(folder)(name, strength=strength).cut(start, seconds, ((20, 0),), 0.0, 0.0), clap), into, out)
    made["thunder"] = [peal("farclap", 0.04, 7.6, 0.02, 4.5), peal("thunderclaps", 0.16, 8.2, 0.02, 4.0), peal("rolling", 1.0, 8.4, 1.6, 4.5)]
    howl = ((55, -40), (100, -3), (220, 0), (1500, 0), (3500, -3), (8000, -12), (13000, -28))
    made["wind_strong"] = usual(bed("blustery", 28.0, 14.0, howl, 0.3)) + 0.45 * usual(bed("coldwind", 5.0, 14.0, howl, 0.3))
    made["waves_rocks"] = bed("rocks", 132.0, 15.0, ((60, -40), (110, 0), (4500, 0), (8000, -5), (13000, -18)), 0.25)
    return made


def hunting(folder):
    """Spear fishing and the fish that hunt you. Under water the sharp top of every sound is gone."""
    rec = recording(folder)
    stretch, band, bigband, blade, spool, ratchet, flesh, claps, straw, chisel, anvil, sand = rec("stretch", 8, 13), rec("band", 9, 20), rec("bigband", 28, 20), rec("blade", 2, 20), rec("spool"), rec("ratchet"), rec("flesh"), rec("claps", 18.9, 5), rec("straw", 0, 9), rec("chisel", 2, 20), rec("anvil", 10, 5), rec("sand")
    poles, limb, hollow, padded, clicks, arcs, bigcat, heart = rec("poles", 22, 32), rec("limb"), rec("hollow"), rec("padded", 2.4, 5.0), rec("clicks", 4, 12), rec("arcs"), rec("bigcat", 19, 18), rec("heart")
    rope, zipper, saddle = rec("rope"), rec("zipper"), rec("saddle", 16, 8)
    made = {}
    below = ((60, -40), (110, 0), (1500, 0), (3000, -5), (5500, -14), (10000, -34))
    rubber = ((160, -40), (300, 0), (1800, 0), (3500, -4), (7000, -14), (12000, -34))
    # rubber creaks quicker and higher as it gets tight, a hand rubs along it, and the catch holds it
    pulled = lambda x: shaped(revving(x, .84, (0, .80), (.6, 1.05), (1, 1.4)), (0, .35), (.7, 1), (.96, .8), (1, 0))
    made["band_stretch"] = [mix(1.05, (pulled(usual(stretch.even(a, 1.9, rubber, 0.06, 0.04, speed=1.6))), 0, .42), (pulled(usual(stretch.even(b, 1.6, rubber, 0.06, 0.04, speed=1.27))), 0, .38), (pulled(np.tile(usual(rope.even(c, .85, rubber, 0.1, 0.1, speed=v)), 2)), 0, .62), (pulled(np.tile(usual(saddle.even(d, .9, rubber, 0.05, 0.1)), 2)), 0, .55),
                                  (usual(clicks.even(10.485, .18, below, 0.001, 0.1, speed=.8)), .82, .60)) for a, b, c, v, d in ((8.32, 11.02, 1.27, 1.1, 16.45), (11.02, 13.60, 1.90, 1.2, 22.05), (13.60, 8.32, 1.27, 1.35, 16.60))]
    made["spear_shot"] = [mix(.72, (band.even(a, .26, below, 0.001, 0.18, speed=.92), 0, .75), (bigband.even(b, .34, below, 0.001, 0.25, speed=1.2), 0, .55), (blade.even(c, .30, below, 0.012, 0.2, speed=.95), .01, .80), (straw.even(d, .50, below, 0.08, 0.35, speed=.9), .10, .40))
                          for a, b, c, d in ((9.877, 34.562, 2.458, .5), (13.251, 28.543, 14.452, 2.3), (20.370, 46.994, 19.968, 4.4))]
    made["spear_hit_fish"] = [mix(.62, (flesh.even(a, .42, below, 0.002, 0.25, speed=.92), 0, 1.0), (padded.even(b, .30, LOW, 0.002, 0.2), 0, .50), (claps.even(c, .14, below, 0.001, 0.1, speed=.7), .004, .45), (straw.even(d, .45, below, 0.06, 0.3, speed=1.1), .06, .30))
                              for a, b, c, d in ((2.500, 3.150, 19.012, 1.2), (3.397, 5.775, 20.911, 3.3), (4.650, 4.965, 19.215, 5.1))]
    made["spear_hit_rock"] = [mix(.72, (chisel.even(a, .34, below, 0.002, 0.2, speed=.9), 0, 1.0), (ringing(anvil.even(b, .45, BLADE, 0.001, 0.2, speed=1.2), .08), 0, .30), (shaped(sand.even(c, .40, SANDY, 0.02, 0.3, speed=.7), (0, 1), (1, .2)), .06, .25), (thump(95, .03), 0, .12))
                              for a, b, c in ((7.560, 10.479, 7.30), (17.118, 12.597, 9.40), (4.680, 11.849, 10.35))]
    line = ((400, -40), (900, -3), (1600, 0), (5000, 0), (8000, -7), (13000, -24))
    whizz = np.tile(usual(spool.even(.60, .44, line, 0.02, 0.02)), 4)
    made["line_zip"] = [mix(long + .15, (shaped(revving(whizz, long, (0, 1.1), (.25, top), (1, 1.0)), (0, .4), (.15, 1), (.6, .6), (1, 0)), 0, .60), (usual(zipper.even(a, l, line, 0.03, 0.2, speed=v)), 0, .55), (usual(shaped(blade.even(b, .55, line, 0.05, 0.25, speed=.7), (0, 1), (1, .3))), 0, .60), (shaped(np.tile(usual(rope.even(1.27, .8, line, 0.05, 0.05, speed=1.8)), 2), (0, 1), (1, .2)), .05, .25))
                        for long, top, a, l, v, b in ((.75, 2.1, .30, .55, .80, 2.458), (.95, 1.8, 1.86, .60, .72, 14.452))]
    chest = ((35, -40), (52, 0), (260, 0), (520, -9), (1300, -32))
    made["heartbeat"] = [mix(.62, (heart.even(1.79, .56, chest, 0.01, 0.10), 0, 1.0))]
    # you feel this one before you hear it
    rumble = ((30, -40), (48, 0), (420, 0), (900, -9), (2200, -28))
    made["growl_low"] = [mix(2.7, (shaped(bigcat.even(a, l, rumble, 0.35, 0.8, speed=.82), (0, .4), (.6, 1), (1, .5)), 0, 1.0)) for a, l in ((22.10, 2.05), (32.80, 2.05))]
    jaw = ((70, -40), (130, 0), (2500, 0), (5000, -5), (9000, -18))
    made["bite_snap"] = [mix(.48, (x.even(a, .20, jaw, 0.001, 0.13, speed=v), 0, 1.0), (claps.even(c, .14, jaw, 0.001, 0.1, speed=.75), 0, .60), (limb.even(b, .20, jaw, 0.001, 0.14, speed=.85), .045, .50), (hollow.even(d, .30, LOW, 0.001, 0.2), 0, .50))
                         for x, a, v, c, b, d in ((poles, 38.848, .92, 19.012, 5.368, 3.402), (poles, 37.026, .85, 19.865, 9.828, 12.083), (limb, 13.162, .80, 20.911, 2.416, 14.882))]
    made["sting"] = [mix(.60, (band.even(a, .20, below, 0.001, 0.14, speed=1.35), 0, .8), (shaped(arcs.even(b, .34, ((600, -40), (1200, -4), (2200, 0), (3800, 0), (6000, -10), (11000, -28)), 0.004, 0.2, speed=.72), (0, 1), (.4, .4), (1, .05)), .015, .8), (straw.even(c, .30, below, 0.03, 0.2, speed=1.4), .03, .30)) for a, b, c in ((9.877, 5.95, 2.4), (27.624, 7.50, 4.6))]
    return made


def making(folder):
    """Fires, frying, the furnace, the anvil, the loom, the wheel and the kitchen."""
    rec = recording(folder)
    match, whoof, splash, blast, straw, bubbling, iron, bang, scraping, loom, shuttle, cloth, rope = rec("match", 0, 5), rec("whoof", 28, 7), rec("splash"), rec("blast"), rec("straw", 0, 9), rec("bubbling", 28, 94), rec("iron", 5, 11), rec("bang"), rec("scraping"), rec("loom"), rec("shuttle", 4.6, 6), rec("cloth"), rec("rope")
    anvil, hammer, knife, twigs, glassbell, lava, steam, hauled = rec("anvil", 7, 9), rec("hammer"), rec("knife"), rec("twigs", 4.5, 12.8), rec("glassbell", 8, 7), rec("lava", 0, 42), rec("steam", strength=1.0), rec("hauled", 0, 26)
    sliding, cycle, creak = rec("sliding", 2, 14), rec("cycle", 3, 8), rec("creak")
    made = {}
    def bed(name, start, seconds, points, much=0.4, join=2.5):
        return settled(eq(endless(m.load(m.fetch(folder, name), 1, start, seconds + join)[0], join), points), much)
    # a small fire: the soft flutter of the flame, and dry wood popping
    flame = ((90, -40), (180, -4), (500, 0), (3500, 0), (7000, -5), (12000, -18))
    pops = m.even_out(usual(eq(endless(m.load(m.fetch(folder, "campfire"), 1, 17.0, 12.0)[0], 2.0), ((250, -40), (600, 0), (6000, 0), (11000, -8)))) * 1.4, 0.6)
    made["fire"] = (usual(bed("woodfire", 10.5, 10.0, flame)) + pops)
    made["fire_light"] = [mix(2.1, (match.even(a, .60, ((250, -40), (600, -2), (1200, 0), (6000, 0), (10000, -8)), 0.002, 0.3), 0, .70), (shaped(whoof.even(b, l, flame, 0.10, 0.5, speed=.85), (0, .6), (.4, 1), (1, .4)), .34, 1.0)) for a, b, l in ((.62, 28.55, 1.30), (3.90, 33.62, 1.05))]
    fat = ((400, -40), (900, -4), (2000, 0), (6000, 0), (9000, -7), (14000, -22))
    made["sizzle"] = settled(m.even_out(usual(bed("frying", 20.5, 11.0, fat, 0.4)) * 1.6, 0.5), 0.3)
    roar = ((45, -40), (80, -4), (220, 0), (450, 5), (1200, 6), (2500, 2), (6000, -8), (11000, -26))
    made["furnace"] = usual(bed("furnace", 2.4, 10.0, roar, 0.4, 2.0)) + 0.6 * usual(bed("foundry", 8.0, 10.0, roar, 0.4, 2.0)) + 0.45 * usual(bed("woodfire", 24.5, 10.0, ((250, -40), (500, 0), (3000, 0), (6000, -8), (11000, -24)), 0.4, 2.0))
    plate = ((55, -40), (100, 0), (2500, 0), (5000, -4), (9000, -14), (14000, -28))
    mouth = rec("furnace", strength=1.0)
    made["furnace_open"] = [mix(2.4, (scraping.even(a, .60, plate, 0.03, 0.2, speed=.75), 0, .55), (iron.even(b, .40, plate, 0.002, 0.25, speed=.85), .04, .75), (bang.even(4.200, .40, plate, 0.002, 0.25), .70, .55), (shaped(mouth.even(c, 1.7, roar, 0.2, 0.9), (0, .3), (.35, 1), (1, .5)), .30, .90)) for a, b, c in ((1.90, 9.279, 3.0), (4.02, 5.776, 7.5))]
    thick = ((80, -40), (150, 0), (900, 0), (2200, -4), (5000, -14), (10000, -32))
    frying = rec("frying", 20, 12, 1.0)
    made["pour"] = [mix(2.3, (usual(shaped(lava.even(a, 1.9, thick, 0.15, 0.6, speed=v), (0, .5), (.4, 1), (1, .4))), 0, .75), (usual(shaped(steam.even(b, 1.9, fat, 0.25, 0.9, speed=.8), (0, .4), (.4, 1), (1, .2))), .08, .42), (usual(shaped(frying.even(c, 1.9, fat, 0.3, 0.9), (0, .3), (.5, 1), (1, .3))), .12, .40), (usual(shaped(mouth.even(d, 1.9, roar, 0.2, 0.9), (0, .4), (.5, 1), (1, .3))), 0, .45)) for a, v, b, c, d in ((2.6, .90, .5, 21.0, 3.0), (38.0, .84, 2.6, 26.0, 7.5))]
    # the hammer on hot iron: more thud than ring
    made["anvil"] = [mix(1.0, (ringing(anvil.even(a, .90, ((180, -40), (400, 0), (3500, 0), (6000, -5), (11000, -20)), 0.001, 0.4), .16), 0, 1.0), (hammer.even(b, .18, BODY, 0.001, 0.1, speed=.75), 0, .50), (thump(105, .03), 0, .16)) for a, b in ((7.841, 4.047), (9.632, 8.909), (11.849, 6.338), (13.724, 1.833))]
    # in it goes: a splash, a burst of steam, and the water boiling around the iron until it is cool
    made["quench"] = [m.even_out(usual(mix(2.4, (usual(splash.even(a, .60, ((110, -40), (300, -4), (650, 0), (5000, 0), (10000, -8)), 0.01, 0.4)), 0, .45), (usual(shaped(steam.even(b, 2.1, fat, 0.02, 1.2), (0, .6), (.06, 1), (.3, .6), (.6, .22), (1, .02))), .03, .95), (usual(shaped(frying.even(d, 2.1, fat, 0.1, 1.0), (0, .5), (.2, 1), (.6, .5), (1, .05))), .12, .42), (usual(straw.even(c, 1.3, thick, 0.1, 0.8, speed=1.2)), .10, .40))), .5) for a, b, c, d in ((4.20, .4, .5, 21.0), (6.15, 3.0, 4.3, 25.0))]
    # the shuttle runs across, and the beater comes down
    wood = ((90, -40), (170, 0), (2500, 0), (5000, -5), (10000, -16))
    made["loom"] = [mix(.78, (shaped(shuttle.even(a, .50, wood, 0.08, 0.10, speed=1.35), (0, .5), (1, 1)), 0, .38), (loom.even(b, .26, wood, 0.002, 0.16, speed=v), .34, 1.0), (loom.even(c, .16, wood, 0.002, 0.1), .02, .30)) for a, b, v, c in ((4.98, 7.526, .92, 2.880), (5.10, 8.595, .95, 4.013), (5.25, 10.243, .90, 7.739), (5.05, 10.803, .94, 9.673))]
    # a wheel going round: its soft rumble, a tick that comes and goes with every turn, and the foot board under it
    axle = usual(bed("carousel", 1.2, 9.6, ((160, -40), (300, -2), (600, 0), (2500, 0), (5000, -8), (10000, -24)), 0.4, 2.0))
    ticking = usual(np.tile(eq(endless(cycle.even(3.95, 2.3 * 1.3, ((700, -40), (1500, -3), (2500, 0), (4500, -3), (7000, -14), (11000, -30)), 0.0, 0.0, speed=.75)[:int(2.1 * RATE)], .5), ((700, -40), (1500, 0), (12000, 0))), 6)[:len(axle)])
    turn = np.sin(np.arange(len(axle)) * 2 * np.pi * 8 / len(axle))
    made["spin"] = axle * (.62 + .14 * turn) + ticking * (.26 + .16 * turn) + around(9.6, *[(usual(loom.even(b, .16, BODY, 0.004, 0.1, speed=.8)), t * .6 + .1, w) for t, (b, w) in enumerate(((2.880, .30), (4.013, .20)) * 8)], *[(usual(creak.even(5.38, .40, WOODEN, 0.08, 0.2, speed=1.5)), t * 2.4 + .4, .16) for t in range(4)])
    thread = ((500, -40), (1000, -3), (1800, 0), (5000, 0), (8000, -8), (13000, -26))
    made["sew"] = [m.even_out(usual(mix(.72, (cloth.even(a, .20, thread, 0.01, 0.1, speed=1.3), 0, .55), (shaped(cloth.even(b, .34, thread, 0.05, 0.14, speed=1.15), (0, .4), (.7, 1), (1, .3)), .16, 1.0), (rope.even(c, .30, thread, 0.05, 0.12, speed=1.5), .20, .25))), .45) for a, b, c in ((7.80, 68.62, 1.27), (10.40, 4.86, 1.90), (9.04, 7.80, 3.28))]
    # stone on stone with something between them: long strokes with a crunch in them
    grit = ((200, -40), (400, -3), (800, 0), (4500, 0), (8000, -8), (13000, -24))
    made["grind"] = settled(around(6.0, *[(usual(shaped(sliding.even(a, l, grit, 0.12, 0.2, speed=l / 1.0 * .95), (0, .5), (.5, 1), (1, .5))), t, w) for t, a, l, w in ((0, 6.33, .66, .80), (1.0, 5.55, .62, .85), (2.0, 9.52, .52, .80), (3.0, 12.72, .72, .85), (4.0, 6.36, .60, .75), (5.0, 2.96, .50, .80))],
                                *[(usual(hauled.even(a, 1.25, grit, 0.40, 0.45, speed=.95)), t, .62) for t, a in ((-.1, .9), (.9, 4.1), (1.9, 15.3), (2.9, 6.9), (3.9, 18.2), (4.9, 9.0))]), .5, .5)
    crisp = ((120, -40), (250, 0), (3500, 0), (7000, -6), (12000, -20))
    made["chop_board"] = [mix(.62, *[(knife.even(a, .10, crisp, 0.001, 0.05), t, w) for a, t, w in cuts], *[(twigs.even(b, .12, CHIPS, 0.004, 0.07), t, .28) for b, t in greens]) for cuts, greens in ((((.686, 0, 1.0), (1.384, .19, .85)), ((12.76, 0), (9.45, .19))), (((2.915, 0, .85), (4.395, .17, .9), (.686, .33, 1.0)), ((13.02, 0), (12.80, .17), (9.60, .33))), (((1.384, 0, 1.0),), ((9.80, 0),)))]
    pot = ((120, -40), (230, -2), (450, 0), (2200, 0), (5000, -8), (10000, -26))
    simmer = usual(m.even_out(usual(endless(bubbling.cut(28.5, 14.0, pot, 0.0, 0.0), 2.5)) * 1.8, 0.4))
    steady = endless(straw.cut(.3, 6.95, pot, 0.0, 0.0), 1.2)
    made["bubbling"] = settled(simmer + 0.75 * usual(np.concatenate([steady, steady])[:len(simmer)]), 0.5)
    ding = ((400, -40), (800, 0), (3500, 0), (6000, -8), (11000, -26))
    made["ready"] = [mix(1.3, (ringing(glassbell.even(8.764, 1.6, ding, 0.001, 0.5, speed=1.5), .26), 0, .8), (ringing(glassbell.even(8.764, 1.6, ding, 0.001, 0.5, speed=2.0), .30), .13, .6))]
    return made


def gathering(folder):
    """Plants, stones and sticks from the ground, the bag they go in, clothes, and a meal."""
    rec = recording(folder)
    twigs, leaves, rustle, limb, blade, boulder, chisel, sand, bag, buckle, cloth, padded = rec("twigs", 4.5, 12.8), rec("leaves"), rec("rustle"), rec("limb"), rec("blade", 2, 20), rec("boulder", 2, 7), rec("chisel", 2, 20), rec("sand"), rec("bag"), rec("buckle", 27, 4), rec("cloth"), rec("padded", 2.4, 5.0)
    coat, gear, chewing = rec("coat", 14, 41), rec("gear"), rec("chewing")
    made = {}
    stem = ((250, -40), (500, -2), (1000, 0), (5000, 0), (9000, -6), (14000, -20))
    made["pick_plant"] = [mix(.62, (x.even(a, .42, LEAFY, 0.03, 0.25), 0, .85), (limb.even(b, .10, stem, 0.001, 0.06, speed=1.25), .17, .60), (rustle.even(c, .30, LEAFY, 0.02, 0.18), .16, .50)) for x, a, b, c in ((twigs, 12.76, 3.24, 7.90), (leaves, 11.40, 9.70, 13.02), (twigs, 9.45, 12.90, 19.68))]
    made["cut_plant"] = [mix(.66, (blade.even(a, .24, ((900, -40), (1800, -3), (3000, 0), (6500, 0), (10000, -8), (15000, -26)), 0.02, 0.1, speed=1.3), 0, .55), (limb.even(b, .12, stem, 0.001, 0.08, speed=1.1), .10, .80), (rustle.even(c, .30, LEAFY, 0.006, 0.2), .10, .70), (leaves.even(d, .40, LEAFY, 0.05, 0.25), .16, .45)) for a, b, c, d in ((2.458, 9.70, 11.90, 25.90), (14.452, 15.63, 8.05, 51.95), (19.968, 3.24, 12.78, 17.90))]
    stone = ((140, -40), (300, 0), (3500, 0), (6500, -5), (11000, -18))
    made["stone_pick"] = [mix(.50, (chisel.even(a, .20, stone, 0.004, 0.12, speed=v), 0, .75), (boulder.even(b, .20, stone, 0.002, 0.14, speed=1.7), .05, .55), (sand.even(c, .30, SANDY, 0.02, 0.18), .02, .45)) for a, v, b, c in ((7.545, 1.1, 2.643, 2.64), (17.118, 1.2, 4.546, 6.99), (4.640, 1.05, 6.666, 9.15))]
    made["stone_drop"] = [mix(.72, (boulder.even(a, .50, stone, 0.002, 0.3, speed=v), 0, 1.0), (sand.even(b, .34, SANDY, 0.004, 0.2, speed=.85), .01, .45), (thump(78, .04), 0, .14)) for a, v, b in ((2.643, 1.25, 4.86), (4.546, 1.35, .80), (6.666, 1.18, 15.42))]
    canvas = ((160, -40), (320, -3), (700, 0), (3500, 0), (6500, -6), (12000, -20))
    clink = ((800, -40), (1800, -4), (3000, 0), (6000, -8), (12000, -20))
    made["bag_open"] = [mix(.85, (buckle.even(28.798, .10, clink, 0.002, 0.06, speed=.9), 0, .40), (bag.even(12.65, .36, canvas, 0.03, 0.18), .06, .80), (cloth.even(68.62, .34, canvas, 0.06, 0.2, speed=.85), .24, .70))]
    made["bag_close"] = [mix(.75, (cloth.even(4.86, .34, canvas, 0.04, 0.16, speed=.95), 0, .75), (bag.even(18.05, .34, canvas, 0.03, 0.18, speed=.92), .12, .80), (buckle.even(28.957, .10, clink, 0.002, 0.06, speed=.8), .42, .50))]
    made["item_move"] = [mix(.26, (bag.even(a, .18, canvas, 0.012, 0.1, speed=v), 0, .8), (cloth.even(b, .18, canvas, 0.03, 0.1, speed=1.2), .01, .5)) for a, v, b in ((.256, 1.15, 7.80), (1.059, 1.2, 10.40), (2.282, 1.1, 9.04))]
    made["item_put"] = [mix(.36, (padded.even(a, .24, BODY, 0.002, 0.16, speed=1.15), 0, .60), (bag.even(b, .22, canvas, 0.004, 0.14), .005, .80)) for a, b in ((3.150, 14.49), (4.965, .256), (5.775, 2.282))]
    worn = ((130, -40), (260, -2), (600, 0), (3500, 0), (7000, -7), (12000, -22))
    made["wear"] = [mix(.98, (coat.even(a, l, worn, 0.08, 0.25), 0, 1.0), (cloth.even(b, .34, worn, 0.06, 0.18, speed=.9), .30, .55), (bag.even(c, .36, worn, 0.06, 0.2, speed=.85), .46, .45)) for a, l, b, c in ((14.46, .62, 68.62, 12.65), (17.36, .58, 4.86, 18.05), (32.42, .55, 10.40, 36.87))]
    mesh = ((250, -40), (600, -4), (1500, 0), (5500, 0), (8500, -7), (13000, -22))
    made["wear_heavy"] = [mix(1.35, (gear.even(a, .70, mesh, 0.03, 0.3, speed=.85), 0, .80), (coat.even(b, .55, worn, 0.06, 0.25, speed=.85), .05, .80), (gear.even(c, .50, mesh, 0.02, 0.25, speed=.80), .52, .65), (buckle.even(28.798, .10, clink, 0.002, 0.06, speed=.7), .86, .60), (buckle.even(28.957, .10, clink, 0.002, 0.06, speed=.75), 1.0, .50)) for a, b, c in ((1.80, 14.46, 5.52), (7.12, 17.36, 3.34))]
    # one good bite and a few chews
    chew = ((130, -40), (260, 0), (3500, 0), (6000, -7), (11000, -24))
    made["eat"] = [m.even_out(usual(mix(1.5, (chewing.even(a, l, chew, 0.02, 0.18), 0, 1.0))), .6) for a, l in ((2.585, 1.33), (5.575, 1.30), (9.255, 1.05))]
    return made


def traders(folder):
    """Boats that come by: the horn, the old diesel, money changing hands, and guitars on the wireless."""
    rec = recording(folder)
    whistle, coinbox = rec("whistle", 50, 12), rec("coinbox", 7, 17)
    made = {}
    # a small ship's horn, played slower than it was so that it is round and friendly
    pipe = ((110, -40), (160, 0), (1200, 0), (2400, -7), (5000, -20), (9000, -38))
    made["boat_horn"] = [mix(3.7, (whistle.even(50.95, 1.95, pipe, 0.08, 0.4, speed=.72), 0, 1.0), (whistle.even(54.40, .9, pipe, 0.02, 0.8, speed=.72), 2.35, .30)), mix(3.1, (whistle.even(51.25, .42, pipe, 0.05, 0.12, speed=.72), 0, .9), (whistle.even(52.0, .95, pipe, 0.06, 0.3, speed=.72), .82, 1.0), (whistle.even(54.40, .6, pipe, 0.02, 0.5, speed=.72), 1.95, .25))]
    motor = ((42, -40), (75, 0), (500, 0), (1800, -5), (4500, -14), (9000, -30))
    def bed(name, start, seconds, points, much, join=2.5):
        return settled(eq(endless(m.load(m.fetch(folder, name), 1, start, seconds + join)[0], join), points), much)
    made["engine_idle"] = bed("diesel", 1.5, 11.0, motor, 0.3)
    made["engine_run"] = bed("dieselboat", 81.5, 11.0, motor, 0.3)
    silver = ((900, -40), (1600, -3), (2400, 0), (5500, 0), (8000, -7), (13000, -22))
    made["coins"] = [mix(.95, *[(coinbox.even(a, l, silver, 0.002, l * .6, speed=v), t, w) for a, l, v, t, w in clinks]) for clinks in (((7.840, .42, 1.0, 0, 1.0), (8.200, .40, 1.1, .28, .5)), ((15.222, .45, 1.05, 0, 1.0), (7.963, .30, 1.2, .30, .45)), ((23.175, .46, 1.0, 0, 1.0), (15.404, .30, 1.15, .24, .5)))]
    # two guitars in a waltz from long ago, heard through a small wooden wireless. The same bars come round twice in it, so the jump back is in time
    waltz = m.load(m.fetch(folder, "guitars"), 1, 44.88, 35.68 + .30)[0]
    box = ((170, -40), (300, -3), (600, 0), (2600, 0), (3800, -7), (5500, -22), (9000, -44))
    made["radio_music"] = eq(endless(waltz, .30), box)
    return made


FAMILIES = {"trees": trees, "ashore": ashore, "fishing": fishing, "metal": metal, "sailing": sailing, "diving": diving, "animals": animals, "weather": weather, "hunting": hunting, "making": making, "gathering": gathering, "traders": traders}
