"""The sounds of stage 5: storms, the harbour, the town by day and by night, tools, machines, signals and people.

Usage:  python make_sounds.py <folder for the recordings> <output folder> [family ...]      this file is used by that one

Everything is cut from real recordings in the same way as the earlier sounds. CREDITS.md says where they come from.
Each entry is a list of versions. The numbers are: where to start in the recording, how long, and how loud next to the others.
"""
import numpy as np
import make_sounds as m
from make_sounds import RATE, fade, eq, layers, slower, thump, usual
from more_sounds import AIR, BODY, LOW, WOODEN, endless, mix, recording, ringing, settled, shaped

m.SOURCES.update({
    # storms
    "prairie": ("SSE_Library_WIND", "GENERAL/WIND_Jim Cook?s wind; bluster; prairie wind_CS_USC.wav"),
    "rumbling": ("SSE_Library_WIND", "GENERAL/WIND_Whistling wind; good rumble_CS_USC.wav"),
    "arctic": ("SSE_Library_WIND", "GENERAL/WIND_Cold Arctic wind_CS_USC.wav"),
    "bigwaves": ("Red_Library_Water_2", "R25-03-Four Big Ocean Waves.wav"),
    "northsea": ("aporee_65330_75450", None),   # a storm on the North Sea, Slaughden
    "breakers": ("aporee_69555_80980", None),   # big waves, Ile d'Yeu
    "flatroof": ("SSE_Library_RAIN", "INTERIOR/RAINInt_Rain on a flat roof_CS_USC.wav"),
    "kitchenroof": ("SSE_Library_RAIN", "WOOD/RAINWood_Rain on kitchen roof_CS_USC.wav"),
    "downpour": ("Red_Library_Nature_Rain", "R23-32-Rain Downpour.wav"),
    "lisbon": ("aporee_24875_28859", None),     # thunder over Lisbon
    "coogee": ("aporee_38617_44131", None),     # an electrical storm just off the coast, Western Australia
    "lake": ("aporee_50981_58164", None),       # thunder over a lake, Chuncheon
    "oulu": ("aporee_50040_57225", None),       # thunder from a window, Oulu
    "balcony": ("aporee_10272_16622", None),    # thunder that never stops, from a balcony in Poznan
    # the harbour
    "buoy": ("SSE_Library_BELLS", "MISC/BELLMisc-BOUY_Bell buoy_CS_USC.wav"),
    "speedboat": ("Red_Library_Boats", "R05-44-Speed Boat.wav"),
    "waterwood": ("Red_Library_Water_2", "R23-43-Water Against Wood.wav"),
    "woodenboat": ("Red_Library_Water_2", "R23-36-Water Against Wooden Boat.wav"),
    "dock": ("SSE_Library_BOATS", "MISC/BOATMisc-CREAKS_Boat creaking; moving against dock_CS_USC.wav"),
    "masts": ("aporee_34708_39904", None),      # ropes ringing on masts in a port at night, Ploumanach
    # the town
    "foodmarket": ("aporee_41177_46990", None), # a food market, Juvisy
    "ramblas": ("aporee_21584_25098", None),    # a food market, Barcelona
    # hands and tools
    "metalstairs": ("Red_Library_Footsteps_4", "R11-41-Walking Up Metal Stairs.wav"),
    "stonefloor": ("Red_Library_Footsteps_2", "R10-50-Footsteps On Hard Stone.wav"),
    "carhood": ("SSE_Library_METAL", "IMPACT/METLImpt_Man falling on car hood; foley_CS_USC.wav"),
    "clinks": ("SSE_Library_METAL", "IMPACT/METLImpt_Misc metal hitting metal; good tone; bad_CS_USC.wav"),
    "boxdrag": ("Red_Library_Foley_Props_2", "R18-33-Drag Wood Box on Wood Floor.wav"),
    "flare": ("SSE_Library_FIRE", "WHOOSH/FIREWhsh_Flare whoosh_CS_USC.wav"),
    "gurgles": ("Red_Library_Water_1", "R13-57-Heavy Water Gurgles.wav"),
    "boxes": ("Red_Library_Foley_Props_5", "R27-13-Creak Open and Boxes Fall.wav"),
    "wreckage": ("Red_Library_Crashes", "R25-09-Big Sustained Crash - Wood and Metal.wav"),
    "fireworks": ("aporee_52768_60287", None),  # New Year fireworks a valley away, Malvern
    "fuse": ("SSE_Library_FIRE", "SIZZLE/FIRESizz_Fuse burning_CS_USC.wav"),
    "pencil": ("Red_Library_Foley_Props_1", "R09-64-Pen or Tape Scratches.wav"),
    "running": ("Red_Library_Footsteps_3", "R11-08-Running on a Tile or Wooden Floor.wav"),
    "cell": ("SSE_Library_DOORS", "PRISON/DOORPrisn_Shaking prison cell door; or other metal_CS_USC.wav"),
    "cashbag": ("Red_Library_Foley_Props_5", "R27-31-Bag of Treasure Moves or Spills.wav"),
    "money": ("Red_Library_Foley_Props_1", "R15-81-Metal Clanking Coins.wav"),
    "note": ("Red_Library_Foley_Props_2", "R17-42-Paper Rattling.wav"),
    # machines, fire and signals
    "crane": ("SSE_Library_MACHINES", "CONSTRUCTION/MACHCnst_Crane; or other construction equipment; idle_CS_USC.wav"),
    "burst": ("SSE_Library_WATER", "STEAM/WATRStm_Large burst of steam_CS_USC.wav"),
    "hugesparks": ("SSE_Library_ELECTRICITY", "SPARKS/ELECSprk_Huge hissing electric sparks nearby_CS_USC.wav"),
    "muffledfire": ("Red_Library_Fire", "R09-68-Slightly Muffled Fire.wav"),
    "rumblefire": ("SSE_Library_FIRE", "BURNING/FIREBurn_Fire burning with rumble; without crackle_CS_USC.wav"),
    "gasflame": ("Red_Library_Air_Industry", "R30-16-Gas Flame Hisses and Sputters.wav"),
    "filling": ("Red_Library_Water_2", "R27-10-Water Pours into Tub.wav"),
    "foghorn": ("SSE_Library_HORNS", "AIR POWERED/HORNAir_Fog horn with echo_CS_USC.wav"),
    "pipe": ("Red_Library_Bells_Horns_Whistles", "R21-45-High-Pitched Whistle.wav"),
    "shopbell": ("Red_Library_Bells_Horns_Whistles", "R04-62-Shop Bell.wav"),
    "tom": ("JorgeTheCatMeowing", None),        # a cat that meows a lot
    "crowd": ("Red_Library_Ambience_2", "R15-74-Crowd Shouting and Clapping.wav"),
    "dial": ("SSE_Library_COMMUNICATIONS", "RADIO/COMRadio_Small transistor radio scanning the dial_CHS_USC.wav"), # voices of an old broadcast between the static
    "waltz": ("loc-jukebox-13857-over-the-waves", None), # an accordion, before 1923
})

