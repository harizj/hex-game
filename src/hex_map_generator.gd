class_name HexMapGenerator

# Fills a fresh grid from HexMapSettings: elevation from smooth noise, mountains
# and forest scattered over the land, then rivers running downhill along tile
# edges. The same settings and seed always give the same map.

# How elevation is shared out over the land, lowest first: the rest is 3
const LAND_SHARES := [0.45, 0.35]
# Wavelength of the elevation noise, in world units: about ten hexes
const ELEVATION_FREQUENCY := 0.007
# How strongly the map's edges are pulled toward the sea, so land tends to sit
# in the middle with coast round it
const EDGE_FALLOFF := 0.35
# Rivers shorter than this many edges are dropped
const MIN_RIVER_LENGTH := 3
const MAX_RIVER_LENGTH := 200

static func generate(grid: HexGrid, settings: HexMapSettings) -> void:
	grid.create_map(settings.width, settings.height)
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.map_seed
	_set_elevation(grid, settings)
	_place_features(grid, settings)
	_place_rivers(grid, settings, rng)

static func _noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	return noise

# Each cell gets a noise value; the lowest `water` share become sea, and the
# land is shared out into levels 1 to 3 by rank, so the settings hold whatever
# the noise does
static func _set_elevation(grid: HexGrid, settings: HexMapSettings) -> void:
	var noise := _noise(settings.map_seed, ELEVATION_FREQUENCY)
	var bounds := grid.map_bounds()
	var center := bounds.get_center()
	var half := bounds.size * 0.5
	var ranked: Array = []
	for cell in grid.cells:
		var value := noise.get_noise_2d(cell.position.x, cell.position.z)
		# 0 in the middle, 1 at the edges
		var edge := maxf(absf(cell.position.x - center.x) / half.x, absf(cell.position.z - center.y) / half.y)
		value -= EDGE_FALLOFF * pow(edge, 3.0)
		ranked.append([value, cell])
	ranked.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var water_count := roundi(ranked.size() * settings.water)
	var land_count := ranked.size() - water_count
	var cut1 := water_count + roundi(land_count * LAND_SHARES[0])
	var cut2 := cut1 + roundi(land_count * LAND_SHARES[1])
	for i in ranked.size():
		var cell: HexCell = ranked[i][1]
		if i < water_count:
			cell.elevation = 0
		elif i < cut1:
			cell.elevation = 1
		elif i < cut2:
			cell.elevation = 2
		else:
			cell.elevation = 3

# Mountains favour high ground and come in ranges: each land cell is scored on
# its height and a second noise, and the top share get them. Forest then takes
# the top share of the remaining land by a third noise, so it grows in woods.
static func _place_features(grid: HexGrid, settings: HexMapSettings) -> void:
	var mountain_noise := _noise(settings.map_seed + 101, 0.02)
	var forest_noise := _noise(settings.map_seed + 202, 0.025)
	var land: Array = []
	for cell in grid.cells:
		cell.features.clear()
		if not cell.is_underwater:
			var height := (cell.elevation - 1) / float(HexMetrics.MAX_ELEVATION - 1)
			var n := (mountain_noise.get_noise_2d(cell.position.x, cell.position.z) + 1.0) * 0.5
			land.append([height * 0.6 + n * 0.4, cell])
	land.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var mountain_count := roundi(land.size() * settings.mountains)
	var rest: Array = []
	for i in land.size():
		var cell: HexCell = land[i][1]
		if i < mountain_count:
			cell.features.append(HexCell.MOUNTAINS)
		else:
			rest.append([forest_noise.get_noise_2d(cell.position.x, cell.position.z), cell])
	rest.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var forest_count := roundi(land.size() * settings.forests)
	for i in mini(forest_count, rest.size()):
		(rest[i][1] as HexCell).features.append(HexCell.FOREST)

# --- Rivers ---
#
# A river starts at a corner high in the land, where three land cells meet,
# and walks the lattice of tile edges downhill. An edge's height is the lower
# of its two cells', and a river never steps onto a higher edge, so it only
# ever runs down or level. It ends when it reaches the sea, the map's border, or
# another river, which it joins. One that gets stuck before then is dropped.

static func _place_rivers(grid: HexGrid, settings: HexMapSettings, rng: RandomNumberGenerator) -> void:
	var sources: Array = []
	for key: Vector2i in grid.vertex_cells:
		var around: Array = grid.vertex_cells[key]
		if around.size() < 3:
			continue
		var score := 0.0
		var dry := true
		for cell: HexCell in around:
			if cell.is_underwater:
				dry = false
			score += cell.elevation
			if cell.has_feature(HexCell.MOUNTAINS):
				score += 1.0
		if dry:
			sources.append([score + rng.randf() * 2.0, key])
	sources.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])

	var placed := 0
	for entry: Array in sources:
		if placed >= settings.rivers:
			break
		var start: Vector2i = entry[1]
		if _near_river(grid, start):
			continue
		var path := _walk_river(grid, start, rng)
		if path.size() >= MIN_RIVER_LENGTH:
			for step: Array in path:
				(step[0] as HexEdge).set_river(step[1])
			placed += 1

# Whether a river already touches this corner or one next to it, so new rivers
# don't start on top of old ones
static func _near_river(grid: HexGrid, key: Vector2i) -> bool:
	for edge: HexEdge in grid.vertex_edges.get(key, []):
		if edge.river or grid.vertex_has_river(edge.other_end(key)):
			return true
	return false

# [[edge, from_key], ...] downhill from `start`, or [] if it gets stuck
static func _walk_river(grid: HexGrid, start: Vector2i, rng: RandomNumberGenerator) -> Array:
	var path: Array = []
	var visited := {start: true}
	var current := start
	var last_height := INF
	while path.size() < MAX_RIVER_LENGTH:
		if not path.is_empty() and _river_can_end(grid, current):
			return path
		var best: Array = []
		var best_score := INF
		for edge: HexEdge in grid.vertex_edges.get(current, []):
			var next := edge.other_end(current)
			if edge.river or visited.has(next):
				continue
			var cells := grid.get_edge_cells(edge)
			var x: HexCell = cells[0]
			var y: HexCell = cells[1]
			if x.is_underwater or y.is_underwater:
				continue
			var height := mini(x.elevation, y.elevation)
			if height > last_height:
				continue
			# Lowest edge first, then the corner beyond that is lowest, with a
			# little chance to keep rivers from running straight
			var score := height * 10.0 + _vertex_min_elevation(grid, next) + rng.randf() * 1.5
			if score < best_score:
				best_score = score
				best = [edge, next, height]
		if best.is_empty():
			return []
		path.append([best[0], current])
		visited[best[1]] = true
		current = best[1]
		last_height = best[2]
	return []

# The sea, the map's border, or another river
static func _river_can_end(grid: HexGrid, key: Vector2i) -> bool:
	var around: Array = grid.vertex_cells.get(key, [])
	if around.size() < 3:
		return true
	for cell: HexCell in around:
		if cell.is_underwater:
			return true
	return grid.vertex_has_river(key)

static func _vertex_min_elevation(grid: HexGrid, key: Vector2i) -> int:
	var lowest := HexMetrics.MAX_ELEVATION
	for cell: HexCell in grid.vertex_cells.get(key, []):
		lowest = mini(lowest, cell.elevation)
	return lowest
