class_name MeshBuilder
extends RefCounted

# Collects triangles for one mesh. Vertices aren't shared: each triangle has
# its own three, with a flat normal and one colour, which gives the faceted
# look. Triangles are clockwise seen from their front, as Godot expects.

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var use_uvs := false

func _init(with_uvs: bool = false) -> void:
	use_uvs = with_uvs

func add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	var normal := (c - a).cross(b - a).normalized()
	for _i in 3:
		normals.append(normal)
		colors.append(color)

func add_triangle_uv(a: Vector3, b: Vector3, c: Vector3,
		uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
	add_triangle(a, b, c, Color.WHITE)
	uvs.append(uv_a)
	uvs.append(uv_b)
	uvs.append(uv_c)

func is_empty() -> bool:
	return vertices.is_empty()

# The collected triangles as a mesh, or null if there are none
func commit() -> ArrayMesh:
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if use_uvs:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
