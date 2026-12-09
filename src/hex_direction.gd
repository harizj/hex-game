class_name HexDirection

# The six directions out of a pointy-top hex, clockwise from north-east. Each
# is also the index of the edge facing that way, between corners d and d + 1
# (HexMetrics.CORNERS).
enum { NE, E, SE, SW, W, NW }

# One step in each direction, in axial coordinates (HexCoordinates)
const AXIAL_OFFSETS: Array[Vector2i] = [
	Vector2i(0, 1),   # NE
	Vector2i(1, 0),   # E
	Vector2i(1, -1),  # SE
	Vector2i(0, -1),  # SW
	Vector2i(-1, 0),  # W
	Vector2i(-1, 1),  # NW
]

static func opposite(direction: int) -> int:
	return (direction + 3) % 6

static func previous(direction: int) -> int:
	return (direction + 5) % 6

static func next(direction: int) -> int:
	return (direction + 1) % 6
