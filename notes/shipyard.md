# shipyard hookup (First Try)

Assembled map plus modular kit, approved by Jordan. Copy the files into the project; do not rescale.

- file: res://assets/models/maps/shipyard/shipyard.glb
- kit: res://assets/models/maps/shipyard/kit/<piece>.glb
- box copies: /workspace/polycount/exports/maps/shipyard/shipyard.glb and kit/
- size: footprint 60 x 44 m (x -24 to 36, z -22 to 22). MinimapBounds 64 x 48 m (x -26 to 38, z -24 to 24). Apex 46 m.
- tri count: 21,232 visible (budget 60,000). 900 hidden collision tris, discarded at import.
- pivot: map origin is Godot (0, 0, 0), the middle of the spine lane at x 0. Ground is y 0.
- axes: Godot +X east, +Y up, -Z north. Y-up glTF, meters. Import scale 1.0.

## Special nodes (Godot positions, already in the file)

Spawns are empties at the player's feet. Rotation about +Y is the yaw. Forward is -Z at yaw 0 (north).

| Node | Position (x, y, z) | Yaw / facing |
|---|---|---|
| Spawn_1 | (-9.00, 7.80, 11.00) | 0 deg, north (STACKS, EASY) |
| Spawn_2 | (27.00, 14.00, 0.00) | 90 deg, west (SHIP DECK, MEDIUM) |
| Spawn_3 | (17.00, 24.00, -6.50) | 90 deg, west (CRANE DECK, HARD) |
| Spawn_4 | (-7.00, 38.00, 0.00) | 0 deg, north (BOOM, EXPERT) |

Targets are empties at the dummy center (0.9 m above the surface). Do not model dummies; the game spawns its own.

| Node | Center (x, y, z) | Where |
|---|---|---|
| Target_1 | (9.00, 8.70, -8.00) | top of A4 |
| Target_2 | (-2.00, 0.90, -14.50) | north lane, open ground |
| Target_3 | (0.00, 0.90, 7.50) | inside B1, behind Wallbang_B1West |
| Target_4 | (-2.20, 0.90, -7.06) | inside A3E, behind Wallbang_A3EDoor |
| Target_5 | (-19.00, 3.50, -9.00) | inside A1 upper box, under Wallbang_A1Roof |
| Target_6 | (-15.00, 0.90, 0.00) | spine lineup 1 |
| Target_7 | (-16.40, 0.90, 0.00) | spine lineup 2 |
| Target_8 | (-17.80, 0.90, 0.00) | spine lineup 3 |
| Target_9 | (-9.55, 0.90, -7.30) | inside A3W, reached by the Boom Skip plate |

MinimapBounds is an empty with children Min at (-26, 0, -24) and Max at (38, 0, 24).

Wallbang / ricochet meshes keep their rotation (local +Z is the face normal). After import the names lose the `-col` suffix.

| Node (in .glb / after import) | Center (x, y, z) | Faces | Size |
|---|---|---|---|
| Wallbang_B1West-col / Wallbang_B1West | (-1.22, 1.30, 7.50) | west (-X) | 2.4 x 2.4 x 0.08 |
| Wallbang_A3EDoor-col / Wallbang_A3EDoor | (-0.40, 1.30, -7.06) | east (+X) | 2.3 x 2.4 x 0.08 |
| Wallbang_A1Roof-col / Wallbang_A1Roof | (-19.00, 5.20, -9.00) | up (+Y) | 2.2 (x) x 4.0 (z) x 0.08 |
| Ricochet_BoomSkip-col / Ricochet_BoomSkip | (-9.40, 1.00, -2.20) | up and north, normal (0, 0.725, -0.689) | 2.4 x 2.8 x 0.12 |

Ladder_CraneNW is the yellow grab-rail mesh (no collision) at rail bottom (16.25, 0.75, -6.50), rails to y 24.0, on the west face of the north-west crane leg. Empty Ladder_CraneNW_Top is at (16.25, 24.00, -6.50). Suggested FT10a metadata: outward (-1, 0, 0), y_min 2.0, y_max 25.0, hang_top_y 24.0.

Assign groups and `surface_kind` from name prefixes (`Wallbang_`, `Ricochet_`, `Ladder_`). Spawn picker metadata can come from the table above (spawn_name, difficulty, height_m).

## Godot import suffixes

