class_name HexCell
extends RefCounted

# One tile's data. Not a node: meshes are built from cells, and a cell knows
# nothing about how it is drawn.

var coordinates: Vector2i
# Centre of the hex in the grid's local space, raised to its elevation
var position: Vector3
var color: Color

var elevation := 0:
	set(value):
		elevation = value
		position.y = value * HexMetrics.ELEVATION_STEP

func get_edge_type(other: HexCell) -> int:
	return HexMetrics.get_edge_type(elevation, other.elevation)
