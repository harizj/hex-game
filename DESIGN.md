# HexGame: Design

## What this is

A Godot 4 (GDScript) port of Catlike Coding's [Hex Map tutorial](https://catlikecoding.com/unity/tutorials/hex-map/),
which is written for Unity. It's a testbed: the hex map built here will later be
adapted into **map-game** (`../map-game`), the turn-based logistics strategy game.
map-game currently uses a square grid drawn isometric.

We follow the tutorial section by section. Where the tutorial's data model conflicts
with what map-game needs, map-game wins and the tutorial's art approach is adapted to
fit. The decisions below record where we depart from the tutorial and why.

## How we work

**Slowly, one step at a time.** Before each step (usually one tutorial section, or
part of one), Claude:

1. reviews what the step involves and how it maps to Godot and to the decisions
   below,
2. proposes the changes,
3. **waits for explicit approval** before writing any code.

Nothing moves on to the next step without approval. If a step turns up a decision
not covered here, it is raised and recorded in this file before the step continues.

## Decisions

### Grid and coordinates
- Hexagonal grid, pointy-top, laid out as in the tutorial. Tiles are stored in a
  rectangle of offset coordinates, with cube/axial coordinates used for neighbours,
  distances and picking.
- No diagonals. Every step between neighbours crosses exactly one edge, which removes
  map-game's diagonal special cases (diagonal river crossings, straits, land bridges).
  Move budgets, city reach, vision and supply costs will need retuning for hex
  distances when ported.

### Tile data
- Every tile has a **biome**, **features**, an **elevation**, and per-edge
  **connections**.
- Tile data is kept separate from rendering. Tiles are plain data objects. Meshes are
  built per chunk from that data and rebuilt when it changes, including neighbouring
  chunks when shared edges change. Everything drawn is derived from tile data alone,
  so every peer renders the same map. In map-game the host generates the map and
  sends the tile data.

### Elevation and terrain
- Per-tile integer elevation, as in the tutorial, with each step relatively large.
  - A 1-step difference between neighbours is a passable slope (the tutorial's
    terraces).
  - A difference of **2 or more is an impassable cliff**.
  - Details are settled as we go.
- Water follows the tutorial: a tile is underwater when it is below its water level.
- **Mountains are a feature**, separate from elevation.

### Connections between tiles
- **Rivers run along edges, between tiles**, as in map-game, not through tile centres
  as in the tutorial (part 6).
  - Rivers **have a flow direction**.
  - Gameplay reads them as edges: crossing one, a river defence bonus, supply
    travelling along them.
  - The art follows the tutorial's look, adapted to run in the strip between cells
    rather than through the cell centre.
- Each edge is stored once. A tile owns three of its six edges and its neighbours own
  the other three. Code reads edges through helpers (`edge(dir)`, `crosses_river(a, b)`)
  and never touches the storage layout directly.
- **Roads** run through tile centres, as in the tutorial. They are added only when
  needed.
- **Walls** sit on edges. They are added only when needed.
- **Coast** is derived from land and water on either side of an edge, not stored.

### Visuals and overlays
- Biome blending uses the tutorial's terrain textures (part 14). The tutorial's
  generated biomes (part 26) are mapped onto the game's biome list.
- Per-tile overlays use the tutorial's cell-data texture (parts 20–22): fog
  (undiscovered, fogged, visible), selection and hover, a unit's reach, zones of
  control, and notifications.
- The noise-based edge wobble (part 4) must be deterministic.

### Saving
- A new map format with hex coordinates and edge data. Existing square maps in
  map-game are not converted.

## Open questions
- Whether hills are derived from elevation or stay a separate feature.
- River placement rules where a river edge sits between tiles of different elevation.

## `test` branch

A one-pass experiment, set apart from the step-by-step process: a map generated
on play with its settings in a side panel. It covers roughly sections 1–9 in
simplified form:

- **Map:** chunks; elevation 0–3 from smooth noise, with 0 as water; mild edge
  irregularity.
- **Water and rivers:** a single sea plane for water. Directed rivers along
  edges, drawn as channels in the bridge strips.
- **Features:** procedural trees and mountains.
- **Colours:** colours rather than textures.
- **Camera:** pan, zoom and rotate.
- **Editor:** an optional editor for elevation, features and rivers.

## Tutorial sections

Status, and how each section is adapted. Sections not yet reached are only a rough
plan.

| # | Section | Plan | Status |
|---|---|---|---|
| 1 | Creating a Hexagonal Grid | Port | Done |
| 2 | Blending Cell Colors | Port. The bridge strips between cells will carry edge rivers | Done |
| 3 | Elevation and Terraces | Port, with the large-step and cliff rule | Next |
| 4 | Irregularity | Port, with deterministic noise | |
| 5 | Larger Maps | Port (chunks) | |
| 6 | Rivers | **Rewrite** for directed edge rivers, using the tutorial's art | |
| 7 | Roads | Defer until needed | |
| 8 | Water | Port | |
| 9–11 | Features, Walls | Features adapted to the game's features (mountains, forest, deposits). Walls deferred | |
| 12–13 | Saving, Managing Maps | New format | |
| 14 | Terrain Textures | Port, as biome blending | |
| 15–19 | Distances, Pathfinding, Units | Reconcile with map-game's Pathfinder | |
| 20–22 | Fog of War, Vision | Port the cell-data texture for overlays | |
| 23–26 | Map Generation | Port; biomes mapped to the game's list | |
| 27 | Wrapping | Probably skip | |
