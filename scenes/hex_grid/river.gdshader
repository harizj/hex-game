// River water. UV.x runs across the channel and UV.y along it, increasing the
// way the river flows, so streaks scrolling along UV.y show the current.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 water_color : source_color = vec3(0.16, 0.42, 0.55);
uniform vec3 foam_color : source_color = vec3(0.75, 0.85, 0.90);
uniform float flow_speed = 0.6;
uniform float opacity = 0.85;

void fragment() {
	float along = UV.y - TIME * flow_speed;
	// Wavering streaks: a few bands along the flow, broken up across it
	float streak = sin(along * 18.0 + sin(UV.x * 9.0) * 2.0) * 0.5 + 0.5;
	streak *= sin(UV.x * 3.14159);
	streak = smoothstep(0.75, 1.0, streak);
	ALBEDO = mix(water_color, foam_color, streak * 0.35);
	ALPHA = opacity;
	ROUGHNESS = 0.1;
	SPECULAR = 0.5;
}
