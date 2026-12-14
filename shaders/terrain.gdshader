shader_type spatial;
// Island ground: sand near the sea, rock on steep slopes, grass elsewhere.
// Textures are CC0 from Poly Haven (leafy_grass, coast_sand_01, aerial_rocks_02),
// mapped from above in world space.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float grass_tile = 3.0;
uniform float sand_tile = 2.5;
uniform float rock_tile = 6.0;
uniform float sea_level = -1.6;
uniform vec3 grass_tint : source_color = vec3(0.56, 0.78, 0.42);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 xz = world_pos.xz;
	float sand_w = 1.0 - smoothstep(sea_level + 0.5, sea_level + 1.3, world_pos.y);
	float rock_w = 1.0 - smoothstep(0.66, 0.84, world_normal.y);
	vec3 grass = texture(grass_albedo, xz / grass_tile).rgb;
	// Big, soft patches of lighter and darker grass so the tiling doesn't show.
	float patch = texture(grass_albedo, xz / 57.0).g;
	grass *= mix(0.75, 1.2, patch) * grass_tint;
	vec3 sand = texture(sand_albedo, xz / sand_tile).rgb;
	vec3 rock = texture(rock_albedo, xz / rock_tile).rgb;
	vec3 n_grass = texture(grass_normal, xz / grass_tile).rgb;
	vec3 n_sand = texture(sand_normal, xz / sand_tile).rgb;
	vec3 n_rock = texture(rock_normal, xz / rock_tile).rgb;
	vec3 color = mix(grass, sand, sand_w);
	vec3 nmap = mix(n_grass, n_sand, sand_w);
	color = mix(color, rock, rock_w);
	nmap = mix(nmap, n_rock, rock_w);
	// Wet, darker sand right at the waterline.
	float wet = 1.0 - smoothstep(sea_level, sea_level + 0.5, world_pos.y);
	ALBEDO = color * mix(1.0, 0.6, wet);
	NORMAL_MAP = nmap;
	ROUGHNESS = mix(0.92, 0.45, wet);
}
