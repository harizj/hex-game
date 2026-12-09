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

# Each hex keeps the inner three quarters as its own solid colour; the rest,
# toward each neighbour, is blended with it
const SOLID_FACTOR := 0.75
const BLEND_FACTOR := 1.0 - SOLID_FACTOR

# The two corners of the edge facing `direction`, in clockwise order
static func first_corner(direction: int) -> Vector3:
	return CORNERS[direction]

static func second_corner(direction: int) -> Vector3:
	return CORNERS[direction + 1]

static func first_solid_corner(direction: int) -> Vector3:
	return CORNERS[direction] * SOLID_FACTOR

static func second_solid_corner(direction: int) -> Vector3:
	return CORNERS[direction + 1] * SOLID_FACTOR

# From a solid edge across the blend strip to the neighbour's solid edge. The
# two cells' blend regions together make up the whole strip.
static func bridge(direction: int) -> Vector3:
	return (CORNERS[direction] + CORNERS[direction + 1]) * BLEND_FACTOR

# --- Elevation ---

# Height of one elevation level. Large on purpose: a single step is a real
# climb, and two are a cliff.
const ELEVATION_STEP := 5.0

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
	@warning_ignore("integer_division")
	var v := ((step + 1) / 2) * VERTICAL_TERRACE_STEP_SIZE
	a.y += (b.y - a.y) * v
	return a

# Colours blend evenly across the terraces, ledges and ramps alike
static func terrace_lerp_color(a: Color, b: Color, step: int) -> Color:
	return a.lerp(b, step * HORIZONTAL_TERRACE_STEP_SIZE)

static func get_edge_type(elevation1: int, elevation2: int) -> int:
	if elevation1 == elevation2:
		return HexEdgeType.FLAT
	if absi(elevation2 - elevation1) == 1:
		return HexEdgeType.SLOPE
	return HexEdgeType.CLIFF
