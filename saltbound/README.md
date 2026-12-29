# Saltbound

A first-person ocean survival game in the making, drawn like a comic book. You start on a scrap raft. The goal is to build a great ship and a great home island, then fill the island's pond, fish tank and trophy cabinet with what you find at sea. Saltbound is a working title.

**Stage 1 is done.** You start on four floor pieces with a hook. Pull in what drifts past, build the raft in any shape you like, make drinking water, and keep a shark off it. The home island is there to visit, and gets its own stage next. One player for now, and split screen comes later.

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
| Throw the hook, stab, build | Left click, or F | RT |
| Bring the hook back, turn a piece | Right click, or R | LT |
| Use, grab, drink | E | X |
| Your bag, making things and what you wear | Tab | Y |
| Turn a page in the bag | Q and E | LB and RB |
| In the bag: do it, take half, drop it | Space, right click, G | A, LT, X |
| Put on a bandage | H | D-pad right |
| Build mode, on and off | B | D-pad up |
| Take a piece apart, in build mode | Hold E | Hold X |
| Change tool or piece | Wheel, or Z and X | LB and RB |
| Menu | Escape | Menu button |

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
| What clothes and armour do | `game/scripts/outfit.gd` | One line for each thing you can wear |
| How much drifts past | Click `Drift` in `world.tscn` | `Every`, `Reach` and `Patch Every` |
| How fast you get thirsty, and how fast you heal | `game/scripts/needs.gd` | The numbers at the top |
| How keen the shark is | `game/scripts/shark.gd` | The numbers at the top |
| How rough the sea is | `game/scripts/sea.gd` | `roughness`: 0 is flat, 1 is a breeze, 2 is rough |
| How fast you move and how high you jump | Click the player in `player.tscn`, then look in the Inspector | `Walk Speed`, `Sprint Speed`, `Jump Height` |
| How heavy the raft feels | Click `Raft` in `raft.tscn` | `Bounce` and `Swing` |
| How many fish are in the lagoon | Click `LagoonFish` in `home_island.tscn` | `Shoals` and `Each` |
| How loud your steps are | `game/scripts/player_sounds.gd` | `STEP`: one number for each kind of ground. 10 less sounds about half as loud |

## Scripts for building and testing

These need Linux with Python, ffmpeg and xvfb. Set `GODOT` to where the Godot program is.

| Command | What it does |
| --- | --- |
| `./test.sh` | Plays the game by itself and checks more than 500 things: the hook, building any shape of raft by hand, every price, thirst, the shark, saving and loading, falling in and climbing out, every menu with a controller, and a very slow computer. Takes about 4 minutes. Add a name, such as `./test.sh shark`, to run only one |
| `./test.sh horizon` | Sweeps the camera round and looks for glitches in the picture |
| `./test.sh hitch` | Shows everything in the game for the first time and checks that none of it makes the picture stop |
| `./listen.sh` | Records what you hear in ten places and checks that none of them is too loud or too quiet. Also needs numpy |
| `./export.sh` | Makes the Windows and browser versions in `builds` |
| `./record.sh tour.mp4` | Records a short tour |
| `./build.sh` | Rebuilds the scenes from `game/workshop/build_scenes.gd` |

To see how fast the game moves along, let a pretend person play the first 20 minutes. It prints when each thing got built, and how the fights went:

`godot --headless --path game --fixed-fps 60 --script res://workshop/tests/run.gd -- playthrough minutes=20 seed=1 skill=0.6`

**`build.sh` overwrites the files in `game/scenes`.** Once you move things around by hand in the editor, stop using it, or your changes are lost.

Everything here that was made by someone else is listed in [CREDITS.md](CREDITS.md).
