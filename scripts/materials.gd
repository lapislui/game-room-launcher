class_name Materials
extends RefCounted
## Photo-scanned surface materials (CC0, from Poly Haven; see CREDITS.md).
## Each set under assets/textures/<name>/ has albedo, normal and roughness maps.
## Materials use triplanar mapping in the mesh's own space, so a texture
## tiles at a real-world size on boxes of any size, and moving parts (drawers,
## doors) carry their texture with them instead of sliding through it.

const TEXTURE_DIR := "res://assets/textures/%s/%s.jpg"

# Named surfaces used around the rooms: texture set, tint, tile size in metres.
const SURFACES := {
	"game_floor": ["poly_wool_herringbone", Color(0.32, 0.32, 0.4), 0.9],
	"game_wall": ["plastered_wall_04", Color(0.23, 0.24, 0.36), 2.2],
	"game_ceiling": ["white_plaster_02", Color(0.16, 0.16, 0.2), 2.0],
	"black_wood": ["flamed_black_veneer", Color(0.75, 0.75, 0.78), 0.9],
	"shelf_wood": ["smoked_walnut_veneer", Color(0.6, 0.55, 0.52), 0.8],
	"leather": ["fabric_leather_02", Color(0.2, 0.2, 0.22), 0.6],
	"bedroom_floor": ["wood_floor", Color(1.0, 1.0, 1.0), 2.0],
	"bedroom_wall": ["plastered_wall_04", Color(0.62, 0.56, 0.7), 2.2],
	"bedroom_ceiling": ["white_plaster_02", Color(0.95, 0.94, 0.96), 2.0],
	"furniture_wood": ["dark_wood", Color(1.0, 1.0, 1.0), 0.9],
	"drawer_wood": ["dark_wood", Color(1.15, 1.08, 1.0), 0.9],
	"linen": ["rough_linen", Color(0.95, 0.95, 0.97), 0.5],
	"blanket": ["knitted_fleece", Color(0.45, 0.55, 0.85), 0.5],
	"velvet": ["velour_velvet", Color(1.0, 1.0, 1.0), 0.6],
	"bedroom_rug": ["wool_boucle", Color(1.0, 0.95, 0.88), 0.8],
}

static var _cache := {}


## A named surface from SURFACES, optionally re-tinted (velvet takes any colour).
static func surface(surface_name: String, tint_override := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var spec: Array = SURFACES[surface_name]
	var tint: Color = spec[1] if tint_override.a == 0.0 else tint_override
	return textured(spec[0], tint, spec[2])


## Albedo + normal + roughness from assets/textures/<set>/, tinted, tiling
## every `tile_metres`. Shared: the same arguments return the same material.
static func textured(texture_set: String, tint := Color.WHITE, tile_metres := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [texture_set, tint.to_html(), tile_metres]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEXTURE_DIR % [texture_set, "albedo"])
	mat.albedo_color = tint
	mat.normal_enabled = true
	mat.normal_texture = load(TEXTURE_DIR % [texture_set, "normal"])
	mat.roughness_texture = load(TEXTURE_DIR % [texture_set, "roughness"])
	mat.roughness = 1.0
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


## Stops a model casting shadows (for things hanging right next to a light).
static func no_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		no_shadows(child)
