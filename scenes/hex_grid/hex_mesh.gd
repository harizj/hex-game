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
	v3.y = neighbor.position.y
	v4.y = neighbor.position.y

	if cell.get_edge_type(neighbor) == HexEdgeType.SLOPE:
		_triangulate_edge_terraces(v1, v2, cell, v3, v4, neighbor)
	else:
		_add_quad(v1, v2, v3, v4)
		_add_quad_color(cell.color, neighbor.color)

	var next_neighbor := grid.get_neighbor(cell, HexDirection.next(direction))
	if direction <= HexDirection.E and next_neighbor != null:
		var v5 := v2 + HexMetrics.bridge(HexDirection.next(direction))
		v5.y = next_neighbor.position.y
		# Turned so the lowest of the three cells comes first. The order
		# round the corner stays clockwise whichever comes first.
		if cell.elevation <= neighbor.elevation:
			if cell.elevation <= next_neighbor.elevation:
				_triangulate_corner(v2, cell, v4, neighbor, v5, next_neighbor)
			else:
				_triangulate_corner(v5, next_neighbor, v2, cell, v4, neighbor)
		elif neighbor.elevation <= next_neighbor.elevation:
			_triangulate_corner(v4, neighbor, v5, next_neighbor, v2, cell)
		else:
			_triangulate_corner(v5, next_neighbor, v2, cell, v4, neighbor)

# A slope's bridge as terraces: a quad per step from the lower solid edge to
# the higher one
func _triangulate_edge_terraces(begin_left: Vector3, begin_right: Vector3, begin_cell: HexCell,
		end_left: Vector3, end_right: Vector3, end_cell: HexCell) -> void:
	var v3 := HexMetrics.terrace_lerp(begin_left, end_left, 1)
	var v4 := HexMetrics.terrace_lerp(begin_right, end_right, 1)
	var c2 := HexMetrics.terrace_lerp_color(begin_cell.color, end_cell.color, 1)
	_add_quad(begin_left, begin_right, v3, v4)
	_add_quad_color(begin_cell.color, c2)
	for i in range(2, HexMetrics.TERRACE_STEPS):
		var v1 := v3
		var v2 := v4
		var c1 := c2
		v3 = HexMetrics.terrace_lerp(begin_left, end_left, i)
		v4 = HexMetrics.terrace_lerp(begin_right, end_right, i)
		c2 = HexMetrics.terrace_lerp_color(begin_cell.color, end_cell.color, i)
		_add_quad(v1, v2, v3, v4)
		_add_quad_color(c1, c2)
	_add_quad(v3, v4, end_left, end_right)
	_add_quad_color(c2, end_cell.color)

# --- Corners ---
#
# Where three cells meet. `bottom` is the lowest; `left` and `right` follow it
# clockwise. What is drawn depends on the edges from the bottom cell to the
# other two (flat, slope or cliff), and between those two when both bottom
# edges are cliffs.