QUALITY = {"storm_wind": 1, "storm_sea": 1, "rain_deck": 1, "market": 1, "market_night": 1, "outboard": 2, "thunder_near": 2, "thunder_far": 0, "buoy_bell": 2,
    "crane_motor": 1, "fire_smoke": 1, "water_in": 2, "radio_static": 1, "accordion": 1, "tune": 1, "fog_horn": 1, "steam": 3, "spark_big": 3, "crowd_cheer": 2, "crate_smash": 3} # name: how finely a sound is stored, see more_sounds.py

FAR = ((26, -40), (40, 0), (160, 2), (400, -2), (900, -10), (2200, -24), (5000, -44)) # what is left of a sound that comes from miles away
PLATE = ((55, -40), (95, 0), (900, 0), (2500, -2), (5000, -8), (9000, -20), (14000, -34))
WET = ((110, -40), (300, -4), (650, 0), (6000, -1), (11000, -10))
HAND = ((250, -40), (450, -6), (800, 0), (3000, 0), (6000, -8), (11000, -20))
LINE = ((300, -40), (520, -5), (900, 0), (2600, 0), (5000, -9), (9000, -24))


def bed(folder, name, start, seconds, points, much=0.3, join=3.0):
    """A stretch of a recording as an endless loop, toned, with what stands out in it pushed down a little."""
    x = m.load(m.fetch(folder, name), 1, start, seconds + join)[0]
    return settled(eq(endless(x, join), points), much)


def storm(folder):
    """Wind and sea with the bottom left in, so that you feel them, rain on boards, and thunder with a crack or without."""
    rec = recording(folder)
    made = {}
    # one wide roar, gusts on top of it, and the thin cry the wind makes in rope and rails
    roar = ((32, -40), (52, -2), (110, 2), (400, 0), (1200, -3), (3000, -9), (7000, -20), (12000, -36))
    cry = ((260, -40), (450, -6), (700, 0), (1500, -3), (2600, -14), (5000, -36))
    made["storm_wind"] = usual(bed(folder, "prairie", 8.6, 15.0, roar)) + 0.8 * usual(bed(folder, "rumbling", 32.0, 15.0, roar)) + 0.26 * usual(bed(folder, "arctic", 20.0, 15.0, cry, 0.5))
    # long swells breaking on each other, with the low push of a real gale at sea under them
    surge = ((34, -40), (52, 0), (200, 1), (1500, 0), (4000, -4), (8000, -11), (13000, -26))
    push = ((36, -40), (55, 0), (150, 0), (420, -5), (1500, -14), (5000, -30))
    spray = ((300, -40), (700, -4), (1400, 0), (5000, -1), (9000, -9), (14000, -24))
    made["storm_sea"] = usual(bed(folder, "bigwaves", 8.0, 17.0, surge)) + 0.6 * usual(bed(folder, "northsea", 342.0, 17.0, push)) + 0.35 * usual(bed(folder, "breakers", 98.0, 17.0, spray))
    # drops you could count nearest to you, on boards, and a downpour all round
    drops = ((100, -40), (190, -6), (420, 0), (4500, 0), (8000, -6), (13000, -18))
    made["rain_deck"] = usual(bed(folder, "flatroof", 3.0, 10.2, drops, 0.3, 1.9)) + 0.7 * usual(bed(folder, "kitchenroof", 0.2, 10.2, drops, 0.3, 1.9)) + 0.5 * usual(bed(folder, "downpour", 16.0, 10.2, drops, 0.4, 1.9))

    # right above you: the sky tears, then all of it rolls away. The bottom is a little stronger than it was, for the chest
    tear = ((26, -40), (38, 1), (80, 4), (250, 1), (2500, 0), (6000, -6), (11000, -22))
    def peal(name, start, seconds, points, into, out):
        return fade(eq(m.load(m.fetch(folder, name), 1, start, seconds)[0], points), into, out)
    made["thunder_near"] = [peal("lisbon", 52.72, 7.0, tear, 0.004, 4.0), peal("lisbon", 130.17, 6.4, tear, 0.004, 4.2),
                            layers(7.4, (usual(peal("coogee", 135.0, 6.4, tear, 0.01, 3.5)), 0, 1.0), (usual(peal("lake", 277.7, 6.6, FAR, 0.3, 4.4)), 0.5, 0.55))]
    made["thunder_far"] = [peal("oulu", 14.8, 8.2, FAR, 0.8, 4.6), peal("coogee", 3.8, 7.8, FAR, 0.5, 4.2), peal("balcony", 189.2, 8.0, FAR, 0.4, 4.4)]
    return made


