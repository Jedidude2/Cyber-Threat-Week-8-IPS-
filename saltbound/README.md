# Saltbound

A first-person ocean survival game in the making, drawn like a comic book. You start on a scrap raft. The goal is to build a great ship and a great home island, then fill the island's pond, fish tank and trophy cabinet with what you find at sea. Saltbound is a working title.

**Stages 1 to 5 are in.** For one player, or two on a split screen, who can join and leave at any time.

| What you can do | How it works |
| --- | --- |
| Build a raft | Any shape, piece by piece, out of what drifts past. Paddle it, sail it, steer it, drop the anchor |
| Live off the sea | Rod fishing with a fight, spearfishing on one breath, crabs, eggs, coconuts and seaweed |
| Make things | A chain of benches: grill, furnace, workbench, loom, drying rack, grindstone, rain barrel, saw bench |
| Fell trees | Notch by notch, and the log is yours to carry, split or saw |
| Wear things | Clothes and armour with a job each, from a palm hat to a steel shark suit |
| Meet what bites | Four sharks, a moray, a titan triggerfish, stonefish, stingrays and barracuda, each with its own ways |
| Go places | A home island, a sandbar, gull rocks, a coral reef, a wreck to swim into and bring back to life, and further out a drowned lighthouse, a sunken plane, a pump platform, a sea arch and a sandbar that is only there for part of the day |
| Sail to Container Town | A grounded container ship, turned into a market and a home for some 25 people. Tie up, walk through it, talk, trade and sleep there |
| Take on jobs | Nine kinds: catch to order, salvage, delivery, rescue, hunt, repair, tow, stakeout and survey. Most have a twist, such as rivals after the same thing, or a client who lied. The town grows with every job you do |
| Find your way | A compass that shows up when it helps, and a chart in the log book that fills in as you get about |
| Ride out storms | You get a warning. Tie down what lies on deck, take in the sail and hold on. A storm takes loose cargo, but never a piece of the raft |
| Make a choice | Once the harbour boss trusts you, fetch the town's spare water filter off a drifting barge. What you do with it is up to you |
| Go deeper | A head torch, lift bags for what is too heavy to swim up with, and an air pump that one of you works while the other dives |
| Settle down | Build a house on the home island, furnish it, and hold off a rare raid |
| Collect | Living fish in a tank or a pond, treasure in a cabinet, and a log book that keeps count |
| Trade | Three skippers come by from time to time to buy, sell and order |

Still to come: raiders with guns that shoot back, the island fort, and the cruise ship town.

## Play it from the editor

