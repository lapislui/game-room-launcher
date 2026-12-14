shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// The sea: deep blue, lighter where shallow and at grazing angles, with two
// scrolling ripple normal maps. No transparency (cheap): the sea floor fades out
// under the colour.

uniform vec3 deep_color : source_color = vec3(0.02, 0.12, 0.2);
uniform vec3 shallow_color : source_color = vec3(0.1, 0.4, 0.45);
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float time_scale = 0.03;

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = world.xz / 18.0;
	vec3 n1 = texture(ripples, uv + vec2(TIME * time_scale, TIME * time_scale * 0.6)).rgb;
	vec3 n2 = texture(ripples, uv * 1.7 - vec2(TIME * time_scale * 0.8, -TIME * time_scale * 0.3)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color, shallow_color, fresnel * 0.6);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