def harbour(folder):
    """Bells out on the water, small boats, mooring up, and water where it should not be."""
    rec = recording(folder)
    buoy, waterwood, woodenboat, dock, rope, creak, ripple, hollow, board = rec("buoy", 0, 44, 2.0), rec("waterwood"), rec("woodenboat"), rec("dock"), rec("rope"), rec("creak"), rec("ripple"), rec("hollow"), rec("board", 0, 14)
    cloth, saddle, tub, splash, pail, glug, handpump, gurgles, squeal, chains = rec("cloth"), rec("saddle"), rec("tub", 4, 50.7), rec("splash"), rec("pail"), rec("glug"), rec("handpump"), rec("gurgles"), rec("squeal"), rec("chains")
    made = {}

    # a big bell that the sea rings: slower than it was, so it is deeper. Sometimes the clapper hits twice
    bronze = ((180, -40), (300, -2), (500, 0), (2500, 0), (4500, -6), (8000, -20))
    made["buoy_bell"] = [mix(3.7, (ringing(buoy.even(a, l, bronze, 0.001, 1.2, speed=.80), 1.5), 0, 1.0)) for a, l in ((3.965, 2.9), (7.455, 2.9), (35.285, 1.95), (39.215, 1.4))]

    # an outboard at a steady speed, close by
    motor = ((60, -40), (95, 0), (600, 0), (2200, -3), (5000, -11), (9000, -26))
    made["outboard"] = bed(folder, "speedboat", 1.0, 7.0, motor, 0.2, 2.0)

    # a hull against a hull or a pontoon: a hollow knock, wood that gives a little, water that gets out of the way
    hull = ((55, -40), (90, 0), (500, 0), (1500, -3), (4000, -12), (9000, -30))
    slosh = ((120, -40), (300, -3), (650, 0), (4500, -2), (9000, -14))
    made["boat_bump"] = [mix(1.30, (waterwood.even(a, .34, hull, 0.002, 0.22, speed=v), 0, 1.0), (hollow.even(b, .50, LOW, 0.002, 0.3, speed=.85), 0, 0.55), (woodenboat.even(8.455, .40, hull, 0.003, 0.25, speed=v), 0.03, 0.4), (creak.even(c, .55, WOODEN, 0.08, 0.25, speed=.75), 0.10, 0.22), (ripple.even(d, .95, slosh, 0.08, 0.5, speed=.9), 0.05, 0.34))
                         for a, v, b, c, d in ((14.405, .82, 12.083, 1.50, 37.35), (12.825, .88, 2.687, 7.40, 60.10), (33.735, .78, 3.402, 5.50, 28.10))]

    # made fast: the rope takes the weight, the pontoon groans, and the raft lies still
    taut = ((90, -40), (170, 0), (700, 0), (2600, 0), (5000, -8), (9000, -24))
    made["mooring"] = [mix(2.6, (rope.even(a, 1.25, LINE, 0.15, 0.3, speed=.85), 0.0, 0.50), (dock.even(b, l, taut, 0.12, 0.45, speed=.86), 0.45, 1.0), (waterwood.even(c, .34, hull, 0.002, 0.22, speed=.8), 1.30, 0.55), (hollow.even(2.687, .50, LOW, 0.002, 0.3, speed=.85), 1.30, 0.35), (ripple.even(d, 1.3, slosh, 0.2, 0.7, speed=.85), 1.0, 0.30))
                       for a, b, l, c, d in ((1.30, 3.10, 1.5, 12.825, 37.35), (4.10, 5.90, 1.5, 35.325, 60.10))]
    # round the post, through, and pull it down hard
    made["rope_tie"] = [mix(1.05, (rope.even(a, .34, LINE, 0.05, 0.14), 0, 0.55), (cloth.even(b, .32, HAND, 0.05, 0.16), 0.02, 0.45), (rope.even(c, .40, LINE, 0.06, 0.12, speed=.9), 0.38, 0.85), (cloth.even(d, .30, HAND, 0.04, 0.16), 0.40, 0.45), (board.even(e, .22, BODY, 0.002, 0.14), 0.74, 0.50))
                        for a, b, c, d, e in ((1.27, 7.80, 1.90, 4.86, 2.383), (2.40, 10.40, 4.46, 7.80, 6.819), (3.28, 68.62, 1.34, 9.04, 9.361))]
    # let go: it runs through your hand and drops on the boards
    made["rope_slip"] = [mix(0.95, (rope.even(a, .62, LINE, 0.03, 0.2, speed=1.35), 0, 0.75), (shaped(cloth.even(b, .60, HAND, 0.04, 0.2, speed=1.1), (0, .5), (.6, 1), (1, .3)), 0, 0.55), (board.even(c, .26, BODY, 0.002, 0.16), 0.50, 0.55), (cloth.even(d, .30, HAND, 0.01, 0.2), 0.50, 0.40))
                         for a, b, c, d in ((1.30, 68.62, 4.761, 9.04), (4.30, 10.40, 7.823, 4.86))]

    # out with it: the pail goes in, comes up full, and its water lands over the side
    tin = ((140, -40), (260, 0), (2400, 0), (5000, -8), (9000, -22))
    made["bail"] = [mix(1.75, (board.even(k, .24, BODY, 0.002, 0.16), 0, 0.35), (ringing(pail.even(p, .40, tin, 0.002, 0.25, speed=.9), .09), 0.01, 0.22), (tub.even(a, .62, WET, 0.04, 0.3), 0.03, 0.80), (shaped(cloth.even(c, .45, AIR, 0.12, 0.2, speed=.8), (0, .3), (.6, 1), (1, .5)), 0.50, 0.25), (splash.even(b, .85, WET, 0.03, 0.5), 0.82, 1.0))
                    for k, p, a, c, b in ((2.383, 0.385, 17.75, 7.80, 4.18), (9.361, 16.835, 31.95, 10.40, 6.12), (6.819, 0.385, 36.40, 68.62, 9.78))]
    # a lever down and up: it sucks, gulps, and spits
    shaft = ((60, -40), (120, 0), (1800, 0), (4000, -5), (9000, -20))
    gulp = ((70, -40), (140, 0), (900, 0), (2200, -6), (6000, -18))
    made["pump_hand"] = [mix(1.30, (handpump.even(a, .55, shaft, 0.005, 0.22, speed=v), 0, 0.75), (shaped(gurgles.even(b, .60, gulp, 0.08, 0.25, speed=.85), (0, .3), (.5, 1), (1, .5)), 0.06, 0.60), (handpump.even(c, .40, shaft, 0.004, 0.2, speed=v * .92), 0.58, 0.60), (tub.even(d, .60, WET, 0.05, 0.4), 0.62, 0.50), (glug.even(14.722, .12, gulp, 0.004, 0.08, speed=.7), 0.60, 0.40))
                         for a, v, b, c, d in ((16.50, .95, 1.0, 13.79, 22.10), (13.11, .92, 5.1, 9.755, 24.30), (10.30, 1.0, 7.6, 17.055, 26.40))]
    return made


