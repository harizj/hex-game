class_name HexMapCamera
extends Node3D

# A camera on a rig over the map. This node sits on the ground at the point
# being looked at and turns about it; the swivel tilts the view, and the camera
# sits back along the swivel's stick, looking at the pivot.
#
# WASD or the arrow keys pan, middle-drag drags the map, the wheel zooms
# (tilting toward top-down as it pulls back), and Q/E or right-drag rotate.

const MIN_DISTANCE := 30.0
const MAX_DISTANCE := 420.0
# Tilt below the horizon, close in and far out
const MIN_PITCH := 40.0
const MAX_PITCH := 80.0
# Pan speed in world units a second, close in and far out
const MIN_SPEED := 80.0
const MAX_SPEED := 500.0
const ZOOM_STEP := 0.06
const ROTATE_SPEED := 120.0
const DRAG_ROTATE := 0.3

# 0 is fully zoomed out, 1 fully in
var zoom := 0.35

var _bounds := Rect2(0, -100, 100, 100)
var _swivel: Node3D
var _camera: Camera3D
var _dragging_pan := false
var _dragging_rotate := false

func _ready() -> void:
	_swivel = Node3D.new()
	_swivel.name = "Swivel"
	add_child(_swivel)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.far = 3000.0
	_swivel.add_child(_camera)
	_camera.make_current()
	_apply_zoom()

# Keeps the pivot over the map, and puts it in the middle
func set_bounds(bounds: Rect2) -> void:
	_bounds = bounds
	position = Vector3(bounds.get_center().x, 0.0, bounds.get_center().y)

func _distance() -> float:
	return lerpf(MAX_DISTANCE, MIN_DISTANCE, zoom)

func _apply_zoom() -> void:
	_swivel.rotation_degrees.x = -lerpf(MAX_PITCH, MIN_PITCH, zoom)
	_camera.position = Vector3(0.0, 0.0, _distance())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_change_zoom(ZOOM_STEP * event.factor if event.factor > 0.0 else ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_change_zoom(-(ZOOM_STEP * event.factor if event.factor > 0.0 else ZOOM_STEP))
			MOUSE_BUTTON_MIDDLE:
				_dragging_pan = event.pressed
			MOUSE_BUTTON_RIGHT:
				_dragging_rotate = event.pressed
	elif event is InputEventMouseMotion:
		if _dragging_pan:
			# The ground moves with the mouse: a pixel is worth more the
			# further out the camera is
			var scale := _distance() * 0.0018
			_move(Vector3(-event.relative.x, 0.0, -event.relative.y) * scale)
		if _dragging_rotate:
			rotation_degrees.y -= event.relative.x * DRAG_ROTATE

func _change_zoom(amount: float) -> void:
	zoom = clampf(zoom + amount, 0.0, 1.0)
	_apply_zoom()

func _process(delta: float) -> void:
	# Not while typing into a field, such as the seed
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is SpinBox:
		return
	var input := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input.x += 1.0
	if input != Vector3.ZERO:
		_move(input.normalized() * lerpf(MAX_SPEED, MIN_SPEED, zoom) * delta)
	var turn := 0.0
	if Input.is_key_pressed(KEY_Q):
		turn += 1.0
	if Input.is_key_pressed(KEY_E):
		turn -= 1.0
	rotation_degrees.y += turn * ROTATE_SPEED * delta

# Moves the pivot by `offset` in the rig's own frame, so "forward" is wherever
# the camera faces, then keeps it over the map
func _move(offset: Vector3) -> void:
	position += basis * offset
	position.x = clampf(position.x, _bounds.position.x, _bounds.end.x)
	position.z = clampf(position.z, _bounds.position.y, _bounds.end.y)
