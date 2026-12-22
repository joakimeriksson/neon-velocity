# Five concept racers

Installed asset mapping:

- `player.glb`: Needle — ivory/red spearhead
- `ai_0.glb`: Fork — yellow twin-prong
- `ai_1.glb`: Manta — teal/ivory delta
- `ai_2.glb`: Brute — orange heavy pods
- `ai_3.glb`: Wraith — purple/silver outriggers

The existing race loader uses these filenames automatically. No gameplay scripts
or project settings need modification. Restart the race after Godot imports the files.

All five are built by script from the concept sheet: `tools/blender/build_needle.py` for the
Needle and `tools/blender/build_fleet.py` for the other four, 12-16k triangles each. They point
along -Z and carry EngineL/EngineR/Headlight/Cockpit/TipL/TipR empties and hinged FlapL/FlapR
airbrakes. The scale of an Engine empty is the size of that engine, which sizes its flame.
Liveries are kept rather than replaced by a runtime team tint.

The game's current common collision shape remains active. Broad/short silhouettes
such as Manta occupy less of its length; tune collision later if precise contact matters.

`antigravity-reference/` contains the original concept, actual mesh previews, and
the Python source of the first low-poly versions. `antigravity-model-manifest.json` records actual bounds
and triangle counts for these game-scaled files.
