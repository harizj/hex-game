class_name HexMapEditor
extends Control

# Edits cells: pick a colour and an elevation from the panel, then hold the
# left mouse button over the map. Both are applied together.

const COLORS: Array[Color] = [Color.YELLOW, Color.GREEN, Color.BLUE, Color.WHITE]
const COLOR_NAMES: Array[String] = ["Yellow", "Green", "Blue", "White"]

const MAX_ELEVATION := 6
const SLIDER_HEIGHT := 150.0

# How far a click looks into the scene for the map
const RAY_LENGTH := 1000.0

@export var hex_grid: HexGrid

var active_color: Color
var active_elevation := 0

# Held down over the map rather than the panel. Set from _unhandled_input,
# which the panel's controls get to first, so using them never edits the map.
var _painting := false

@onready var tools: VBoxContainer = $Panel/Tools

func _ready() -> void:
	var group := ButtonGroup.new()
	for i in COLORS.size():
		var button := Button.new()
		button.text = COLOR_NAMES[i]
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(select_color.bind(i))
		tools.add_child(button)
	(tools.get_child(0) as Button).button_pressed = true
	select_color(0)

	var elevation_label := Label.new()
	elevation_label.text = "Elevation"
	tools.add_child(elevation_label)
	var slider := VSlider.new()
	slider.min_value = 0
	slider.max_value = MAX_ELEVATION
	slider.step = 1
	slider.tick_count = MAX_ELEVATION + 1
	slider.ticks_on_borders = true
	slider.custom_minimum_size = Vector2(0, SLIDER_HEIGHT)
	slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(set_elevation)
	tools.add_child(slider)

func select_color(index: int) -> void:
	active_color = COLORS[index]

func set_elevation(value: float) -> void:
	active_elevation = int(value)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed

# Physics queries are only safe here, so editing happens each physics frame
# while the button is held, as the tutorial's Update does
func _physics_process(_delta: float) -> void:
	if not _painting:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_painting = false
		return
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var to := from + camera.project_ray_normal(mouse) * RAY_LENGTH
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to))
	if not hit.is_empty():
		edit_cell(hex_grid.get_cell(hit["position"]))

func edit_cell(cell: HexCell) -> void:
	if cell == null or (cell.color == active_color and cell.elevation == active_elevation):
		return
	cell.color = active_color
	cell.elevation = active_elevation
	hex_grid.refresh()
