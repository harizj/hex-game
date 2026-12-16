class_name HexMetrics

# Sizes and shapes every hex shares. Pointy-top: a corner at the top and bottom,
# flat sides left and right, so the neighbours are NE, E, SE, SW, W, NW.
#
# The tutorial is written for Unity, whose axes are a mirror image of Godot's.
# North here is -Z, so a camera looking straight down sees the same layout as
# the tutorial's, corners in the same clockwise order.

# Centre to corner, which is also the length of an edge
const OUTER_RADIUS := 10.0
# Centre to the middle of an edge: outer radius times sqrt(3) / 2
const INNER_RADIUS := OUTER_RADIUS * 0.866025404

# Clockwise from the top corner, as seen from above. The first corner is
# repeated at the end so corner i + 1 never runs off the array.
const CORNERS: Array[Vector3] = [
	Vector3(0.0, 0.0, -OUTER_RADIUS),
	Vector3(INNER_RADIUS, 0.0, -0.5 * OUTER_RADIUS),
	Vector3(INNER_RADIUS, 0.0, 0.5 * OUTER_RADIUS),
	Vector3(0.0, 0.0, OUTER_RADIUS),
	Vector3(-INNER_RADIUS, 0.0, 0.5 * OUTER_RADIUS),
	Vector3(-INNER_RADIUS, 0.0, -0.5 * OUTER_RADIUS),
	Vector3(0.0, 0.0, -OUTER_RADIUS),
]

# Each hex keeps the inner three quarters as its own; the rest, toward each
# neighbour, is shared with it
const SOLID_FACTOR := 0.75
const BLEND_FACTOR := 1.0 - SOLID_FACTOR

# Cells per chunk, across and down. Each chunk is its own mesh, so editing a
# cell only rebuilds the chunks around it.
const CHUNK_SIZE := 5

# Each edge of a hex is split into this many pieces, so the irregularity below
# has points to bend
const EDGE_SEGMENTS := 4

# The two corners of the edge facing `direction`, in clockwise order
static func first_corner(direction: int) -> Vector3:
	return CORNERS[direction]

static func second_corner(direction: int) -> Vector3:
	return CORNERS[direction + 1]

static func first_solid_corner(direction: int) -> Vector3:
	return CORNERS[direction] * SOLID_FACTOR

static func second_solid_corner(direction: int) -> Vector3:
	return CORNERS[direction + 1] * SOLID_FACTOR

# From a solid edge across the shared strip to the neighbour's solid edge
static func bridge(direction: int) -> Vector3:
	return (CORNERS[direction] + CORNERS[direction + 1]) * BLEND_FACTOR

# --- Elevation ---

# Height of one elevation level. Large on purpose: a single step is a real
# climb, and two are a cliff.
const ELEVATION_STEP := 5.0
const MAX_ELEVATION := 3

# Elevation 0 is water. Its surface sits half a step up, so the seabed shows
# through it and the first terrace of a coast is underwater.
const WATER_Y := ELEVATION_STEP * 0.5

# A one-level slope is drawn as terraces: flat ledges joined by short ramps.
# Two terraces make five steps across the strip, ramps on the odd ones.
const TERRACES_PER_SLOPE := 2
const TERRACE_STEPS := TERRACES_PER_SLOPE * 2 + 1
const HORIZONTAL_TERRACE_STEP_SIZE := 1.0 / TERRACE_STEPS
const VERTICAL_TERRACE_STEP_SIZE := 1.0 / (TERRACES_PER_SLOPE + 1)

# The point `step` steps along from a to b. Across, it moves evenly; up, only
# on the odd steps, (step + 1) / 2 counting 1, 1, 2, 2 for steps 1 to 4, which
# is what leaves the ledges flat.
static func terrace_lerp(a: Vector3, b: Vector3, step: int) -> Vector3:
	var h := step * HORIZONTAL_TERRACE_STEP_SIZE
	a.x += (b.x - a.x) * h
	a.z += (b.z - a.z) * h
	a.y += (b.y - a.y) * terrace_height_fraction(step)
	return a

static func terrace_height_fraction(step: int) -> float:
	@warning_ignore("integer_division")
	return ((step + 1) / 2) * VERTICAL_TERRACE_STEP_SIZE

static func get_edge_type(elevation1: int, elevation2: int) -> int:
	if elevation1 == elevation2:
		return HexEdgeType.FLAT
	if absi(elevation2 - elevation1) == 1:
		return HexEdgeType.SLOPE
	return HexEdgeType.CLIFF

# --- Rivers ---
#
# A river runs along an edge, in the strip between the two cells. Across the
# strip (0 at one cell, 1 at the other) it is a channel: banks at the lower
# cell's height, a bed below them, and the water surface between.

const RIVER_BANK := 0.1
const RIVER_BED := 0.2
const RIVER_BED_DEPTH := 1.2
# Where the water surface meets the banks, a little inside them so its edges
# tuck under the ground
const RIVER_WATER_EDGE := 0.12
# How far up from the bed the surface is, as a share of the depth: nearly
# full, so the water shows from a low angle rather than hiding in its channel
const RIVER_WATER_FILL := 0.75

static func river_bed_y(lower_y: float) -> float:
	return lower_y - RIVER_BED_DEPTH

static func river_water_y(lower_y: float) -> float:
	return river_bed_y(lower_y) + RIVER_BED_DEPTH * RIVER_WATER_FILL

# --- Irregularity ---
#
# Every vertex is nudged sideways by smooth noise, so hexes look less like a
# grid. Heights are left alone: tops stay flat. The noise depends on position
# alone, so a vertex shared by two pieces moves the same way for both.

const PERTURB_STRENGTH := 2.5
const PERTURB_FREQUENCY := 0.05

static var _noise_x: FastNoiseLite
static var _noise_z: FastNoiseLite

static func perturb(position: Vector3) -> Vector3:
	if _noise_x == null:
		_noise_x = _make_noise(1)
		_noise_z = _make_noise(2)
	var dx := _noise_x.get_noise_2d(position.x, position.z) * PERTURB_STRENGTH
	var dz := _noise_z.get_noise_2d(position.x, position.z) * PERTURB_STRENGTH
	position.x += dx
	position.z += dz
	return position

static func _make_noise(noise_seed: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = PERTURB_FREQUENCY
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	return noise
