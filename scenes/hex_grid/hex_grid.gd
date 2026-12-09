class_name HexGrid
extends Node3D

# The map: a rectangle of hex cells, drawn by its HexMesh, each labelled with
# its coordinates.

@export var width := 6
@export var height := 6
@export var default_color := Color.WHITE

const LABEL_COLOR := Color(0.2, 0.2, 0.2)
# Label text size in world units per pixel of font: 32px lines come out a
# third of a hex tall
const LABEL_PIXEL_SIZE := 0.1
const LABEL_FONT_SIZE := 32
# Lifted off the surface so the labels don't flicker against it
const LABEL_HEIGHT := 0.1

var cells: Array[HexCell] = []
# Each cell's coordinate label, by the same index
var _labels: Array[Label3D] = []

@onready var hex_mesh: HexMesh = $HexMesh
@onready var labels: Node3D = $Labels

func _ready() -> void:
	for row in height:
		for col in width:
			_create_cell(col, row)
	refresh()

# Redraws the map after cells have changed
func refresh() -> void:
	for i in cells.size():
		_labels[i].position = cells[i].position + Vector3(0.0, LABEL_HEIGHT, 0.0)
	hex_mesh.triangulate(self)

# Rows are offset half a hex from each other, odd rows to the right, so the
# grid stays a rectangle. North is -Z (HexMetrics).
func _create_cell(col: int, row: int) -> void:
	@warning_ignore("integer_division")
	var x := (col + row * 0.5 - row / 2) * (HexMetrics.INNER_RADIUS * 2.0)
	var z := -row * (HexMetrics.OUTER_RADIUS * 1.5)
	var cell := HexCell.new()
	cell.position = Vector3(x, 0.0, z)
	cell.coordinates = HexCoordinates.from_offset(col, row)
	cell.color = default_color
	cells.append(cell)

	var label := Label3D.new()
	label.text = HexCoordinates.to_text_on_separate_lines(cell.coordinates)
	label.position = cell.position + Vector3(0.0, LABEL_HEIGHT, 0.0)
	# Flat on the ground, reading north
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.pixel_size = LABEL_PIXEL_SIZE
	label.font_size = LABEL_FONT_SIZE
	label.outline_size = 0
	label.modulate = LABEL_COLOR
	labels.add_child(label)
	_labels.append(label)

# The cell at axial coordinates, or null off the grid
func get_cell_at(coords: Vector2i) -> HexCell:
	var offset := HexCoordinates.to_offset(coords)
	if offset.x < 0 or offset.x >= width or offset.y < 0 or offset.y >= height:
		return null
	return cells[offset.x + offset.y * width]

# The cell under a point in world space, or null off the grid
func get_cell(world_position: Vector3) -> HexCell:
	return get_cell_at(HexCoordinates.from_position(to_local(world_position)))

# Worked out from coordinates rather than stored on the cell: cells are
# RefCounted, and two that held each other would never be freed
func get_neighbor(cell: HexCell, direction: int) -> HexCell:
	return get_cell_at(cell.coordinates + HexDirection.AXIAL_OFFSETS[direction])
