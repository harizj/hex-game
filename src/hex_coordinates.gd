class_name HexCoordinates

# Hex coordinates as a Vector2i of axial (q, r): the tutorial's X and Z. The
# cube coordinate Y is never stored, since X + Y + Z = 0 always.
#
# Tiles are laid out in a rectangle of offset coordinates (column, row), row 0
# at the bottom (south) and rows running north. Axial coordinates are what
# neighbours, distances and picking work in.

static func from_offset(col: int, row: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(col - row / 2, row)

static func to_offset(coords: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(coords.x + coords.y / 2, coords.y)

static func y_of(coords: Vector2i) -> int:
	return -coords.x - coords.y

# The hex under a point in the grid's local space. Rounds each cube coordinate
# to the nearest whole number; near a corner one of them can round the wrong
# way, so the one that moved furthest is recomputed from the other two.
static func from_position(position: Vector3) -> Vector2i:
	# Tutorial maths in its own axes: north is -Z here
	var north := -position.z
	var x := position.x / (HexMetrics.INNER_RADIUS * 2.0)
	var y := -x
	var offset := north / (HexMetrics.OUTER_RADIUS * 3.0)
	x -= offset
	y -= offset
	var ix := roundi(x)
	var iy := roundi(y)
	var iz := roundi(-x - y)
	if ix + iy + iz != 0:
		var dx := absf(x - ix)
		var dy := absf(y - iy)
		var dz := absf(-x - y - iz)
		if dx > dy and dx > dz:
			ix = -iy - iz
		elif dz > dy:
			iz = -ix - iy
	return Vector2i(ix, iz)

static func to_text(coords: Vector2i) -> String:
	return "(%d, %d, %d)" % [coords.x, y_of(coords), coords.y]

static func to_text_on_separate_lines(coords: Vector2i) -> String:
	return "%d\n%d\n%d" % [coords.x, y_of(coords), coords.y]
