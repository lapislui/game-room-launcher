class_name Materials
extends RefCounted
## Photo-scanned surface materials (CC0, from Poly Haven; see CREDITS.md).
## Each set under assets/textures/<name>/ has albedo, normal and roughness maps,
## and most an ambient occlusion map.
## Materials use triplanar mapping in the mesh's own space, so a texture
## tiles at a real-world size on boxes of any size, and moving parts (drawers,
## doors) carry their texture with them instead of sliding through it.

const TEXTURE_DIR := "res://assets/textures/%s/%s.jpg"

# Named surfaces used around the rooms: texture set, tint, tile size in metres,
# and optionally a roughness multiplier (below 1 = glossier) and normal strength.
const SURFACES := {
	"game_floor": ["laminate_floor_02", Color(0.8, 0.66, 0.56), 2.0, 0.42],  # waxed: catches the neon
	"game_wall": ["stucco_grey", Color(0.42, 0.42, 0.48), 1.4, 1.0, 1.8],  # trowelled stucco
	"game_accent_wall": ["dark_brick_wall", Color(1.0, 0.82, 0.78), 1.6, 1.0, 1.4],
	"game_ceiling": ["beige_wall_001", Color(0.16, 0.15, 0.18), 2.0],
	"black_wood": ["flamed_black_veneer", Color(1.0, 1.0, 1.0), 0.9],
	"shelf_wood": ["smoked_walnut_veneer", Color(1.0, 0.95, 0.92), 0.8],
	"leather": ["brown_leather", Color(0.5, 0.45, 0.45), 0.5],
	"metal": ["metal_plate", Color(0.32, 0.32, 0.36), 0.6],
	"bedroom_floor": ["herringbone_parquet", Color(0.82, 0.68, 0.58), 2.0, 0.8],
	"bedroom_wall": ["plastered_wall_04", Color(0.6, 0.54, 0.72), 1.6, 1.0, 1.2],
	"bedroom_ceiling": ["beige_wall_001", Color(0.2, 0.18, 0.22), 2.0],
	"furniture_wood": ["dark_wood", Color(1.0, 1.0, 1.0), 0.9],
	"drawer_wood": ["dark_wood", Color(1.15, 1.08, 1.0), 0.9],
	"linen": ["rough_linen", Color(0.95, 0.95, 0.97), 0.5],
	"blanket": ["knitted_fleece", Color(0.45, 0.55, 0.85), 0.5],
	"velvet": ["velour_velvet", Color(1.0, 1.0, 1.0), 0.6],
	"bedroom_rug": ["wool_boucle", Color(1.0, 0.95, 0.88), 0.8],
	# Outside
	"siding": ["white_planks_clean", Color(0.9, 0.9, 0.92), 1.6],
	"siding_dark": ["white_planks_clean", Color(0.22, 0.22, 0.26), 1.6],
	"roof": ["concrete_pavement", Color(0.45, 0.45, 0.48), 3.0],
	"concrete": ["concrete_pavement", Color(0.85, 0.85, 0.85), 2.5],
	"asphalt": ["asphalt_02", Color(0.75, 0.75, 0.78), 4.0],
	"fence_wood": ["brown_planks_05", Color(0.9, 0.82, 0.75), 1.2],
	"bark": ["bark_brown_02", Color(0.85, 0.8, 0.75), 1.0],
	"leaves": ["forest_leaves_02", Color(0.55, 0.85, 0.45), 1.5],
	"pine_needles": ["forest_leaves_02", Color(0.3, 0.55, 0.35), 1.2],
	"town_brick": ["brick_wall_10", Color(1.0, 0.92, 0.88), 2.0],
	"town_concrete": ["concrete_tile_facade", Color(0.95, 0.95, 0.98), 3.0],
	"town_plaster": ["plastered_wall_04", Color(1.0, 0.86, 0.68), 2.0],
	"roof_tiles": ["grey_roof_tiles", Color(0.8, 0.78, 0.8), 2.0],
}

static var _cache := {}


## A named surface from SURFACES, optionally re-tinted (velvet takes any colour).
static func surface(surface_name: String, tint_override := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var spec: Array = SURFACES[surface_name]
	var tint: Color = spec[1] if tint_override.a == 0.0 else tint_override
	var rough: float = spec[3] if spec.size() > 3 else 1.0
	var bump: float = spec[4] if spec.size() > 4 else 1.0
	return textured(spec[0], tint, spec[2], rough, bump)


## Albedo + normal + roughness from assets/textures/<set>/, tinted, tiling
## every `tile_metres`. Shared: the same arguments return the same material.
static func textured(texture_set: String, tint := Color.WHITE, tile_metres := 1.0, rough := 1.0, bump := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [texture_set, tint.to_html(), tile_metres, rough, bump]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEXTURE_DIR % [texture_set, "albedo"])
	mat.albedo_color = tint
	mat.normal_enabled = true
	mat.normal_texture = load(TEXTURE_DIR % [texture_set, "normal"])
	mat.roughness_texture = load(TEXTURE_DIR % [texture_set, "roughness"])
	mat.roughness = rough
	mat.normal_scale = bump
	var ao_path := TEXTURE_DIR % [texture_set, "ao"]
	if ResourceLoader.exists(ao_path):  # crevices: mortar lines, plank gaps, weave
		mat.ao_enabled = true
		mat.ao_texture = load(ao_path)
		mat.ao_light_affect = 0.6
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / tile_metres
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = mat
	return mat


## A CC0 model from assets/models/<name>/ (Poly Haven glTF, real-world metres).
static func model(model_name: String, scale := 1.0) -> Node3D:
	var scene: PackedScene = load("res://assets/models/%s/%s_1k.gltf" % [model_name, model_name])
	var node := scene.instantiate() as Node3D
	node.name = model_name.to_pascal_case()
	node.scale = Vector3.ONE * scale
	return node


## Recolours a model (multiplies every surface's albedo), e.g. brown leather to black.
## emission scales any glowing parts (a lamp's bulb).
static func tint_model(node: Node, tint: Color, emission := 1.0) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for i in mesh_node.mesh.get_surface_count():
			var source := mesh_node.get_active_material(i) as BaseMaterial3D
			if source:
				var copy := source.duplicate() as BaseMaterial3D
				copy.albedo_color = source.albedo_color * tint
				copy.emission_energy_multiplier = source.emission_energy_multiplier * emission
				mesh_node.set_surface_override_material(i, copy)
	for child in node.get_children():
		tint_model(child, tint, emission)


## Stops a model casting shadows (for things hanging right next to a light).
static func no_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		no_shadows(child)
