class_name HexMapEditor
extends PanelContainer

# Edits the map by hand while edit mode is on: hold the left mouse button over
# the map to apply the brush. Elevation and features apply to the tile under
# the cursor; rivers are drawn from corner to corner, flowing the way the
# cursor moves, or erased at the corner nearest the cursor.

const FEATURE_OPTIONS: Array[String] = ["No change", "Clear", "Forest", "Mountains"]
const RIVER_OPTIONS: Array[String] = ["Off", "Draw", "Erase"]

# How far a click looks into the scene for the map
const RAY_LENGTH := 4000.0

@export var hex_grid: HexGrid

var _apply_elevation: CheckBox
var _elevation: HSlider
var _feature: OptionButton
var _river: OptionButton

# Held down over the map rather than a panel. Set from _unhandled_input, which
# the panels' controls get to first, so using them never edits the map.
var _painting := false
# The corner a river being drawn last reached
var _river_from: Variant = null

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(200, 0)
	add_child(box)
	var title := Label.new()
	title.text = "Editor"
	box.add_child(title)
	_apply_elevation = CheckBox.new()
	_apply_elevation.text = "Elevation: 1"
	box.add_child(_apply_elevation)
	_elevation = HSlider.new()
	_elevation.min_value = 0
	_elevation.max_value = HexMetrics.MAX_ELEVATION
	_elevation.step = 1
	_elevation.value = 1
	_elevation.tick_count = HexMetrics.MAX_ELEVATION + 1
	_elevation.value_changed.connect(func(v: float) -> void:
		_apply_elevation.text = "Elevation: %d%s" % [int(v), " (water)" if v == 0 else ""])
	box.add_child(_elevation)
	_feature = _option(box, "Feature", FEATURE_OPTIONS)
	_river = _option(box, "River", RIVER_OPTIONS)

func _option(box: VBoxContainer, label: String, options: Array[String]) -> OptionButton:
	var name_label := Label.new()
	name_label.text = label
	box.add_child(name_label)
	var option := OptionButton.new()
	for text in options:
		option.add_item(text)
	box.add_child(option)
	return option

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed
		if not event.pressed:
			_river_from = null

# Physics queries are only safe here, so editing happens each physics frame
# while the button is held
func _physics_process(_delta: float) -> void:
	if not _painting or not visible:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_painting = false
		_river_from = null
		return
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var to := from + camera.project_ray_normal(mouse) * RAY_LENGTH
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to))
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	match _river.selected:
		1:
			_draw_river(point)
		2:
			var key: Variant = hex_grid.nearest_vertex(point)
			if key != null:
				hex_grid.remove_rivers_at(key)
		_:
			var cell := hex_grid.get_cell(point)
			if cell != null:
				_edit_cell(cell)

func _edit_cell(cell: HexCell) -> void:
	var changed := false
	if _apply_elevation.button_pressed and cell.elevation != int(_elevation.value):
		cell.elevation = int(_elevation.value)
		changed = true
	if cell.is_underwater:
		# Nothing stands in the sea, and no river runs beside it
		if not cell.features.is_empty():
			cell.features.clear()
			changed = true
		hex_grid.clear_rivers_around(cell)
	else:
		var wanted: Array[String] = cell.features.duplicate()
		match _feature.selected:
			1:
				wanted = []
			2:
				wanted = [HexCell.FOREST]
			3:
				wanted = [HexCell.MOUNTAINS]
		if wanted != cell.features:
			cell.features = wanted
			changed = true
	if changed:
		hex_grid.refresh_cell(cell)

# Each time the cursor's nearest corner changes, the edge from the last one to
# it becomes river, flowing that way, if the two are joined by an edge
func _draw_river(point: Vector3) -> void:
	var key: Variant = hex_grid.nearest_vertex(point)
	if key == null or key == _river_from:
		return
	if _river_from != null:
		hex_grid.add_river(_river_from, key)
	_river_from = key
