class_name HexGridChunk
extends Node3D

# A block of cells drawn together: their terrain, with a collision shape for
# picking, the river water along their edges, and their trees and mountains.

const RIVER_SHADER := preload("res://scenes/hex_grid/river.gdshader")

const TREES_PER_FOREST := 7
const TREE_SCALE := Vector2(3.0, 4.2)
# How far from the middle of a tile its features may stand, inside the solid
# hexagon
const FEATURE_RADIUS := HexMetrics.INNER_RADIUS * HexMetrics.SOLID_FACTOR * 0.8
const MOUNTAIN_SCALE := Vector2(9.0, 13.0)
const MOUNTAIN_WIDTH := 5.5

var cells: Array[HexCell] = []

var _terrain: MeshInstance3D
var _collision: CollisionShape3D
var _rivers: MeshInstance3D
var _trees: MultiMeshInstance3D
var _mountains: MultiMeshInstance3D

static var _terrain_material: StandardMaterial3D
static var _river_material: ShaderMaterial

func _init() -> void:
	if _terrain_material == null:
		_terrain_material = StandardMaterial3D.new()
		_terrain_material.vertex_color_use_as_albedo = true
		_terrain_material.roughness = 0.95
		_river_material = ShaderMaterial.new()
		_river_material.shader = RIVER_SHADER
	_terrain = MeshInstance3D.new()
	_terrain.material_override = _terrain_material
	add_child(_terrain)
	var body := StaticBody3D.new()
	_collision = CollisionShape3D.new()
	body.add_child(_collision)
	_terrain.add_child(body)
	_rivers = MeshInstance3D.new()
	_rivers.material_override = _river_material
	_rivers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rivers)
	_trees = _make_features(FeatureMeshes.tree())
	_mountains = _make_features(FeatureMeshes.mountain())

func _make_features(mesh: Mesh) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.material_override = FeatureMeshes.material()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	instance.multimesh = multimesh
	add_child(instance)
	return instance

func rebuild(grid: HexGrid) -> void:
	var triangulator := HexTriangulator.new(grid)
	triangulator.triangulate(cells)
	var terrain_mesh := triangulator.terrain.commit()
	_terrain.mesh = terrain_mesh
	_collision.shape = terrain_mesh.create_trimesh_shape() if terrain_mesh != null else null
	_rivers.mesh = triangulator.rivers.commit()
	_place_features()

# Trees and mountains, scattered round each tile's middle. The scatter is
# seeded from the tile's coordinates, so a tile looks the same every rebuild.
func _place_features() -> void:
	var trees: Array[Transform3D] = []
	var mountains: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	for cell in cells:
		if cell.is_underwater:
			continue
		rng.seed = hash(cell.coordinates)
		if cell.has_feature(HexCell.MOUNTAINS):
			# One main peak near the middle and two lesser ones beside it
			for i in 3:
				var reach := 0.15 if i == 0 else 0.6
				var size := 1.0 if i == 0 else rng.randf_range(0.55, 0.75)
				var height := rng.randf_range(MOUNTAIN_SCALE.x, MOUNTAIN_SCALE.y) * size
				var spot := _scatter_point(rng, cell, FEATURE_RADIUS * reach)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
					Vector3(MOUNTAIN_WIDTH * size, height, MOUNTAIN_WIDTH * size))
				mountains.append(Transform3D(basis, spot))
		elif cell.has_feature(HexCell.FOREST):
			for i in TREES_PER_FOREST:
				var spot := _scatter_point(rng, cell, FEATURE_RADIUS)
				var scale := rng.randf_range(TREE_SCALE.x, TREE_SCALE.y)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale)
				trees.append(Transform3D(basis, spot))
	_fill(_trees, trees)
	_fill(_mountains, mountains)

# A random point in a disc round the tile's middle, at the tile's height,
# nudged as the ground under it is
func _scatter_point(rng: RandomNumberGenerator, cell: HexCell, radius: float) -> Vector3:
	var angle := rng.randf() * TAU
	var distance := sqrt(rng.randf()) * radius
	var spot := cell.position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	return HexMetrics.perturb(spot)

func _fill(instance: MultiMeshInstance3D, transforms: Array[Transform3D]) -> void:
	instance.multimesh.instance_count = transforms.size()
	for i in transforms.size():
		instance.multimesh.set_instance_transform(i, transforms[i])
