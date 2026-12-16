extends Node3D

# Wires the panels to the map: generating replaces the map and recentres the
# camera; edit mode shows the editor.

@onready var hex_grid: HexGrid = $HexGrid
@onready var camera: HexMapCamera = $HexMapCamera
@onready var generation_panel: GenerationPanel = $UI/GenerationPanel
@onready var editor: HexMapEditor = $UI/HexMapEditor

func _ready() -> void:
	editor.visible = false
	generation_panel.generate_requested.connect(_on_generate)
	generation_panel.edit_mode_toggled.connect(func(on: bool) -> void: editor.visible = on)

func _on_generate(settings: HexMapSettings) -> void:
	HexMapGenerator.generate(hex_grid, settings)
	hex_grid.refresh_all()
	camera.set_bounds(hex_grid.map_bounds())
