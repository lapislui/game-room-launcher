shader_type canvas_item;
// Looking through binoculars: two overlapping circles, black outside.

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = (UV - vec2(0.5)) * aspect;
	float r = 0.36;
	float left = length(p - vec2(-0.19, 0.0));
	float right = length(p - vec2(0.19, 0.0));
	float inside = 1.0 - smoothstep(r - 0.015, r, min(left, right));
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - inside);
}
