class_name HexMesh
extends MeshInstance3D

# The grid drawn as one mesh, rebuilt from the cells whenever they change,
# coloured by vertex. A collision shape built from the same triangles lets
# clicks find the cell under the cursor.
#
# Each hex is a solid hexagon in its own colour, with blend regions between
# it and its neighbours: a bridge along each shared edge, and a triangle where
# three cells meet. Each bridge and triangle is shared, so only one cell draws
# it: bridges toward NE, E and SE, and triangles from NE and E.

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

func triangulate(grid: HexGrid) -> void:
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	for cell in grid.cells:
		_triangulate_cell(grid, cell)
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

func _triangulate_cell(grid: HexGrid, cell: HexCell) -> void:
	for direction in 6:
		_triangulate_direction(grid, cell, direction)

func _triangulate_direction(grid: HexGrid, cell: HexCell, direction: int) -> void:
	var center := cell.position
	var v1 := center + HexMetrics.first_solid_corner(direction)
	var v2 := center + HexMetrics.second_solid_corner(direction)
	_add_triangle(center, v1, v2)
	_add_triangle_color(cell.color)
	if direction <= HexDirection.SE:
		_triangulate_connection(grid, cell, direction, v1, v2)

# The bridge from this cell's solid edge v1-v2 to the neighbour's, and for NE
# and E the triangle at the edge's second corner. Nothing toward the border.
func _triangulate_connection(grid: HexGrid, cell: HexCell, direction: int,
		v1: Vector3, v2: Vector3) -> void:
	var neighbor := grid.get_neighbor(cell, direction)
	if neighbor == null:
		return
	var bridge := HexMetrics.bridge(direction)
	var v3 := v1 + bridge
	var v4 := v2 + bridge
	_add_quad(v1, v2, v3, v4)
	_add_quad_color(cell.color, neighbor.color)

	var next_neighbor := grid.get_neighbor(cell, HexDirection.next(direction))
	if direction <= HexDirection.E and next_neighbor != null:
		_add_triangle(v2, v4, v2 + HexMetrics.bridge(HexDirection.next(direction)))
		_add_triangle_colors(cell.color, neighbor.color, next_neighbor.color)

# Godot treats clockwise triangles as front-facing, and the corners run
# clockwise seen from above, so these face up. Vertices aren't shared between
# shapes: each gets its own, with a flat normal.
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

func _add_triangle_colors(c1: Color, c2: Color, c3: Color) -> void:
	_colors.append(c1)
	_colors.append(c2)
	_colors.append(c3)

# v1-v2 is one edge and v3-v4 the edge opposite it, in the same order. Two
# triangles, v1 v3 v2 and v2 v3 v4, both clockwise.
func _add_quad(v1: Vector3, v2: Vector3, v3: Vector3, v4: Vector3) -> void:
	var vertex_index := _vertices.size()
	_vertices.append(v1)
	_vertices.append(v2)
	_vertices.append(v3)
	_vertices.append(v4)
	var normal := (v2 - v1).cross(v3 - v1).normalized()
	for _i in 4:
		_normals.append(normal)
	_indices.append(vertex_index)
	_indices.append(vertex_index + 2)
	_indices.append(vertex_index + 1)
	_indices.append(vertex_index + 1)
	_indices.append(vertex_index + 2)
	_indices.append(vertex_index + 3)

# The first colour along v1-v2, the second along v3-v4
func _add_quad_color(c1: Color, c2: Color) -> void:
	_colors.append(c1)
	_colors.append(c1)
	_colors.append(c2)
	_colors.append(c2)
