# ruin_run hookup (First Try Map 2)

Same rules as Shipyard. Copy the file into the project and don't rescale it.

- file: /workspace/polycount/exports/ruin_run.glb (926,932 bytes). Suggested project path: res://assets/models/maps/ruin_run/ruin_run.glb
- size: walled play area 60 x 44 m (x -30 to 30, z -22 to 22). MinimapBounds is 64 x 48 m (x -32 to 32, z -24 to 24). The highest point is the summit shrine cap at y 51.0. The Spawn_4 deck is at y 44.0. Background jungle hills sit outside the play box and reach x -48 to 51, z -40 to 40.
- tri count: 13,643 visible tris. Add 1,084 hidden collision tris, which are thrown away on import.
- pivot: the map origin is Godot (0, 0, 0). The basin floor (water / Ground) is at y 0. Sand banks are at y 0.30.
- axes: Godot +X east, +Y up, -Z north. Y-up glTF in meters, import scale 1.0. Every mesh has identity rotation and scale 1, except the Wallbang_/Ricochet_ panels and their Frame_ meshes, which keep their facing (local +Z = face normal), the same as Shipyard.
- layout: the stepped temple is on the west, the waterfall cliff on the north, the river wall on the south, and the rope bridge on the east. The open turquoise basin is in the middle.

## Spawns (empties at the player's feet; yaw about +Y; forward is -Z at yaw 0)

| Node | Position (x, y, z) | Yaw / facing | Drop |
|---|---|---|---|
| Spawn_1 | (4.00, 6.00, 12.25) | 0, north (EASY, River Wall) | 5.7 m onto the sand bank (6.0 m to the water) |
| Spawn_2 | (26.45, 16.50, -0.50) | 90, west (MEDIUM, Rope Bridge) | 16.5 m to the water |
| Spawn_3 | (6.00, 28.00, -15.00) | 180, south (HARD, Waterfall Ledge) | 28.0 m to the water |
| Spawn_4 | (-9.00, 44.00, 0.00) | -90 (same as 270), east (EXPERT, Temple Summit) | 43.7 m onto the temple-foot sand (44.0 m to the water) |

Each spawn has 0.45 m of solid deck in front of the feet, then the drop. Spawn_3 and Spawn_4 stand on the rounded tip of a stone diving-board ledge. Spawn_1 stands on the river-wall top, and Spawn_2 on the bridge deck.

## Targets (empties at the dummy center, 0.9 m above the platform top; Shipyard convention; don't model dummies)

| Node | Center (x, y, z) | Platform top y | Platform |
|---|---|---|---|
| Target_1 | (1.00, 1.50, -8.50) | 0.60 | pale stone plinth |
| Target_2 | (4.00, 1.35, 2.00) | 0.45 | sand island + pale slab |
| Target_3 | (7.00, 2.30, -5.50) | 1.40 | pale stone plinth |
| Target_4 | (9.00, 1.40, 6.00) | 0.50 | sand island + pale slab |
| Target_5 | (12.50, 1.80, -10.00) | 0.90 | pale stone plinth |
| Target_6 | (14.50, 2.70, 0.50) | 1.80 | pale stone plinth |
| Target_7 | (18.50, 1.50, -5.00) | 0.60 | sand island + pale slab |
| Target_8 | (20.00, 2.00, 6.50) | 1.10 | pale stone plinth |
| Target_9 | (1.50, 1.90, 7.50) | 1.00 | pale stone plinth |

Sightlines: every spawn eye (feet + 1.6 m) sees every target, 36 of 36. The check ran against every mesh in the file, at the dummy's center, head (+0.6) and knee (-0.5).

MinimapBounds is an empty with two children: Min at (-32, 0, -24) and Max at (32, 0, 24).

## Bonus surfaces (names lose -col on import)

| Node (in .glb / after import) | Center (x, y, z) | Normal (faces) | Size | Trick line |
|---|---|---|---|---|
| Wallbang_RuinNorth-col / Wallbang_RuinNorth | (-5.00, 1.50, -9.83) | (1, 0, 0), east | 2.4 x 2.4 x 0.08 | From inside the north ruin courtyard (eye at -8.0, 1.9, -10.5), shoot through it to Target_1 |
| Wallbang_RuinSouth-col / Wallbang_RuinSouth | (-5.00, 1.50, 10.58) | (1, 0, 0), east | 2.4 x 2.4 x 0.08 | From inside the south ruin courtyard (eye at -8.0, 1.9, 12.0), shoot through it to Target_9 |
| Ricochet_SkipStone-col / Ricochet_SkipStone | (5.00, 0.75, -2.00) | (0.48, 0.85, 0.22), up and east | 2.4 x 2.0 x 0.12 | From Spawn_4, aim at the plate; the bounce hits Target_6 (passes 0.09 m from its center) |
| Ricochet_Obelisk-col / Ricochet_Obelisk | (22.50, 3.50, -11.50) | (-0.86, -0.02, 0.51), west-southwest | 2.0 x 2.6 x 0.12 | From Spawn_1, aim at the plate; the bounce hits Target_5 (passes 0.05 m from its center) |

None of these panels sit on a direct spawn-to-target line, so the main sightlines stay clean. The gunmetal Frame_SkipStone and Frame_Obelisk meshes sit behind the plates and have no collision. A bullet meets only the amber or cyan body.

