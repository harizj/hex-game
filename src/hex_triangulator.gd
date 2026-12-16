class_name HexTriangulator
extends RefCounted

# Builds the terrain and river water meshes for a set of cells.
#
# Each hex is a solid hexagon at its own height. Between it and each neighbour
# is a strip, the bridge, and where three cells meet a corner. Each bridge and
# corner is shared, so only one cell draws it: bridges toward NE, E and SE, and
# corners from NE and E.
#
# A bridge is drawn from its cross-section, a list of (t, height) points from
# this cell (t = 0) to the neighbour (t = 1): flat, terraced for a one-level
# slope, a cliff, or a river channel. The same cross-sections close the corners,
# so corners and bridges always meet. Corners without a river follow the
# tutorial's case analysis; corners with one are a fan from a low point in the
# middle, so the channels join.
#
# Every vertex is perturbed (HexMetrics.perturb) as it is added. Colours come
# from the shape: see _auto_color.

const AUTO := Color(-1, -1, -1, -1)

const SAND := Color(0.80, 0.72, 0.52)
const SEABED := Color(0.22, 0.30, 0.30)
const GRASS := Color(0.34, 0.55, 0.20)
const GRASS_DRY := Color(0.50, 0.58, 0.26)
const DIRT := Color(0.47, 0.35, 0.22)
const ROCK := Color(0.45, 0.43, 0.41)
const MUD := Color(0.33, 0.27, 0.19)

var grid: HexGrid
var terrain := MeshBuilder.new()
var rivers := MeshBuilder.new(true)

static var _color_noise: FastNoiseLite

func _init(for_grid: HexGrid) -> void:
	grid = for_grid
	if _color_noise == null:
		_color_noise = FastNoiseLite.new()
		_color_noise.seed = 7
		_color_noise.frequency = 0.04

func triangulate(cells: Array[HexCell]) -> void:
	for cell in cells:
		for direction in 6:
			_triangulate_direction(cell, direction)

func _triangulate_direction(cell: HexCell, direction: int) -> void:
	var center := cell.position
	var e := _edge_points(center + HexMetrics.first_solid_corner(direction),
		center + HexMetrics.second_solid_corner(direction))
	for i in HexMetrics.EDGE_SEGMENTS:
		_tri(center, e[i], e[i + 1])
	if direction <= HexDirection.SE:
		_triangulate_connection(cell, direction, e)

# Evenly spaced points along an edge, both ends included
func _edge_points(from: Vector3, to: Vector3) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in HexMetrics.EDGE_SEGMENTS + 1:
		points.append(from.lerp(to, float(i) / HexMetrics.EDGE_SEGMENTS))
	return points

# --- Cross-sections ---

# From cell x (t = 0) to cell y (t = 1). The same whichever way round it is
# asked for, read backwards, so a corner can take it from either cell.
static func cross_section(x: HexCell, y: HexCell, river: bool) -> PackedVector2Array:
	var hx := x.position.y
	var hy := y.position.y
	var out := PackedVector2Array()
	if river:
		var low := minf(hx, hy)
		var bed := HexMetrics.river_bed_y(low)
		out.append(Vector2(0.0, hx))
		out.append(Vector2(HexMetrics.RIVER_BANK, low))
		out.append(Vector2(HexMetrics.RIVER_BED, bed))
		out.append(Vector2(1.0 - HexMetrics.RIVER_BED, bed))
		out.append(Vector2(1.0 - HexMetrics.RIVER_BANK, low))
		out.append(Vector2(1.0, hy))
	elif x.get_edge_type(y) == HexEdgeType.SLOPE:
		for step in HexMetrics.TERRACE_STEPS + 1:
			var t := step * HexMetrics.HORIZONTAL_TERRACE_STEP_SIZE
			var f := 1.0 if step == HexMetrics.TERRACE_STEPS else HexMetrics.terrace_height_fraction(step)
			out.append(Vector2(t, hx + (hy - hx) * f))
	else:
		out.append(Vector2(0.0, hx))
		out.append(Vector2(1.0, hy))
	return out

# What a segment of the cross-section from x to y is made of: mud in a river's
# bed and banks, dirt on a terrace ramp, rock on a cliff, and otherwise
# whatever its shape says (_auto_color). Terraces alternate ramp and ledge,
# starting with a ramp.
static func _segment_color(x: HexCell, y: HexCell, river: bool, segment: int) -> Color:
	if river:
		return MUD if segment >= 1 and segment <= 3 else AUTO
	match x.get_edge_type(y):
		HexEdgeType.SLOPE:
			return DIRT if segment % 2 == 0 else AUTO
		HexEdgeType.CLIFF:
			return ROCK
	return AUTO

