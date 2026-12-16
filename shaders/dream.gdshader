shader_type canvas_item;
// The dreamy haze while the house tidies itself: a soft lavender glow that
// gathers at the edges, with a slow shimmer.

uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centred = UV - vec2(0.5);
	float edge = smoothstep(0.25, 0.75, length(centred * vec2(1.25, 1.0)));
	float shimmer = 0.5 + 0.5 * sin(TIME * 1.7 + UV.y * 9.0 + UV.x * 4.0);
	vec3 tint = mix(vec3(0.75, 0.6, 1.0), vec3(1.0, 0.85, 0.7), shimmer * 0.35);
	float alpha = amount * (0.12 + edge * 0.55 + shimmer * 0.04);
	COLOR = vec4(tint, alpha);
}