Godot strips `-col` and `-colonly` from node names on import. Match on the remaining name or prefix, never on the suffix.

- `-col` (the three amber panels and the cyan plate): MeshInstance3D keeps the visual. A StaticBody3D child with a CollisionShape3D is added. Tag that StaticBody3D (that is the body a bullet hits).
- `-colonly` (ground, walls, stacks, crane boxes, ship, props): only a StaticBody3D with a CollisionShape3D remains; the box mesh is discarded and not drawn.

Examples: `Ground-colonly` becomes `Ground`. `Crane_Boom-colonly` becomes `Crane_Boom` (the visual boom mesh is a different node, already named `Crane_Boom` in the file — if a name clash appears, use the StaticBody3D, not the mesh). `Stack_B3-colonly` becomes `Stack_B3`.

If a visual and a `-colonly` would share a name after the suffix is stripped (crane deck, boom, house, trolley, ship hull, some props), rename on import or wrap one of them so both survive.

## Collision

No need to author extra collision; it is already in the file as box meshes.

- One `Ground-colonly` box, top flush at y 0, covering MinimapBounds.
- Flat walk surfaces: ground 0, ship deck 14.0 (`Ship_Hull-colonly`), crane deck 24.0 (`Crane_Deck-colonly`), boom 38.0 (`Crane_Boom-colonly`).
- Closed container stacks: one box per stack (`Stack_<id>-colonly`), or `Stack_A1_L1-colonly` for A1's solid lower box.
- Hollow containers (B1, A3E, A3W, and A1's upper box): one box per wall, roof and floor (`Stack_<id>_L#_<part>-colonly`). No box where a side is open or amber. A bullet must meet only the amber or cyan body there, never a slate box behind it.
- Crane: boxes for each leg and bogie, two portal ties, the deck, the house, the boom and the trolley. No collision on the A-frame, stays, ladder, ribs or painted marks.
- Ship: hull, five bulwark runs (the 4 m gangway gap at z -2 to 2 has no rail), one box per deck-cargo stack.
- Perimeter: `Wall_North`, `Wall_South`, `Wall_West` (3 m high, 0.4 m thick).
- Props: one box each (light-mast box is the 0.4 m pole only).

## Materials

Flat Principled slots, ready for the toon shader and ink outline. Palette names only:

- `M_Amber` — only the three Wallbang panels
- `M_Ricochet` — only Ricochet_BoomSkip
- `M_Caution` — only the ladder and hazard stripes (crane feet, deck west lip, boom edges, quay edge, gangway-gap ends)
- `M_Container_Navy` `#3E5068`, `M_Container_Olive` `#5D6A3E`, `M_Container_Rust` `#6B4A3A` — container hulls, approved
- Also used: `M_Slate` (ground, walls, some scenery), `M_Gunmetal`, `M_Steel`, `M_Grip_Black`, `M_Ink`, `M_Mark` (stencil numbers as geometry)
- No crimson or magenta on the map (dummies are spawned by the game)

## Root / mesh groups

Readable names, no `Cube.001`. Top-level groups: `Yard`, `Stacks`, `Props`, `Crane`, `Ship`, plus the specials listed above. Stacks are `Stack_<id>_L#`. Props are `Prop_Forklift`, `Prop_Dumpster`, `Prop_BarrelCluster`, `Prop_Bollard_1..3`, `Prop_LightMast`.

## Kit pieces

Same folder, same scale and materials, one .glb each: `kit_container_20ft_closed`, `_open_ends`, `_open_side`, `_amber_side`, `_amber_door`, `_amber_roof`; `kit_container_40ft_closed`; `kit_panel_amber`; `kit_plate_ricochet`; `kit_crane_sts`; `kit_ladder`; `kit_dock_tile`, `kit_dock_tile_line`; `kit_quay_edge`; `kit_wall_perimeter`; `kit_prop_forklift`, `_dumpster`, `_barrel_cluster`, `_bollard`, `_floodlight_mast`; `kit_ship_hull`. The assembled map is the source of truth for placement; the kit is for reuse.

## Approved deviations

- Crane stays: four thin stays set out at z ±1.6, not two on the boom center line (a center stay would pass through the Spawn 4 eye). No collision on them.
- Mooring bollards: three, at z -12, -4 and 12.
- No water mesh (no palette color for it). The water is only implied beyond the ship.