# Points of a cross-section laid between two ground points
static func _section_points(from: Vector3, to: Vector3, section: PackedVector2Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for s in section:
		var p := from.lerp(to, s.x)
		p.y = s.y
		points.append(p)
	return points

# --- Bridges ---

func _triangulate_connection(cell: HexCell, direction: int, e: Array[Vector3]) -> void:
	var neighbor := grid.get_neighbor(cell, direction)
	if neighbor == null:
		return
	var bridge := HexMetrics.bridge(direction)
	var edge := grid.get_edge(cell, direction)
	var river := edge != null and edge.river
	var section := cross_section(cell, neighbor, river)

	# One column of cross-section points per point along the edge
	var columns: Array = []
	for a in e.size():
		columns.append(_section_points(e[a], e[a] + bridge, section))
	for a in HexMetrics.EDGE_SEGMENTS:
		var near: Array[Vector3] = columns[a]
		var far: Array[Vector3] = columns[a + 1]
		for k in section.size() - 1:
			_quad(near[k], far[k], near[k + 1], far[k + 1], _segment_color(cell, neighbor, river, k))

	if river:
		_triangulate_river_bridge(cell, neighbor, edge, e, bridge)

	var next_direction := HexDirection.next(direction)
	var next_neighbor := grid.get_neighbor(cell, next_direction)
	if direction <= HexDirection.E and next_neighbor != null:
		var v2 := e[e.size() - 1]
		var v4 := v2 + bridge
		v4.y = neighbor.position.y
		var v5 := v2 + HexMetrics.bridge(next_direction)
		v5.y = next_neighbor.position.y
		var river_sides := [
			_river_between(cell, neighbor),
			_river_between(neighbor, next_neighbor),
			_river_between(next_neighbor, cell),
		]
		if true in river_sides:
			_triangulate_river_corner([v2, v4, v5], [cell, neighbor, next_neighbor], river_sides)
		else:
			_triangulate_sorted_corner(v2, cell, v4, neighbor, v5, next_neighbor)

func _river_between(x: HexCell, y: HexCell) -> bool:
	var edge := grid.get_edge_between_cells(x, y)
	return edge != null and edge.river

# The water surface along a river bridge. UV.x runs across the channel and
# UV.y along it, increasing the way the river flows.
func _triangulate_river_bridge(cell: HexCell, neighbor: HexCell, edge: HexEdge,
		e: Array[Vector3], bridge: Vector3) -> void:
	var water_y := HexMetrics.river_water_y(minf(cell.position.y, neighbor.position.y))
	var length := e[0].distance_to(e[e.size() - 1])
	for a in HexMetrics.EDGE_SEGMENTS:
		var p1 := e[a] + bridge * HexMetrics.RIVER_WATER_EDGE
		var p2 := e[a + 1] + bridge * HexMetrics.RIVER_WATER_EDGE
		var p3 := e[a] + bridge * (1.0 - HexMetrics.RIVER_WATER_EDGE)
		var p4 := e[a + 1] + bridge * (1.0 - HexMetrics.RIVER_WATER_EDGE)
		p1.y = water_y
		p2.y = water_y
		p3.y = water_y
		p4.y = water_y
		var v1 := float(a) / HexMetrics.EDGE_SEGMENTS
		var v2 := float(a + 1) / HexMetrics.EDGE_SEGMENTS
		if not edge.flow_forward:
			v1 = 1.0 - v1
			v2 = 1.0 - v2
		v1 *= length / RIVER_UV_LENGTH
		v2 *= length / RIVER_UV_LENGTH
		_river_quad(p1, p2, p3, p4,
			Vector2(0.0, v1), Vector2(0.0, v2), Vector2(1.0, v1), Vector2(1.0, v2))

# World units per repeat of the river's flow pattern
const RIVER_UV_LENGTH := 10.0

func _river_quad(v1: Vector3, v2: Vector3, v3: Vector3, v4: Vector3,
		uv1: Vector2, uv2: Vector2, uv3: Vector2, uv4: Vector2) -> void:
	var p1 := HexMetrics.perturb(v1)
	var p2 := HexMetrics.perturb(v2)
	var p3 := HexMetrics.perturb(v3)
	var p4 := HexMetrics.perturb(v4)
	rivers.add_triangle_uv(p1, p3, p2, uv1, uv3, uv2)
	rivers.add_triangle_uv(p2, p3, p4, uv2, uv3, uv4)

# --- Corners with a river ---

# `points` are the three cells' corners round the vertex, clockwise, and
# `river_sides[i]` whether a river runs between cell i and cell i + 1. The
# ground is a fan from the middle, sunk to the lowest river bed, out to each
# side's cross-section; the water a fan over the river sides.
func _triangulate_river_corner(points: Array, cells: Array, river_sides: Array) -> void:
	var bed := INF
	var water_points: Array[Vector3] = []
	var water_uvs: Array[Vector2] = []
	var water_sum := 0.0
	var water_count := 0
	var p0: Vector3 = points[0]
	var p1: Vector3 = points[1]
	var p2: Vector3 = points[2]
	var middle: Vector3 = (p0 + p1 + p2) / 3.0
	for i in 3:
		if river_sides[i]:
			var x: HexCell = cells[i]
			var y: HexCell = cells[(i + 1) % 3]
			var low := minf(x.position.y, y.position.y)
			bed = minf(bed, HexMetrics.river_bed_y(low))
	middle.y = bed

	for i in 3:
		var x: HexCell = cells[i]
		var y: HexCell = cells[(i + 1) % 3]
		var river: bool = river_sides[i]
		var section := cross_section(x, y, river)
		var side := _section_points(points[i], points[(i + 1) % 3], section)
		for k in side.size() - 1:
			_tri(middle, side[k], side[k + 1], _segment_color(x, y, river, k))
		if river:
			var water_y := HexMetrics.river_water_y(minf(x.position.y, y.position.y))
			var from: Vector3 = points[i]
			var to: Vector3 = points[(i + 1) % 3]
			var w1 := from.lerp(to, HexMetrics.RIVER_WATER_EDGE)
			var w2 := from.lerp(to, 1.0 - HexMetrics.RIVER_WATER_EDGE)
			w1.y = water_y
			w2.y = water_y
			water_points.append(w1)
			water_points.append(w2)
			water_uvs.append(Vector2(0.0, 0.0))
			water_uvs.append(Vector2(1.0, 0.0))
			water_sum += water_y
			water_count += 1

	var water_middle: Vector3 = middle
	water_middle.y = water_sum / water_count
	var pm := HexMetrics.perturb(water_middle)
	var n := water_points.size()
	for i in n:
		# Two points make one side; with a single river side the fan is just
		# that wedge
		if n == 2 and i == 1:
			break
		var a := HexMetrics.perturb(water_points[i])
		var b := HexMetrics.perturb(water_points[(i + 1) % n])
		rivers.add_triangle_uv(pm, a, b, Vector2(0.5, 0.5), water_uvs[i], water_uvs[(i + 1) % n])

# --- Corners without a river: the tutorial's case analysis ---
#
# Turned so the lowest of the three cells comes first. The order round the
# corner stays clockwise whichever comes first.

func _triangulate_sorted_corner(v2: Vector3, cell: HexCell, v4: Vector3, neighbor: HexCell,
		v5: Vector3, next_neighbor: HexCell) -> void:
	if cell.elevation <= neighbor.elevation:
		if cell.elevation <= next_neighbor.elevation:
			_triangulate_corner(v2, cell, v4, neighbor, v5, next_neighbor)
		else:
			_triangulate_corner(v5, next_neighbor, v2, cell, v4, neighbor)
	elif neighbor.elevation <= next_neighbor.elevation:
		_triangulate_corner(v4, neighbor, v5, next_neighbor, v2, cell)
	else:
		_triangulate_corner(v5, next_neighbor, v2, cell, v4, neighbor)

# `bottom` is the lowest; `left` and `right` follow it clockwise. What is drawn
# depends on the edges from the bottom cell to the other two, and between
# those two when both bottom edges are cliffs.
func _triangulate_corner(bottom: Vector3, bottom_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var left_edge_type := bottom_cell.get_edge_type(left_cell)
	var right_edge_type := bottom_cell.get_edge_type(right_cell)

	if left_edge_type == HexEdgeType.SLOPE:
		if right_edge_type == HexEdgeType.SLOPE:
			_triangulate_corner_terraces(bottom, left, right)
		elif right_edge_type == HexEdgeType.FLAT:
			_triangulate_corner_terraces(left, right, bottom)
		else:
			_triangulate_corner_terraces_cliff(bottom, bottom_cell, left, left_cell, right, right_cell)
		return
	if right_edge_type == HexEdgeType.SLOPE:
		if left_edge_type == HexEdgeType.FLAT:
			_triangulate_corner_terraces(right, bottom, left)
		else:
			_triangulate_corner_cliff_terraces(bottom, bottom_cell, left, left_cell, right, right_cell)
		return
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		if left_cell.elevation < right_cell.elevation:
			_triangulate_corner_cliff_terraces(right, right_cell, bottom, bottom_cell, left, left_cell)
		else:
			_triangulate_corner_terraces_cliff(left, left_cell, right, right_cell, bottom, bottom_cell)
		return
	_tri(bottom, left, right)

# Terraces up both sides from `begin` to `left` and `right`, which are level
# with each other
func _triangulate_corner_terraces(begin: Vector3, left: Vector3, right: Vector3) -> void:
	var v3 := HexMetrics.terrace_lerp(begin, left, 1)
	var v4 := HexMetrics.terrace_lerp(begin, right, 1)
	_tri(begin, v3, v4, DIRT)
	for i in range(2, HexMetrics.TERRACE_STEPS):
		var v1 := v3
		var v2 := v4
		v3 = HexMetrics.terrace_lerp(begin, left, i)
		v4 = HexMetrics.terrace_lerp(begin, right, i)
		# Step i - 1 to i: a ramp when i - 1 is even, as on the bridges
		_quad(v1, v2, v3, v4, DIRT if (i - 1) % 2 == 0 else AUTO)
	_quad(v3, v4, left, right, DIRT)

# Terraces up the left side and a cliff up the right. The terraces fan into a
# boundary point one level up the cliff. The boundary is placed on the cliff's
# perturbed edge, so it isn't perturbed again.
func _triangulate_corner_terraces_cliff(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var b := absf(1.0 / (right_cell.elevation - begin_cell.elevation))
	var boundary := HexMetrics.perturb(begin).lerp(HexMetrics.perturb(right), b)
	_triangulate_boundary_triangle(begin, left, boundary)
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		_triangulate_boundary_triangle(left, right, boundary)
	else:
		_tri_perturbed(HexMetrics.perturb(left), HexMetrics.perturb(right), boundary)

# The mirror image: a cliff up the left side and terraces up the right
func _triangulate_corner_cliff_terraces(begin: Vector3, begin_cell: HexCell, left: Vector3, left_cell: HexCell,
		right: Vector3, right_cell: HexCell) -> void:
	var b := absf(1.0 / (left_cell.elevation - begin_cell.elevation))
	var boundary := HexMetrics.perturb(begin).lerp(HexMetrics.perturb(left), b)
	_triangulate_boundary_triangle(right, begin, boundary)
	if left_cell.get_edge_type(right_cell) == HexEdgeType.SLOPE:
		_triangulate_boundary_triangle(left, right, boundary)
	else:
		_tri_perturbed(HexMetrics.perturb(left), HexMetrics.perturb(right), boundary)

# Terraces from `begin` to `left`, each step a triangle to the boundary point
func _triangulate_boundary_triangle(begin: Vector3, left: Vector3, boundary: Vector3) -> void:
	var v2 := HexMetrics.perturb(HexMetrics.terrace_lerp(begin, left, 1))
	_tri_perturbed(HexMetrics.perturb(begin), v2, boundary)
	for i in range(2, HexMetrics.TERRACE_STEPS):
		var v1 := v2
		v2 = HexMetrics.perturb(HexMetrics.terrace_lerp(begin, left, i))
		_tri_perturbed(v1, v2, boundary)
	_tri_perturbed(v2, HexMetrics.perturb(left), boundary)

# --- Triangles ---

func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color = AUTO) -> void:
	_tri_perturbed(HexMetrics.perturb(a), HexMetrics.perturb(b), HexMetrics.perturb(c), color)

func _tri_perturbed(a: Vector3, b: Vector3, c: Vector3, color: Color = AUTO) -> void:
	# Whatever it is, under the sea it's seabed
	if color.r < 0.0 or (a.y + b.y + c.y) / 3.0 < HexMetrics.WATER_Y - 0.2:
		color = _auto_color(a, b, c)
	terrain.add_triangle(a, b, c, color)

# v1-v2 is one edge and v3-v4 the edge opposite it, in the same order
func _quad(v1: Vector3, v2: Vector3, v3: Vector3, v4: Vector3, color: Color = AUTO) -> void:
	_tri(v1, v3, v2, color)
	_tri(v2, v3, v4, color)

# The ground's colour where its construction doesn't say: seabed under the
# water, sand along the shore, grass on level ground, and rock on anything
# steep. Grass varies a little across the map so open country isn't one flat
# green, and dries out higher up.
func _auto_color(a: Vector3, b: Vector3, c: Vector3) -> Color:
	var center := (a + b + c) / 3.0
	var up := (c - a).cross(b - a).normalized().y
	if center.y < HexMetrics.WATER_Y - 0.2:
		return SEABED.lerp(SAND, clampf(center.y / HexMetrics.WATER_Y, 0.0, 1.0) * 0.5)
	if up > 0.85:
		if center.y < HexMetrics.WATER_Y + 1.2:
			return SAND
		var variation := (_color_noise.get_noise_2d(center.x, center.z) + 1.0) * 0.5
		var dryness := clampf((center.y - HexMetrics.ELEVATION_STEP) / (HexMetrics.ELEVATION_STEP * 2.0), 0.0, 1.0)
		return GRASS.lerp(GRASS_DRY, clampf(variation * 0.6 + dryness * 0.4, 0.0, 1.0))
	return ROCK