def town(folder):
    """The murmur of a small market, and what is left of it after dark."""
    made = {}
    # two markets at once, so that nobody in it can be understood. The voices are a crowd, never a person
    murmur = ((110, -40), (200, -3), (380, 0), (1800, 0), (3200, -5), (6000, -14), (11000, -30))
    made["market"] = usual(bed(folder, "foodmarket", 249.5, 21.0, murmur, 0.45)) + 0.7 * usual(bed(folder, "ramblas", 6.0, 21.0, murmur, 0.45)) + 0.35 * usual(bed(folder, "foodmarket", 206.0, 21.0, murmur, 0.45))
    # ropes ringing on masts, water under the pontoons, and a few people still up, somewhere behind a wall
    behind = ((100, -40), (180, 0), (500, 0), (1000, -7), (2200, -20), (5000, -40))
    port = ((70, -40), (140, -4), (300, 0), (3000, 0), (5000, -4), (8000, -10), (13000, -24))
    made["market_night"] = usual(bed(folder, "masts", 12.0, 21.0, port, 0.35)) + 0.38 * usual(bed(folder, "foodmarket", 262.0, 21.0, behind, 0.45))
    return made


def hands(folder):
    """Steps on iron and on boards at a run, tools, crates, doors, and what you do with your fingers."""
    rec = recording(folder)
    carhood, metalstairs, clinks, squeal, ratchet, boxdrag, dragged, creak, poles, chop, boxes, wreckage = (rec(n) for n in ("carhood", "metalstairs", "clinks", "squeal", "ratchet", "boxdrag", "dragged", "creak", "poles", "chop", "boxes", "wreckage"))
    cloth, paper, note, pencil, running, cell, jail, slam, board, cashbag, money, bag, buckle, scraping, hammer = (rec(n) for n in ("cloth", "paper", "note", "pencil", "running", "cell", "jail", "slam", "board", "cashbag", "money", "bag", "buckle", "scraping", "hammer"))
    made = {}

    # the roof of a container: thin steel over nothing. It gives a little and booms, and your sole scrapes on it
    roof = ((55, -40), (90, 0), (330, 0), (900, -5), (2200, -13), (5000, -24), (9000, -38))
    sole = ((220, -40), (450, -4), (900, 0), (2500, 0), (5000, -7), (9000, -22))
    made["container_step"] = [mix(.54, (ringing(carhood.even(a, .44, roof, 0.007, 0.25, speed=v), .13), 0.012, 1.0), (metalstairs.even(b, .30, sole, 0.006, 0.18, speed=.92), 0, w), (thump(88, .045), 0.012, 0.12))
                              for a, v, b, w in ((24.390, .92, .95, .42), (36.090, .86, 5.10, .36), (37.700, .95, 9.25, .46), (39.460, .84, 1.53, .38), (41.230, .90, 9.80, .44), (26.260, .82, 1.53, .30))]
    # rock and concrete
    slab = ((70, -40), (115, 0), (800, 0), (2500, -2), (5000, -9), (9000, -24))
    made["step_stone"] = [mix(.32, (rec("stonefloor").even(a, .30, slab, 0.006, 0.16, speed=.94), 0, 1.0)) for a in (.835, 1.485, 4.305, 7.525, 8.915, 28.195)]
    # somebody running over the pontoons
    planks = ((60, -40), (100, 0), (900, 0), (3000, -3), (6000, -10), (10000, -26))
    made["footsteps_run"] = [mix(l, (running.even(a, l - .02, planks, 0.004, 0.15, speed=.94), 0, 1.0)) for a, l in ((5.51, 1.55), (8.46, 1.55), (6.62, 1.45), (1.88, 1.10))]

    # a spanner: it bites, you lean on it, the nut gives way with a squeak and a click
    steel = ((300, -40), (600, -3), (1200, 0), (4000, 0), (7000, -6), (12000, -22))
    rust = ((250, -40), (500, 0), (2200, 0), (4000, -8), (8000, -28))
    made["spanner"] = [mix(.95, (ringing(clinks.even(a, .34, steel, 0.001, 0.2), .06), 0, .62), (squeal.even(b, .34, rust, 0.06, 0.12, speed=v), .13, .30), (ratchet.even(c, .14, steel, 0.001, 0.09), .46, .72), (ratchet.even(d, .14, steel, 0.001, 0.09, speed=.94), .60, .60), (buckle.even(1.40, .12, steel, 0.002, 0.08), .02, .14))
                       for a, b, v, c, d in ((20.87, 1.00, .60, 9.64, 9.98), (21.84, 2.10, .52, 10.56, 9.64), (23.80, 3.05, .64, 19.11, 10.56), (25.04, 1.60, .48, 22.06, 9.98))]
    # blows on plate, some way off, with the walls giving a little of it back
    plate = ((160, -40), (320, 0), (1500, 0), (2600, -4), (5000, -12), (9000, -28))
    def blows(*hits):
        x = layers(2.1, *[(ringing(rec("anvil").even(a, .85, plate, 0.001, 0.4, speed=v), .15), t, w) for a, v, t, w in hits])
        return fade(x + sum(np.pad(eq(x, ((200, -40), (400, -2), (1500, -3), (4000, -16))), (int(d * RATE), 0))[:len(x)] * w for d, w in ((.067, .20), (.121, .13), (.198, .08))), 0.0004, 0.5)
    made["hammering"] = [blows((7.841, .90, 0, .8), (8.77, .90, .52, 1.0), (9.632, .90, 1.02, .9)), blows((11.849, .92, 0, 1.0), (13.10, .92, .47, .55), (13.724, .92, .98, 1.0)), blows((14.66, .88, 0, .9), (15.51, .88, .61, 1.0))]

    # a crate on a wet deck: it sticks, slides and sticks again
    crate = ((55, -40), (90, 0), (400, 1), (1800, 0), (4000, -5), (8000, -18), (12000, -32))
    made["crate_slide"] = [mix(1.45, (shaped(boxdrag.even(a, 1.35, crate, 0.08, 0.35, speed=v), (0, .5), (.35, 1), (.75, .9), (1, .4)), 0, 1.0), (dragged.even(b, .9, crate, 0.10, 0.4, speed=.9), .22, .45), (creak.even(c, .55, WOODEN, 0.1, 0.25, speed=.8), .40, .16))
                           for a, v, b, c in ((1.90, .95, 5.91, 1.50), (3.55, .92, 9.07, 7.40), (18.30, .95, 13.95, 5.50))]
    # and one that doesn't stop in time
    smash = ((40, -40), (65, 0), (400, 1), (2500, 0), (5000, -4), (9000, -14), (14000, -30))
    made["crate_smash"] = [mix(2.1, (poles.even(36.75, .60, smash, 0.001, 0.35, speed=v), 0, 1.0), (chop.even(23.43, .90, smash, 0.002, 0.4, speed=v), .015, .75), (shaped(boxes.even(a, l, smash, 0.02, 0.6), (0, 1), (.5, .7), (1, .2)), .05, .62), (shaped(wreckage.even(b, 1.5, smash, 0.05, 0.8), (0, 1), (1, .2)), .10, .34), (thump(62, .07), 0, .20)) for v, a, l, b in ((.92, 30.40, 1.6, .60), (.84, 69.16, 1.5, 11.36))]

    # an iron door in a wall of containers, and locker doors that somebody shakes
    door = ((55, -40), (90, 0), (700, 0), (2500, -3), (5000, -9), (9000, -24))
    made["gate_iron"] = [mix(2.35, (jail.even(a, l, ((180, -40), (350, 0), (2500, 0), (4500, -8), (9000, -26)), 0.10, 0.12, speed=.92), 0, .34), (jail.even(b, 1.2, door, 0.001, 0.7, speed=.85), t, 1.0), (slam.even(1.000, .52, LOW, 0.002, 0.3), t, .30)) for a, l, b, t in ((5.10, 1.15, 6.49, 1.22), (9.90, 1.15, 11.34, 1.20))]
    tin = ((110, -40), (200, 0), (2000, 0), (4000, -4), (8000, -14), (12000, -28))
    made["locker_rattle"] = [mix(l + .05, (cell.even(a, l, tin, 0.01, 0.25, speed=.95), 0, 1.0)) for a, l in ((1.12, 1.05), (7.74, 1.15), (9.93, 1.20))]
    # a wheel with rust in it, a quarter turn
    dry = ((160, -40), (320, 0), (2400, 0), (4500, -7), (9000, -24))
    made["valve_turn"] = [mix(1.15, (shaped(squeal.even(a, .85, dry, 0.08, 0.2, speed=v), (0, .5), (.4, 1), (1, .5)), 0, .55), (shaped(scraping.even(b, .75, dry, 0.08, 0.25, speed=.8), (0, .4), (.5, 1), (1, .4)), .04, .60), (rec("iron").even(c, .30, door, 0.002, 0.2, speed=w), .82, .42)) for a, v, b, c, w in ((1.00, .50, 1.20, 9.279, .85), (2.10, .46, 3.40, 5.776, .9), (3.05, .54, 5.60, 9.279, .95))]
    # a little shutter with a spring in it, on a lamp or a camera
    snap = ((300, -40), (700, 0), (4000, 0), (8000, -8), (13000, -24))
    made["shutter"] = [mix(.30, (rec("lights").even(2.279, .09, snap, 0.001, 0.05, speed=1.15), 0, 1.0), (ratchet.even(9.98, .09, snap, 0.001, 0.06), .055, .35), (rec("lights").even(3.831, .12, snap, 0.001, 0.08), .115, .75))]

    # paper off a nail, paper onto one, a page that turns, a pencil, and coins in a bag
    sheet = ((280, -40), (600, -4), (1300, 0), (5000, -1), (8000, -7), (13000, -22))
    made["note_take"] = [mix(.62, (paper.even(a, .46, sheet, 0.02, 0.2), 0, 1.0), (note.even(b, .36, sheet, 0.04, 0.18), .12, .45), (board.even(2.383, .12, BODY, 0.002, 0.08), 0, .14)) for a, b in ((10.05, 2.21), (13.78, 22.48))]
    made["note_pin"] = [mix(.72, (paper.even(12.30, .36, sheet, 0.03, 0.18), 0, .62), (note.even(4.25, .30, sheet, 0.04, 0.14), .14, .30), (hammer.even(4.047, .16, BODY, 0.001, 0.1, speed=1.25), .36, .85), (board.even(6.819, .20, BODY, 0.002, 0.14), .36, .35))]
    made["page_talk"] = [mix(.42, (note.even(3.30, .34, ((260, -40), (550, -3), (1200, 0), (3500, -2), (6000, -10), (10000, -26)), 0.06, 0.2, speed=.9), 0, 1.0))]
    lead = ((350, -40), (800, -1), (1500, 0), (3000, 0), (4500, -5), (6500, -13), (10000, -28))
    made["sketch"] = [mix(l + .02, (pencil.even(a, l, lead, 0.01, 0.08, speed=.92), 0, 1.0)) for a, l in ((1.28, .42), (1.82, .40), (2.31, .46))]
    silver = ((500, -40), (1100, -4), (2200, 0), (5500, 0), (8000, -6), (13000, -20))
    made["coins_bag"] = [mix(.80, (bag.even(b, .40, HAND, 0.02, 0.2), 0, .40), (money.even(a, .34, silver, 0.002, 0.2), .10, .75), (money.even(c, .30, silver, 0.002, 0.2, speed=.94), .30, .55), (cashbag.even(d, .34, silver, 0.01, 0.2, speed=.92), .12, .30), (board.even(9.361, .20, BODY, 0.002, 0.14), .42, .30)) for a, b, c, d in ((1.26, 12.65, .34, 2.75), (2.82, 18.05, 1.26, 3.45))]
    # something as big as a boat against the side of the raft
    under = ((30, -40), (48, 0), (300, 0), (900, -4), (2500, -14), (7000, -34))
    made["thud_big"] = [mix(1.5, (rec("ram").even(3.84, .8, under, 0.003, 0.5, speed=v), 0, 1.0), (rec("hollow").even(a, .55, LOW, 0.002, 0.3, speed=.7), .01, .8), (thump(46, .10), 0, .30), (creak.even(b, .9, WOODEN, 0.15, 0.4, speed=.6), .20, .22), (rec("ripple").even(c, 1.1, ((120, -40), (300, -3), (650, 0), (4500, -2), (9000, -14)), 0.05, 0.6, speed=.85), .12, .26)) for v, a, b, c in ((.9, 12.083, 1.50, 37.35), (.8, 2.687, 7.40, 60.10))]
    return made


