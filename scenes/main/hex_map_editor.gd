class_name HexMapEditor
extends Control

# Paints cells: pick a colour from the panel, then hold the left mouse button
# over the map.

const COLORS: Array[Color] = [Color.YELLOW, Color.GREEN, Color.BLUE, Color.WHITE]
const COLOR_NAMES: Array[String] = ["Yellow", "Green", "Blue", "White"]

# How far a click looks into the scene for the map
const RAY_LENGTH := 1000.0

@export var hex_grid: HexGrid

var active_color: Color

# Held down over the map rather than the panel. Set from _unhandled_input,
# which the panel's buttons get to first, so clicking them never paints.
var _painting := false

@onready var color_list: VBoxContainer = $Panel/Colors

func _ready() -> void:
	var group := ButtonGroup.new()
	for i in COLORS.size():
		var button := Button.new()
		button.text = COLOR_NAMES[i]
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(select_color.bind(i))
		color_list.add_child(button)
	(color_list.get_child(0) as Button).button_pressed = true
	select_color(0)

func select_color(index: int) -> void:
	active_color = COLORS[index]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed

# Physics queries are only safe here, so painting happens each physics frame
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
		hex_grid.color_cell(hit["position"], active_color)
