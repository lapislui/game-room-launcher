shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The placement grid: lines every `cell` metres along two world axes (so it
// lines up with where things snap), fading out from the middle.

uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);
uniform vec3 axis_v = vec3(0.0, 0.0, 1.0);
uniform vec3 origin = vec3(0.0);
uniform float cell = 0.25;
uniform float radius = 1.6;
uniform vec4 colour : source_color = vec4(0.55, 0.9, 1.0, 0.8);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 rel = world_pos - origin;
	vec2 g = vec2(dot(world_pos, axis_u), dot(world_pos, axis_v)) / cell;
	vec2 d = abs(fract(g - 0.5) - 0.5) / fwidth(g);
	float line = 1.0 - clamp(min(d.x, d.y) - 0.5, 0.0, 1.0);
	float fade = 1.0 - smoothstep(radius * 0.4, radius, length(rel));
	ALBEDO = colour.rgb;
	ALPHA = line * fade * colour.a;
}