def machines(folder):
    """The goods lift, steam, sparks, a fire that smokes and is put out, and water coming in."""
    rec = recording(folder)
    made = {}
    # an old electric winch under load
    winch = ((50, -40), (80, 0), (700, 0), (2200, -4), (5000, -12), (9000, -28))
    made["crane_motor"] = bed(folder, "crane", 96.0, 6.5, winch, 0.3, 1.5)
    # the motor runs down, the brake drops in
    door = ((55, -40), (90, 0), (700, 0), (2500, -3), (5000, -9), (9000, -24))
    tail = m.load(m.fetch(folder, "crane"), 1, 96.0, 3.0)[0]
    def run_down(speed):
        place = np.cumsum(np.interp(np.linspace(0, 1, int(.62 * RATE)), (0, .5, 1), (speed, speed * .75, speed * .25)))
        return eq(np.interp(place, np.arange(len(tail)), tail), winch) * np.interp(np.linspace(0, 1, int(.62 * RATE)), (0, .1, .6, 1), (0, 1, .6, 0))
    made["crane_stop"] = [mix(1.75, (usual(run_down(v)), 0, .32), (usual(rec("jail").even(a, 1.1, door, 0.001, 0.7, speed=w)), .42, 1.0), (usual(rec("chains").even(c, .60, ((200, -40), (450, 0), (3000, 0), (6000, -10), (10000, -28)), 0.02, 0.4)), .52, .16)) for v, a, w, c in ((1.0, 6.49, .78, 3.0), (.94, 17.33, .84, 6.0))]

    wet = ((180, -40), (400, -3), (900, 0), (4500, -1), (8000, -8), (13000, -24))
    made["steam"] = [mix(2.4, (shaped(rec("burst").even(.39, 2.3, wet, 0.03, 1.2), (0, .7), (.08, 1), (.4, .7), (.75, .25), (1, .05)), 0, 1.0))]
    arc = ((90, -40), (180, 0), (3500, 0), (7000, -5), (12000, -20))
    made["spark_big"] = [mix(1.35, (shaped(rec("hugesparks").even(a, 1.25, arc, 0.002, 0.5), (0, 1), (.3, .8), (.7, .4), (1, .1)), 0, 1.0), (thump(70, .05), 0, .14), (rec("arcs").even(b, .20, arc, 0.001, 0.14), .02, .30)) for a, b in ((.18, 5.74), (.62, 7.60))]
    # more smoke than flame: a dull breathing roar with few crackles
    dull = ((50, -40), (85, 0), (500, 0), (1500, -4), (4000, -9), (8000, -20), (12000, -34))
    made["fire_smoke"] = usual(bed(folder, "muffledfire", 1.0, 8.5, dull, 0.35, 2.0)) + 0.4 * usual(bed(folder, "rumblefire", 1.0, 8.5, dull, 0.35, 2.0)) + 0.45 * usual(bed(folder, "campfire", 12.0, 8.5, ((250, -40), (500, 0), (3000, 0), (6000, -6), (11000, -22)), 0.35, 2.0))
    fat = ((250, -40), (600, -4), (1300, 0), (5000, 0), (8000, -6), (13000, -20))
    made["hiss_out"] = [mix(1.6, (shaped(rec("steam").even(a, 1.5, fat, 0.01, 0.8), (0, .8), (.08, 1), (.4, .5), (1, .05)), 0, 1.0), (shaped(rec("gasflame").even(b, 1.2, fat, 0.02, 0.8), (0, 1), (.3, .6), (1, .1)), .03, .35), (rec("splash").even(c, .40, WET, 0.01, 0.25), 0, .28)) for a, b, c in ((1.0, 2.0, 4.18), (3.2, 6.0, 9.78))]
    # a hole below the waterline
    inside = ((80, -40), (150, 0), (900, 1), (3000, 0), (6000, -7), (11000, -24))
    made["water_in"] = usual(bed(folder, "filling", 4.4, 7.5, inside, 0.45, 1.5)) + 0.45 * usual(bed(folder, "gurgles", 1.0, 7.5, ((70, -40), (130, 0), (900, 0), (2500, -8), (6000, -24)), 0.4, 1.5))
    return made


