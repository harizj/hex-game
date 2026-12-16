class_name HexGrid
extends Node3D

# The map: a rectangle of hex cells, their shared edges, and the chunks that
# draw them. Rows are offset half a hex from each other, odd rows to the
# right, so the map stays a rectangle; north is -Z (HexMetrics).
#
# Besides the cells, the grid indexes the lattice of hex corners ("vertices"):
# which cells and which edges meet at each. Rivers run along that lattice.

const WATER_SHADER := preload("res://scenes/hex_grid/water.gdshader")
# How far the sea plane reaches past the map, so its edge isn't seen
const WATER_MARGIN := 400.0

var width := 0
var height := 0
var cells: Array[HexCell] = []

# Vertex key -> the cells, and the edges, that meet there
var vertex_cells: Dictionary = {}
var vertex_edges: Dictionary = {}

var _chunks: Array[HexGridChunk] = []
var _chunk_count_x := 0
var _dirty_chunks: Dictionary = {}

var _water: MeshInstance3D

func _ready() -> void:
	_water = MeshInstance3D.new()
	_water.name = "Water"
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	_water.material_override = material
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)

# Replaces whatever map there was with `new_width` x `new_height` cells of
# sea floor, edges and chunks laid out but nothing drawn. The generator fills
# it in and calls refresh_all().
func create_map(new_width: int, new_height: int) -> void:
	for chunk in _chunks:
		chunk.queue_free()
	_chunks.clear()
	_dirty_chunks.clear()
	cells.clear()
	vertex_cells.clear()
	vertex_edges.clear()
	width = new_width
	height = new_height

	for row in height:
		for col in width:
			_create_cell(col, row)
	for cell in cells:
		for i in 6:
			var key := corner_key(cell, i)
			if not vertex_cells.has(key):
				vertex_cells[key] = []
			vertex_cells[key].append(cell)
		for direction in 3:
			if get_neighbor(cell, direction) != null:
				_create_edge(cell, direction)

	_chunk_count_x = ceili(float(width) / HexMetrics.CHUNK_SIZE)
	var chunk_count_z := ceili(float(height) / HexMetrics.CHUNK_SIZE)
	for i in _chunk_count_x * chunk_count_z:
		var chunk := HexGridChunk.new()
		chunk.name = "Chunk%d" % i
		add_child(chunk)
		_chunks.append(chunk)
	for cell in cells:
		_chunk_of(cell).cells.append(cell)

	var bounds := map_bounds()
	var plane := PlaneMesh.new()
	plane.size = bounds.size + Vector2(WATER_MARGIN, WATER_MARGIN) * 2.0
	_water.mesh = plane
	_water.position = Vector3(bounds.get_center().x, HexMetrics.WATER_Y, bounds.get_center().y)

func _create_cell(col: int, row: int) -> void:
	@warning_ignore("integer_division")
	var x := (col + row * 0.5 - row / 2) * (HexMetrics.INNER_RADIUS * 2.0)
	var z := -row * (HexMetrics.OUTER_RADIUS * 1.5)
	var cell := HexCell.new()
	cell.position = Vector3(x, 0.0, z)
	cell.coordinates = HexCoordinates.from_offset(col, row)
	cell.elevation = 0
	cells.append(cell)

func _create_edge(cell: HexCell, direction: int) -> void:
	var edge := HexEdge.new()
	edge.owner_coords = cell.coordinates
	edge.direction = direction
	edge.a = corner_key(cell, direction)
	edge.b = corner_key(cell, direction + 1)
	cell.edges[direction] = edge
	for key: Vector2i in [edge.a, edge.b]:
		if not vertex_edges.has(key):
			vertex_edges[key] = []
		vertex_edges[key].append(edge)

# The map's extent on the ground, x and z, hex points included
func map_bounds() -> Rect2:
	var max_x := (width - 0.5) * HexMetrics.INNER_RADIUS * 2.0 + HexMetrics.INNER_RADIUS
	var min_z := -(height - 1) * HexMetrics.OUTER_RADIUS * 1.5 - HexMetrics.OUTER_RADIUS
	return Rect2(-HexMetrics.INNER_RADIUS, min_z,
		max_x + HexMetrics.INNER_RADIUS, HexMetrics.OUTER_RADIUS - min_z)

# --- Drawing ---

# Rebuilds every chunk now
func refresh_all() -> void:
	for chunk in _chunks:
		chunk.rebuild(self)
	_dirty_chunks.clear()

# Marks the cell's chunk for rebuilding, and its neighbours': bridges and
# corners it shares may be drawn by them. Rebuilt once, at the end of the frame.
func refresh_cell(cell: HexCell) -> void:
	_dirty_chunks[_chunk_of(cell)] = true
	for direction in 6:
		var neighbor := get_neighbor(cell, direction)
		if neighbor != null:
			_dirty_chunks[_chunk_of(neighbor)] = true

