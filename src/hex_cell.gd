class_name HexCell
extends RefCounted

# One tile's data. Not a node: meshes are built from cells, and a cell knows
# nothing about how it is drawn.

const FOREST := "forest"
const MOUNTAINS := "mountains"
const FEATURES: Array[String] = [FOREST, MOUNTAINS]

var coordinates: Vector2i
# Centre of the hex in the grid's local space, raised to its elevation
var position: Vector3

# 0 is water; land runs from 1 to HexMetrics.MAX_ELEVATION
var elevation := 0:
	set(value):
		elevation = value
		position.y = value * HexMetrics.ELEVATION_STEP

# What stands on the tile, separate from its elevation: FOREST or MOUNTAINS
var features: Array[String] = []

# The edges this cell owns, toward NE, E and SE; null toward the map border
var edges: Array[HexEdge] = [null, null, null]

var is_underwater: bool:
	get:
		return elevation == 0

func has_feature(feature: String) -> bool:
	return feature in features

func get_edge_type(other: HexCell) -> int:
	return HexMetrics.get_edge_type(elevation, other.elevation)