## Ladders (caution-yellow grab rails, FT10a style; pivot = rail bottom center)

| Node | Rail bottom (x, y, z) | Top empty | outward | y_min | y_max | hang_top_y |
|---|---|---|---|---|---|---|
| Ladder_TempleTerrace | (-10.20, 0.30, -3.50) | Ladder_TempleTerrace_Top (-10.20, 5.50, -3.50) | (1, 0, 0) | 0.3 | 6.5 | 5.5 |
| Ladder_RiverWall | (9.00, 0.30, 11.65) | Ladder_RiverWall_Top (9.00, 6.00, 11.65) | (0, 0, -1) | 0.3 | 7.0 | 6.0 |

Ladder_TempleTerrace climbs the east face of temple tier 1, up to the 3 m deep terrace at y 5.5. Ladder_RiverWall climbs the north face of the river wall, up to the Spawn_1 deck at y 6.0. The rails have no collision (Shipyard convention); the wall behind them does. Rungs are spaced 0.3 m apart, and the rails stick up 1.0 m above the top deck.

## Godot import suffixes

- `-col` (the 2 Wallbang and 2 Ricochet panels): the MeshInstance3D keeps its visual, and a StaticBody3D child gets added. Tag that StaticBody3D.
- `-colonly` (87 boxes and simple meshes, all named `Col_*` plus `Ground-colonly`): only a StaticBody3D remains, and nothing is drawn. Every collider name is unique after the suffix is stripped. No visual mesh shares a name with a collider.
- Match on the name or prefix (`Wallbang_`, `Ricochet_`, `Ladder_`), never on the suffix. `Frame_` and `Props_` meshes are decoration only.

## Collision

- `Ground-colonly`: top flush at y 0 and covers more than MinimapBounds. The water is a visual plane at y 0.02 on top of it, with no water physics.
- Walk surfaces: sand banks y 0.30; target platforms (one box each, plus a wider sand box for the three islands); temple tiers 1-8 at y 5.5 / 11 / 16.5 / 22 / 27.5 / 33 / 38.5 / 44 (body box + cornice lip box each); summit shrine, braziers, diving ledge and its carved corbel; Spawn_3 outcrop column and ledge; river wall body + coping at y 6.0; south jungle terrace at y 7.0; bridge deck at y 16.5 and both anchor pillars plus crags; north cliff in 12 boxes; ruin wall blocks and lintels (none behind the amber panels); the skip-stone rock and the obelisk.
- Invisible bounds: `Col_Bound_West/East/North/South`, 60 m tall, around the 64 x 48 box (east wall at x 30 to 31, behind the bridge).
- No collision on: palms, bushes, vines, background hills, waterfall sheet and foam, ripples, lily pads, stepping stones, bridge ropes and posts, ladder rails, panel frames.

## Materials (flat Principled, roughness 1, metallic 0, no textures; sRGB hex)

Reserved colors at the style-guide values: M_Amber #E89B2D (only the Wallbang panels), M_Ricochet #7EC8D4 (only the Ricochet plates), M_Caution #F0C400 (only the ladders), M_Gunmetal #2E343B and M_Steel #8A94A0 (plate frames), M_Ink #121214 (doorways and window slots).

New Ruin Run map colors: M_Sandstone #E2B47C, M_Sandstone_Shade #B57E4C, M_PaleStone #F2E8D0, M_Sand #EDD39C, M_Water #1FC7B8, M_Water_Deep #0F9AA0, M_Waterfall #8EEDE4, M_Foam #F1FFFB, M_Rock #7D715F, M_Rock_Dark #5A5146, M_Ruin_Stone #9A9282, M_Moss #4F9C3A, M_Jungle_Deep #1D5A35, M_Jungle_Leaf #35A24B, M_Vine #2C8A3E, M_Palm_Trunk #7B5533, M_Wood #86572C, M_Rope #D2B57E, M_Glyph_Cobalt #2D6FE0, M_Jade #20C27A.

There's no crimson or magenta anywhere on the map. An automated hue check passed.

## Root / groups

The top-level groups are `Temple`, `Cliffs`, `Basin`, `Ruins`, `RiverWall`, `Bridge`, `Jungle`, `Props` and `Collision`. Their meshes are `Temple_Blocks`, `Cliffs_Rock`, `Basin_Floor`, `Ruins_Walls`, `RiverWall_Stone`, `Bridge_Rope`, `Jungle_Foliage`, `Props_RicochetSupports`, `Frame_SkipStone` and `Frame_Obelisk`. The spawns, targets, MinimapBounds, panels, ladders and ladder top empties sit at the root, the same as Shipyard.

## Source (for tweaks)

- Build: /workspace/polycount/scripts/ruin_run.py. All numbers are in scripts/ruin_run/rr_layout.py (Godot axes), and the helpers are in scripts/ruin_run/rr_common.py.
- Verify: scripts/ruin_run/verify_ruin_run.py writes exports/ruin_run-verify.txt and exports/ruin_run-verify.json (currently ALL PASS).
- Previews: scripts/ruin_run/render_ruin_run.py. The crimson dummy stand-ins and spawn arrows in the previews exist only there and aren't in the .glb.
- Everything at once: bash scripts/ruin_run/build_all.sh
