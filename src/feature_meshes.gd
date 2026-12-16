class_name FeatureMeshes

# Low-poly models for the features that stand on a tile, built in code and
# shared by every chunk. Each is one unit tall from its base at the origin;
# instances are scaled up where they are placed.

const TRUNK := Color(0.36, 0.25, 0.15)
const LEAVES := Color(0.16, 0.36, 0.14)
const LEAVES_LIGHT := Color(0.22, 0.44, 0.17)
const MOUNTAIN_ROCK := Color(0.46, 0.43, 0.40)
const MOUNTAIN_DARK := Color(0.36, 0.34, 0.32)
const SNOW := Color(0.93, 0.94, 0.96)

static var _tree: ArrayMesh
static var _mountain: ArrayMesh
static var _material: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
	return _material

# A conifer: a short trunk under two stacked cones
static func tree() -> ArrayMesh:
	if _tree == null:
		var builder := MeshBuilder.new()
		_add_prism(builder, 0.08, 0.0, 0.3, 6, TRUNK)
		_add_cone(builder, 0.42, 0.2, 0.75, 7, LEAVES)
		_add_cone(builder, 0.32, 0.5, 1.0, 7, LEAVES_LIGHT)
		_tree = builder.commit()
	return _tree

# A rough peak: a ring of jagged ridges up to a snowy top
static func mountain() -> ArrayMesh:
	if _mountain == null:
		var builder := MeshBuilder.new()
		var sides := 8
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var base: Array[Vector3] = []
		var ridge: Array[Vector3] = []
		var snow_line: Array[Vector3] = []
		for i in sides:
			var angle := TAU * i / sides
			var r := rng.randf_range(0.85, 1.0)
			base.append(Vector3(cos(angle) * r, 0.0, sin(angle) * r))
			var ridge_angle := angle + rng.randf_range(-0.2, 0.2)
			var rr := rng.randf_range(0.4, 0.52)
			ridge.append(Vector3(cos(ridge_angle) * rr, rng.randf_range(0.45, 0.6), sin(ridge_angle) * rr))
			var sr := rng.randf_range(0.13, 0.18)
			snow_line.append(Vector3(cos(ridge_angle) * sr, rng.randf_range(0.78, 0.84), sin(ridge_angle) * sr))
		var peak := Vector3(rng.randf_range(-0.03, 0.03), 1.0, rng.randf_range(-0.03, 0.03))
		for i in sides:
			var j := (i + 1) % sides
			# Rock up to the snow line, alternating shades so the ridges read,
			# then a snow cap
			var shade := MOUNTAIN_ROCK if i % 2 == 0 else MOUNTAIN_DARK
			_add_upward_quad(builder, base[i], base[j], ridge[i], ridge[j], shade)
			_add_upward_quad(builder, ridge[i], ridge[j], snow_line[i], snow_line[j], shade.lightened(0.08))
			builder.add_triangle(snow_line[i], snow_line[j], peak, SNOW)
		_mountain = builder.commit()
	return _mountain

# Sides of a cone round the y axis, from `y0` at the rim to a point at `y1`.
# Ring points go clockwise seen from above (angle from +X toward +Z), so
# (rim i, rim i + 1, tip) faces outward.
static func _add_cone(builder: MeshBuilder, radius: float, y0: float, y1: float, sides: int, color: Color) -> void:
	var tip := Vector3(0.0, y1, 0.0)
	var base_center := Vector3(0.0, y0, 0.0)
	for i in sides:
		var a := _ring_point(radius, y0, i, sides)
		var b := _ring_point(radius, y0, i + 1, sides)
		builder.add_triangle(a, b, tip, color)
		# The underside, facing down, so the cone is closed from below
		builder.add_triangle(a, base_center, b, color.darkened(0.3))

static func _add_prism(builder: MeshBuilder, radius: float, y0: float, y1: float, sides: int, color: Color) -> void:
	for i in sides:
		var a := _ring_point(radius, y0, i, sides)
		var b := _ring_point(radius, y0, i + 1, sides)
		var c := _ring_point(radius, y1, i, sides)
		var d := _ring_point(radius, y1, i + 1, sides)
		_add_upward_quad(builder, a, b, c, d, color)

# a-b along the bottom, c-d above them, a to b clockwise seen from above, so
# the face looks outward
static func _add_upward_quad(builder: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	builder.add_triangle(a, b, c, color)
	builder.add_triangle(b, d, c, color)

static func _ring_point(radius: float, y: float, i: int, sides: int) -> Vector3:
	var angle := TAU * i / sides
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)