1. Download **Godot 4.8**, the standard version, from [godotengine.org](https://godotengine.org/download).
2. Open it, choose **Import**, and pick `game/project.godot`.
3. Wait for the first import to finish, then press **F5**.

The very first time, Godot prints a few red lines about a font. It is looking for the font before it has imported it. They do not come back.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | W A S D | Left stick |
| Look | Mouse | Right stick |
| Jump, swim up, climb | Space | A |
| Sprint | Shift | Click the left stick |
| Crouch or dive | C | B |
| Use what is in your hands: throw, chop, cast, stab, build | Left click, or F | RT |
| Aim, bring back, turn a piece | Right click, or R | LT |
| Use, grab, drink, open | E | X |
| Haul up the anchor, raise the sail, tie down cargo | Hold E | Hold X |
| Throw a line ashore and tie up at a berth, cast off | Hold E | Hold X |
| Read the job board, talk | E | X |
| Let the anchor go, lower the sail, take or leave the boom and the tiller | E | X |
| At the tiller: steer, and scull where there is no wind. The sail sets itself | A and D, W | Left stick |
| Walk the boom round by hand | Walk | Left stick |
| Paddle ahead and backwards, or shove off from sand and rock | Left click, right click | RT, LT |
| Your bag, making things and what you wear | Tab | Y |
| Turn a page in the bag | Q and E | LB and RB |
| In the bag: do it, take half, drop it | Space, right click, G | A, LT, X |
| Put on a bandage | H | D-pad right |
| Log book, with your list of things to do and the chart | J | D-pad left |
| Head torch | T | D-pad down |
| Build mode, on and off | B | D-pad up |
| Take a piece apart, in build mode | Hold E | Hold X |
| Change tool or piece | Wheel, Z and X, or 1 to 9 | LB and RB |
| Menu | Escape | Menu button |
| Second player joins | From the menu | Menu button on another controller |

## Where things are

| Folder | What is in it |
| --- | --- |
| `game/scenes` | `world.tscn` is the one that runs. It puts together the raft, the player, the island and the sea |
| `game/scripts` | How everything behaves. Start with `player.gd`, `ship.gd`, `deck.gd` and `catalogue.gd` |
| `game/shaders` | The comic look: ink lines, stepped light, the sea and the sky |
| `game/assets` | Models, textures, sounds and fonts |
| `game/workshop` | The scene builder, the tests and the browser page. Never shipped with the game |
| `tools` | The Python scripts that made the art and cut the sounds out of real recordings |

## Easy things to change

| To change | Where | Setting |
| --- | --- | --- |
| What things cost | `game/scripts/catalogue.gd` | One line for each thing you can make |
| How much you can carry | `game/scripts/pockets.gd` | The numbers at the top |
| What jobs pay, and how often they go wrong | `game/scripts/jobs.gd` | `KINDS` and `TWISTS` at the top |
| What clothes and armour do | `game/scripts/outfit.gd` | One line for each thing you can wear |
| How much drifts past | Click `Drift` in `world.tscn` | `Every`, `Reach` and `Patch Every` |
| How fast you get thirsty, and how fast you heal | `game/scripts/needs.gd` | The numbers at the top |
| How keen the shark is | `game/scripts/shark.gd` | The numbers at the top |
| How rough the sea is | `game/scripts/sea.gd` | `roughness`: 0 is flat, 1 is a breeze, 2 is rough |
| How fast you move and how high you jump | Click the player in `player.tscn`, then look in the Inspector | `Walk Speed`, `Sprint Speed`, `Jump Height` |
| How heavy the raft feels | Click `Raft` in `raft.tscn` | `Bounce` and `Swing` |
| How fast the raft goes | `game/scripts/paddle_tool.gd`, `sail.gd` and `tiller.gd` | `PUSH`, `PULL` and `BITE` at the top. `TOP` in `ship.gd` is the most it will ever do |
| How many fish are in the lagoon | Click `LagoonFish` in `home_island.tscn` | `Shoals` and `Each` |
| How loud your steps are | `game/scripts/player_sounds.gd` | `STEP`: one number for each kind of ground. 10 less sounds about half as loud |

## Scripts for building and testing

These need Linux with Python, ffmpeg and xvfb. Set `GODOT` to where the Godot program is.

| Command | What it does |
| --- | --- |
| `./test.sh` | Plays the game by itself and checks almost 3,000 things: the hook, building any shape of raft by hand, every price, thirst, sharks, fishing, trees, houses, the wreck, trading, saving and loading, two players, every menu with a controller, and a very slow computer. Takes about 15 minutes. Add a name, such as `./test.sh shark`, to run only one |
| `./test.sh horizon` | Sweeps the camera round and looks for glitches in the picture |
| `./test.sh hitch` | Shows everything in the game for the first time and checks that none of it makes the picture stop. Takes up to 40 minutes without a graphics card |
| `./listen.sh` | Records what you hear in ten places and checks that none of them is too loud or too quiet. Also needs numpy |
| `./export.sh` | Makes the Windows and browser versions in `builds` |
| `./record.sh tour.mp4` | Records a short tour |
| `./build.sh` | Rebuilds the scenes from `game/workshop/build_scenes.gd` |

To see how fast the game moves along, let a pretend person play the first 20 minutes. It prints when each thing got built, and how the fights went:

`godot --headless --path game --fixed-fps 60 --script res://workshop/tests/run.gd -- playthrough minutes=20 seed=1 skill=0.6`

**`build.sh` overwrites the files in `game/scenes`.** Once you move things around by hand in the editor, stop using it, or your changes are lost.

Everything here that was made by someone else is listed in [CREDITS.md](CREDITS.md).
