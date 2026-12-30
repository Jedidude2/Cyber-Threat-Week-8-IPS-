"""Checks that nothing stored in a scene got lost on its way into the exported game.

Usage: GODOT=<the Godot program> python3 tools/same_in_the_build.py <game folder> <exported .exe or .pck>

It has happened: Godot drops a packed list from a scene when the script gives its default as [ ] instead of PackedVector3Array(). Everything is
fine in the editor then, and in the build the people of the town walk through the walls."""
import collections, os, subprocess, sys, tempfile

# The export sets these on pages that fill the screen, where they make no difference.
FINE = {"grow_horizontal", "grow_vertical"}


def main(game, pack):
    game, pack = os.path.abspath(game), os.path.abspath(pack)
    godot, script = os.environ.get("GODOT", "godot"), game + "/workshop/contents.gd"
    scenes = sorted(os.path.relpath(os.path.join(d, f), game).replace(os.sep, "/")
                    for d, _, files in os.walk(game + "/scenes") for f in files if f.endswith(".tscn"))
    with tempfile.TemporaryDirectory() as tmp:
        with open(tmp + "/list", "w") as f:
            f.write("\n".join(scenes))
        runs = []
        for title, how, where in (("loose", ["--path", "."], game), ("packed", ["--main-pack", pack], tmp)):
            os.mkdir(tmp + "/data_" + title)
            runs.append(subprocess.Popen([godot, "--headless", *how, "--script", script], cwd=where, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                        env={**os.environ, "LIST": tmp + "/list", "OUT": f"{tmp}/{title}", "XDG_DATA_HOME": tmp + "/data_" + title}))
        for r in runs:
            r.wait(timeout=600)
        loose, packed = read(tmp + "/loose"), read(tmp + "/packed")
    wrong = [(k, v, packed.get(k, "not there")) for k, v in loose.items() if packed.get(k) != v and k[2] not in FINE]
    print(f"{len(scenes)} scenes with {len(loose):,} values, {len(wrong)} of them different in the build")
    for k, v, w in wrong[:20]:
        print(f"  {k[0]}  {k[1]}  {k[2]}:  {v[:60]}  ->  {w[:60]}")
    return 1 if wrong or len(loose) < 1000 else 0


def read(path):
    seen, out = collections.Counter(), {}
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            part = line.rstrip("\n").split("|", 3)
            if len(part) == 4:
                seen[tuple(part[:3])] += 1
                out[(*part[:3], seen[tuple(part[:3])])] = part[3]
    return out


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:3]))