def signals(folder):
    """What calls you from far off, the radio, and two small tunes of the story."""
    rec = recording(folder)
    made = {}
    horn = ((40, -40), (60, 0), (400, 0), (1000, -4), (2500, -14), (6000, -34))
    made["fog_horn"] = [fade(eq(slower(m.load(m.fetch(folder, "foghorn"), 1, .10, 5.2)[0], 1.47), horn), 0.08, 3.0)]
    pipe = ((900, -40), (1500, 0), (3500, 0), (5500, -8), (9000, -24))
    made["whistle"] = [mix(1.5, (rec("pipe").even(1.73, 1.32, pipe, 0.02, 0.2, speed=.95), 0, 1.0)), mix(1.62, (rec("pipe").even(4.08, 1.46, pipe, 0.02, 0.2, speed=.95), 0, 1.0))]
    brass = ((500, -40), (1000, 0), (4500, 0), (7000, -8), (12000, -24))
    # a hand flare goes up with a thump and a long breath. Up there it breaks open and burns
    flame = ((75, -40), (130, 0), (1000, 0), (3000, -3), (6000, -9), (11000, -24))
    fizz = ((800, -40), (1700, 0), (4500, 0), (7500, -8), (12000, -24))
    made["flare"] = [mix(2.0, (rec("flare").even(.25, .75, flame, 0.002, 0.4, speed=v), 0, 1.0), (shaped(rec("whoof").even(a, 1.6, flame, 0.03, 0.9, speed=1.1), (0, 1), (.3, .6), (1, .05)), .05, .65), (shaped(rec("fuse").even(b, 1.8, fizz, 0.05, 0.9), (0, 1), (1, .05)), .05, .28)) for v, a, b in ((.95, 16.96, 1.0), (1.05, 28.59, 3.0))]
    pop = ((45, -40), (80, 0), (700, 0), (2000, -2), (5000, -9), (9000, -26))
    made["flare_pop"] = [mix(2.4, (ringing(rec("fireworks", 50, 20, 1.5).even(55.14, .90, pop, 0.002, 0.5), .30), 0, 1.0), (shaped(rec("fuse").even(2.0, 2.2, fizz, 0.05, 1.2), (0, 1), (.5, .6), (1, .05)), .06, .24))]
    made["lift_bell"] = [mix(1.5, (ringing(rec("shopbell").even(4.69, 1.4, brass, 0.001, 0.8, speed=.86), .42), 0, 1.0))]

    # the set on the wall: a small speaker, so no deep notes and no high ones
    box = ((250, -40), (420, 0), (2600, 0), (3600, -10), (6000, -32))
    made["radio_static"] = usual(bed(folder, "dial", 31.6, 3.4, box, 0.6, 0.8))
    made["radio_click"] = [mix(.26, (rec("recorder").even(a, .16, ((300, -40), (600, 0), (4000, 0), (7000, -8), (12000, -24)), 0.001, 0.1), 0, 1.0), (rec("dial", 30, 6, 1.0).even(b, .20, box, 0.01, 0.15), .02, .25)) for a, b in ((6.712, 32.4), (74.64, 33.6))]
    made["radio_call"] = [mix(1.5, (rec("recorder").even(6.712, .16, box, 0.001, 0.1), 0, .5), (rec("tuner").even(3.0, 1.3, box, 0.05, 0.3), .06, .9), (rec("dial", 30, 6, 1.0).even(32.2, 1.4, box, 0.05, 0.3), .04, .4))]

    # a waltz somebody plays two rooms away
    away = ((180, -40), (320, 0), (1500, 0), (2400, -8), (4000, -22), (7000, -40))
    made["accordion"] = settled(eq(endless(m.load(m.fetch(folder, "waltz"), 1, 68.82, 41.10 + .30)[0], .30), away), 0.6, 3.0)
    # and a few bars of it, for somebody who walks past with one
    made["tune"] = [fade(m.even_out(usual(eq(m.load(m.fetch(folder, "waltz"), 1, a, 6.6)[0], ((200, -40), (340, 0), (2200, 0), (3400, -10), (6000, -36)))), 0.5), 0.25, 1.4) for a in (28.92, 82.0)]
    # a lie comes out: one low note that sinks, and wood that gives
    low = ((55, -40), (90, 0), (500, 0), (1500, -8), (4000, -26))
    made["lie_reveal"] = [mix(2.2, (ringing(rec("bell").even(0.622, 1.0, low, 0.01, 0.4, speed=.46), .75), 0, 1.0), (rec("groan").even(23.75, 1.3, low, 0.4, 0.6, speed=.74), .05, .28))]
    return made