func _triangulate_corner(bottom: Vector3, bottom_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var left_edge_type := bottom_cell.get_edge_type(left_cell)
	var right_edge_type := bottom_cell.get_edge_type(right_cell)

	if left_edge_type == HexEdgeType.SLOPE:
		if right_edge_type == HexEdgeType.SLOPE:
			# Both sides terraced up to two cells level with each other
			_triangulate_corner_terraces(bottom, bottom_cell, left, left_cell, right, right_cell)
		elif right_edge_type == HexEdgeType.FLAT:
			# Left is one higher than the other two: terraces down from it
			_triangulate_corner_terraces(left, left_cell, right, right_cell, bottom, bottom_cell)
		else:
			_triangulate_corner_terraces_cliff(bottom, bottom_cell, left, left_cell, right, right_cell)
		return
	if right_edge_type == HexEdgeType.SLOPE:
		if left_edge_type == HexEdgeType.FLAT:
			# Right is one higher than the other two: terraces down from it
			_triangulate_corner_terraces(right, right_cell, bottom, bottom_cell, left, left_cell)
		else:
			_triangulate_corner_cliff_terraces(bottom, bottom_cell, left, left_cell, right, right_cell)
		return
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		# Cliffs up from the bottom to both, with a slope between them at the
		# top: terraces from the higher of the two, down to a cliff
		if left_cell.elevation < right_cell.elevation:
			_triangulate_corner_cliff_terraces(right, right_cell, bottom, bottom_cell, left, left_cell)
		else:
			_triangulate_corner_terraces_cliff(left, left_cell, right, right_cell, bottom, bottom_cell)
		return
	# No terraces at this corner: one triangle does
	_add_triangle(bottom, left, right)
	_add_triangle_colors(bottom_cell.color, left_cell.color, right_cell.color)

# Terraces up both sides from `begin` to `left` and `right`, which are level
# with each other: a triangle at the first step, then a strip per step
func _triangulate_corner_terraces(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var v3 := HexMetrics.terrace_lerp(begin, left, 1)
	var v4 := HexMetrics.terrace_lerp(begin, right, 1)
	var c3 := HexMetrics.terrace_lerp_color(begin_cell.color, left_cell.color, 1)
	var c4 := HexMetrics.terrace_lerp_color(begin_cell.color, right_cell.color, 1)
	_add_triangle(begin, v3, v4)
	_add_triangle_colors(begin_cell.color, c3, c4)
	for i in range(2, HexMetrics.TERRACE_STEPS):
		var v1 := v3
		var v2 := v4
		var c1 := c3
		var c2 := c4
		v3 = HexMetrics.terrace_lerp(begin, left, i)
		v4 = HexMetrics.terrace_lerp(begin, right, i)
		c3 = HexMetrics.terrace_lerp_color(begin_cell.color, left_cell.color, i)
		c4 = HexMetrics.terrace_lerp_color(begin_cell.color, right_cell.color, i)
		_add_quad(v1, v2, v3, v4)
		_add_quad_colors(c1, c2, c3, c4)
	_add_quad(v3, v4, left, right)
	_add_quad_colors(c3, c4, left_cell.color, right_cell.color)

# Terraces up the left side and a cliff up the right. The terraces fan into a
# boundary point one level up the cliff, which collapses them onto it.
# `begin` may be the higher end (the cliff-cliff-slope case), so the distance
# up the cliff is taken as a positive fraction either way.
func _triangulate_corner_terraces_cliff(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var b := absf(1.0 / (right_cell.elevation - begin_cell.elevation))
	var boundary := begin.lerp(right, b)
	var boundary_color := begin_cell.color.lerp(right_cell.color, b)
	_triangulate_boundary_triangle(begin, begin_cell, left, left_cell, boundary, boundary_color)
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		_triangulate_boundary_triangle(left, left_cell, right, right_cell, boundary, boundary_color)
	else:
		_add_triangle(left, right, boundary)
		_add_triangle_colors(left_cell.color, right_cell.color, boundary_color)

# The mirror image: a cliff up the left side and terraces up the right
func _triangulate_corner_cliff_terraces(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var b := absf(1.0 / (left_cell.elevation - begin_cell.elevation))
	var boundary := begin.lerp(left, b)
	var boundary_color := begin_cell.color.lerp(left_cell.color, b)
	_triangulate_boundary_triangle(right, right_cell, begin, begin_cell, boundary, boundary_color)
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		_triangulate_boundary_triangle(left, left_cell, right, right_cell, boundary, boundary_color)
	else:
		_add_triangle(left, right, boundary)
		_add_triangle_colors(left_cell.color, right_cell.color, boundary_color)

# Terraces from `begin` to `left`, each step a triangle to the boundary point
func _triangulate_boundary_triangle(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		boundary: Vector3, boundary_color: Color) -> void:
	var v2 := HexMetrics.terrace_lerp(begin, left, 1)
	var c2 := HexMetrics.terrace_lerp_color(begin_cell.color, left_cell.color, 1)
	_add_triangle(begin, v2, boundary)
	_add_triangle_colors(begin_cell.color, c2, boundary_color)
	for i in range(2, HexMetrics.TERRACE_STEPS):
		var v1 := v2
		var c1 := c2
		v2 = HexMetrics.terrace_lerp(begin, left, i)
		c2 = HexMetrics.terrace_lerp_color(begin_cell.color, left_cell.color, i)
		_add_triangle(v1, v2, boundary)
		_add_triangle_colors(c1, c2, boundary_color)
	_add_triangle(v2, left, boundary)
	_add_triangle_colors(c2, left_cell.color, boundary_color)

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
	# Averaged over its two triangles, in case the quad isn't quite flat
	var normal := ((v2 - v1).cross(v3 - v1) + (v4 - v2).cross(v3 - v2)).normalized()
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

func _add_quad_colors(c1: Color, c2: Color, c3: Color, c4: Color) -> void:
	_colors.append(c1)
	_colors.append(c2)
	_colors.append(c3)
	_colors.append(c4)
