class_name HexMesh
extends MeshInstance3D

# The grid drawn as one mesh, rebuilt from the cells whenever they change: six
# triangles per hex, coloured by vertex. A collision shape built from the same
# triangles lets clicks find the cell under the cursor.

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

var _collision_shape: CollisionShape3D

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material_override = material
	var body := StaticBody3D.new()
	_collision_shape = CollisionShape3D.new()
	body.add_child(_collision_shape)
	add_child(body)

func triangulate(cells: Array[HexCell]) -> void:
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	for cell in cells:
		_triangulate_cell(cell)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = array_mesh
	_collision_shape.shape = array_mesh.create_trimesh_shape()

func _triangulate_cell(cell: HexCell) -> void:
	var center := cell.position
	for i in 6:
		_add_triangle(center, center + HexMetrics.CORNERS[i], center + HexMetrics.CORNERS[i + 1])
		_add_triangle_color(cell.color)

# Godot treats clockwise triangles as front-facing, and the corners run
# clockwise seen from above, so these face up. Vertices aren't shared: each
# triangle gets its own three, with a flat normal.
func _add_triangle(v1: Vector3, v2: Vector3, v3: Vector3) -> void:
	var vertex_index := _vertices.size()
	_vertices.append(v1)
	_vertices.append(v2)
	_vertices.append(v3)
	var normal := (v3 - v1).cross(v2 - v1).normalized()
	for _i in 3:
		_normals.append(normal)
	_indices.append(vertex_index)
	_indices.append(vertex_index + 1)
	_indices.append(vertex_index + 2)

func _add_triangle_color(color: Color) -> void:
	for _i in 3:
		_colors.append(color)
