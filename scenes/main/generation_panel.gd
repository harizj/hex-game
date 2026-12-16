class_name GenerationPanel
extends PanelContainer

# The settings a new map is made from, and the button that makes it. A blank
# seed picks one at random; the seed used is shown, so a map can be made again.

signal generate_requested(settings: HexMapSettings)
signal edit_mode_toggled(enabled: bool)

var _width: SpinBox
var _height: SpinBox
var _seed: LineEdit
var _water: HSlider
var _mountains: HSlider
var _forests: HSlider
var _rivers: SpinBox
var _last_seed: Label

func _ready() -> void:
	var defaults := HexMapSettings.new()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(220, 0)
	add_child(box)
	var title := Label.new()
	title.text = "Map generation"
	box.add_child(title)
	_width = _spin_box(box, "Width", HexMapSettings.MIN_WIDTH, HexMapSettings.MAX_WIDTH, defaults.width)
	_height = _spin_box(box, "Height", HexMapSettings.MIN_HEIGHT, HexMapSettings.MAX_HEIGHT, defaults.height)
	_seed = LineEdit.new()
	_seed.placeholder_text = "Seed (blank: random)"
	box.add_child(_seed)
	_water = _slider(box, "Water", 0.0, 0.8, defaults.water)
	_mountains = _slider(box, "Mountains", 0.0, 0.4, defaults.mountains)
	_forests = _slider(box, "Forests", 0.0, 0.6, defaults.forests)
	_rivers = _spin_box(box, "Rivers", 0, 60, defaults.rivers)
	var generate := Button.new()
	generate.text = "Generate"
	generate.pressed.connect(_on_generate)
	box.add_child(generate)
	_last_seed = Label.new()
	box.add_child(_last_seed)
	box.add_child(HSeparator.new())
	var edit := CheckButton.new()
	edit.text = "Edit mode"
	edit.toggled.connect(func(on: bool) -> void: edit_mode_toggled.emit(on))
	box.add_child(edit)
	var help := Label.new()
	help.text = "WASD / middle-drag: pan\nWheel: zoom\nQ/E / right-drag: rotate"
	help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(help)
	# A map straight away, from the defaults
	_on_generate.call_deferred()

func _on_generate() -> void:
	var settings := HexMapSettings.new()
	settings.width = int(_width.value)
	settings.height = int(_height.value)
	var text := _seed.text.strip_edges()
	if text.is_valid_int():
		settings.map_seed = text.to_int()
	elif text != "":
		settings.map_seed = hash(text)
	else:
		settings.map_seed = randi()
	settings.water = _water.value
	settings.mountains = _mountains.value
	settings.forests = _forests.value
	settings.rivers = int(_rivers.value)
	_last_seed.text = "Seed: %d" % settings.map_seed
	generate_requested.emit(settings)

func _spin_box(box: VBoxContainer, label: String, low: float, high: float, value: float) -> SpinBox:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = 1
	spin.value = value
	row.add_child(spin)
	box.add_child(row)
	return spin

func _slider(box: VBoxContainer, label: String, low: float, high: float, value: float) -> HSlider:
	var name_label := Label.new()
	box.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	var show := func(v: float) -> void: name_label.text = "%s: %d%%" % [label, roundi(v * 100.0)]
	show.call(value)
	slider.value_changed.connect(show)
	box.add_child(slider)
	return slider