def people(folder):
    """A crowd that is pleased with you, a cat, and a kettle on the boil."""
    rec = recording(folder)
    made = {}
    many = ((140, -40), (260, -2), (500, 0), (3000, 0), (5500, -6), (10000, -22))
    made["crowd_cheer"] = [mix(3.2, *[(shaped(rec("crowd").even(a, l, many, l * .15, l * .4, speed=v), (0, .6), (.3, 1), (.6, .8), (1, .2)), t, w) for a, l, v, t, w in ((18.05, 2.9, 1.0, 0, 1.0), (22.95, 2.5, .94, .12, .85), (27.0, 1.2, 1.06, .35, .8), (19.40, 2.0, 1.1, .30, .7), (5.0, .9, .92, .8, .35))])]
    # the cat of the docks
    fur = ((380, -40), (650, 0), (4500, 0), (7500, -8), (12000, -26))
    made["cat"] = [mix(l + .06, (rec("tom").even(a, l, fur, 0.03, 0.14), 0, 1.0)) for a, l in ((32.47, .72), (26.76, .62), (29.12, .66))]
    boil = ((160, -40), (300, 0), (1800, 0), (4000, -6), (9000, -22))
    made["kettle"] = [mix(2.6, (shaped(rec("bubbling").even(5.0, 2.4, boil, 0.3, 0.8), (0, .5), (.6, 1), (1, .4)), 0, 1.0), (rec("steam").even(2.0, 1.8, ((900, -40), (2000, 0), (5000, 0), (9000, -12)), 0.5, 0.8), .45, .22), *[(rec("clinks").even(a, .10, ((700, -40), (1500, 0), (5000, 0), (9000, -14)), 0.001, 0.07), t, w) for a, t, w in ((20.87, .52, .12), (21.84, .66, .08), (23.80, 1.20, .10), (25.04, 1.31, .07), (20.87, 1.84, .10))])]
    return made


FAMILIES = {"storm": storm, "harbour": harbour, "town": town, "hands": hands, "machines": machines, "signals": signals, "people": people}
