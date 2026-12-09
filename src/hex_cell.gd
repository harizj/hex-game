class_name HexCell
extends RefCounted

# One tile's data. Not a node: meshes are built from cells, and a cell knows
# nothing about how it is drawn.

var coordinates: Vector2i
# Centre of the hex in the grid's local space
var position: Vector3
var color: Color