func _process(_delta: float) -> void:
	if _dirty_chunks.is_empty():
		return
	for chunk: HexGridChunk in _dirty_chunks:
		chunk.rebuild(self)
	_dirty_chunks.clear()

func _chunk_of(cell: HexCell) -> HexGridChunk:
	var offset := HexCoordinates.to_offset(cell.coordinates)
	@warning_ignore("integer_division")
	var index := offset.x / HexMetrics.CHUNK_SIZE + offset.y / HexMetrics.CHUNK_SIZE * _chunk_count_x
	return _chunks[index]

# --- Cells ---

# The cell at axial coordinates, or null off the grid
func get_cell_at(coords: Vector2i) -> HexCell:
	var offset := HexCoordinates.to_offset(coords)
	if offset.x < 0 or offset.x >= width or offset.y < 0 or offset.y >= height:
		return null
	return cells[offset.x + offset.y * width]

# The cell under a point in world space, or null off the grid
func get_cell(world_position: Vector3) -> HexCell:
	return get_cell_at(HexCoordinates.from_position(to_local(world_position)))

# Worked out from coordinates rather than stored on the cell: cells are
# RefCounted, and two that held each other would never be freed
func get_neighbor(cell: HexCell, direction: int) -> HexCell:
	return get_cell_at(cell.coordinates + HexDirection.AXIAL_OFFSETS[direction])

# --- Edges ---

# The edge on the cell's side `direction`, whichever cell owns it; null at the
# map's border
func get_edge(cell: HexCell, direction: int) -> HexEdge:
	if direction < 3:
		return cell.edges[direction]
	var neighbor := get_neighbor(cell, direction)
	if neighbor == null:
		return null
	return neighbor.edges[HexDirection.opposite(direction)]

# The edge between two neighbouring cells, or null if they aren't neighbours
func get_edge_between_cells(x: HexCell, y: HexCell) -> HexEdge:
	var index := HexDirection.AXIAL_OFFSETS.find(y.coordinates - x.coordinates)
	if index < 0:
		return null
	return get_edge(x, index)

# The two cells either side of an edge, owner first
func get_edge_cells(edge: HexEdge) -> Array[HexCell]:
	var owner := get_cell_at(edge.owner_coords)
	return [owner, get_neighbor(owner, edge.direction)]

# The edge joining two vertices, or null if none does
func get_edge_between_vertices(from_key: Vector2i, to_key: Vector2i) -> HexEdge:
	for edge: HexEdge in vertex_edges.get(from_key, []):
		if edge.other_end(from_key) == to_key:
			return edge
	return null

# --- Vertices ---

# A hex corner's key on the lattice: its position in whole steps of the inner
# radius across and half the outer radius down, which every corner lands on
static func vertex_key(local_position: Vector3) -> Vector2i:
	return Vector2i(roundi(local_position.x / HexMetrics.INNER_RADIUS),
		roundi(local_position.z / (HexMetrics.OUTER_RADIUS * 0.5)))

static func vertex_position(key: Vector2i) -> Vector3:
	return Vector3(key.x * HexMetrics.INNER_RADIUS, 0.0, key.y * HexMetrics.OUTER_RADIUS * 0.5)

static func corner_key(cell: HexCell, corner: int) -> Vector2i:
	return vertex_key(cell.position + HexMetrics.CORNERS[corner])

func vertex_has_river(key: Vector2i) -> bool:
	for edge: HexEdge in vertex_edges.get(key, []):
		if edge.river:
			return true
	return false

# The corner of the hex under `world_position` nearest to it
func nearest_vertex(world_position: Vector3) -> Variant:
	var cell := get_cell(world_position)
	if cell == null:
		return null
	var local := to_local(world_position)
	var best := corner_key(cell, 0)
	var best_distance := INF
	for i in 6:
		var corner := cell.position + HexMetrics.CORNERS[i]
		var distance := Vector2(corner.x - local.x, corner.z - local.z).length()
		if distance < best_distance:
			best_distance = distance
			best = corner_key(cell, i)
	return best

# Clears every river along edges that touch the cell, for when it becomes
# water, which rivers don't run beside
func clear_rivers_around(cell: HexCell) -> void:
	for direction in 6:
		var edge := get_edge(cell, direction)
		if edge != null and edge.river:
			edge.clear_river()
			_refresh_edge(edge)

func _refresh_edge(edge: HexEdge) -> void:
	for cell in get_edge_cells(edge):
		refresh_cell(cell)

# Sets a river on the edge from one vertex to the next, if both its cells are
# land. Returns whether it did.
func add_river(from_key: Vector2i, to_key: Vector2i) -> bool:
	var edge := get_edge_between_vertices(from_key, to_key)
	if edge == null:
		return false
	for cell in get_edge_cells(edge):
		if cell.is_underwater:
			return false
	edge.set_river(from_key)
	_refresh_edge(edge)
	return true

func remove_rivers_at(key: Vector2i) -> void:
	for edge: HexEdge in vertex_edges.get(key, []):
		if edge.river:
			edge.clear_river()
			_refresh_edge(edge)
