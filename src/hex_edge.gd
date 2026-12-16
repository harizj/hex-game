class_name HexEdge
extends RefCounted

# One edge between two neighbouring cells, and what runs along it. Each edge is
# stored once: the cell on one side owns it, for its NE, E and SE edges, and
# the neighbour reads it from there (HexGrid.get_edge).
#
# It refers to its cells by coordinates rather than holding them, so cells and
# edges never keep each other alive.

# The owning cell and the direction of the edge from it
var owner_coords: Vector2i
var direction: int

# The edge's two ends, as lattice keys (HexGrid.vertex_key): `a` is the owner's
# corner `direction`, `b` corner `direction + 1`, clockwise round the owner
var a: Vector2i
var b: Vector2i

var river := false
# Which way the river flows: from a to b, or the other way
var flow_forward := true

func other_end(key: Vector2i) -> Vector2i:
	return b if key == a else a

# The end the river flows out of, and the end it flows into
func river_from() -> Vector2i:
	return a if flow_forward else b

func river_to() -> Vector2i:
	return b if flow_forward else a

func set_river(from_key: Vector2i) -> void:
	river = true
	flow_forward = from_key == a

func clear_river() -> void:
	river = false
	flow_forward = true
