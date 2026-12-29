# Saltbound

A first-person ocean survival game in the making, drawn like a comic book. You start on a scrap raft. The goal is to build a great ship and a great home island, then fill the island's pond, fish tank and trophy cabinet with what you find at sea. Saltbound is a working title.

**Stage 0 is done.** One person, a floating raft, and the island that will become home. You can walk, sprint, jump, swim, dive, climb and put the lantern out. There is nothing to collect or build yet.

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
| Use | E | X |
| Menu | Escape | Menu button |

## Where things are

| Folder | What is in it |
| --- | --- |
| `game/scenes` | `world.tscn` is the one that runs. It puts together the raft, the player, the island and the sea |
| `game/scripts` | How everything behaves. Start with `player.gd`, `ship.gd` and `sea.gd` |
| `game/shaders` | The comic look: ink lines, stepped light, the sea and the sky |
| `game/assets` | Models, textures, sounds and fonts |
| `game/workshop` | The scene builder, the tests and the browser page. Never shipped with the game |
| `tools` | The Python scripts that made the art and cut the sounds out of real recordings |

## Easy things to change

| To change | Where | Setting |
| --- | --- | --- |
| How rough the sea is | `game/scripts/sea.gd` | `roughness`: 0 is flat, 1 is a breeze, 2 is rough |
| How fast you move and how high you jump | Click the player in `player.tscn`, then look in the Inspector | `Walk Speed`, `Sprint Speed`, `Jump Height` |
| How heavy the raft feels | Click the raft in `raft.tscn` | `Bounce` and `Swing` |
| How many fish are in the lagoon | Click `LagoonFish` in `home_island.tscn` | `Shoals` and `Each` |
| How loud your steps are | `game/scripts/player_sounds.gd` | `STEP`: one number for each kind of ground. 10 less sounds about half as loud |

## Scripts for building and testing

These need Linux with Python, ffmpeg and xvfb. Set `GODOT` to where the Godot program is.

| Command | What it does |
| --- | --- |
| `./test.sh` | Plays the game by itself and checks 76 things: standing still on a moving deck, falling in from every side, climbing back out, coming ashore, every menu with a controller, and a very slow computer |
| `./test.sh horizon` | Sweeps the camera round and looks for glitches in the picture |
| `./listen.sh` | Records what you hear in ten places and checks that none of them is too loud or too quiet. Also needs numpy |
| `./export.sh` | Makes the Windows and browser versions in `builds` |
| `./record.sh tour.mp4` | Records a short tour |
| `./build.sh` | Rebuilds the scenes from `game/workshop/build_scenes.gd` |

**`build.sh` overwrites the files in `game/scenes`.** Once you move things around by hand in the editor, stop using it, or your changes are lost.

Everything here that was made by someone else is listed in [CREDITS.md](CREDITS.md).
