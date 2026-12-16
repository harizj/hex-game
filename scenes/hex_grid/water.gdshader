// The sea: one flat plane over the whole map at the water level. Land rises
// through it, so the shoreline is wherever the terrain crosses it. Translucent,
// so the sandy floor shows through the shallows, with slow ripples.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 water_color : source_color = vec3(0.10, 0.36, 0.50);
uniform float opacity = 0.86;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float t = TIME;
	// Two crossing sets of waves, as slopes for the normal
	float dx = cos(p.x * 0.21 + t * 0.9) * 0.6 + cos((p.x + p.y) * 0.13 - t * 0.7) * 0.4;
	float dz = cos(p.y * 0.17 - t * 1.1) * 0.6 + cos((p.x - p.y) * 0.11 + t * 0.6) * 0.4;
	NORMAL_MAP = normalize(vec3(0.5 + dx * 0.06, 0.5 + dz * 0.06, 1.0));
	ALBEDO = water_color;
	ALPHA = opacity;
	ROUGHNESS = 0.2;
	SPECULAR = 0.35;
}
