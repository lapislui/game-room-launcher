class_name Structure
extends Placeable
## A building piece (build mode's Build tab), Solarpunk style: floors, walls,
## walls with a window or a doorway, glass walls, pillars, railings, stairs
## and roofs, in wood or stone. They snap to a 2 m grid: floors, roofs and
## stairs into cells, walls and railings onto cell edges, pillars onto
## corners, and each level is 2.5 m up. Ids are "s_<shape>_<material>".
## Picking one back up (hold E) gives its materials back.

const CELL := 2.0
const WALL_HEIGHT := 2.5
const FLOOR_THICK := 0.2
const WALL_THICK := 0.15
const SHAPES := ["floor", "wall", "window", "door", "glasswall", "pillar", "railing", "stairs", "roof"]
const MATERIALS := ["wood", "stone"]
## What each piece costs, by shape (in planks or stone blocks for the
## material, plus glass).
const COST := {
	"floor": 4, "wall": 4, "window": 3, "door": 3, "glasswall": 1, "pillar": 2, "railing": 2, "stairs": 6, "roof": 4,
}
const GLASS := {"window": 2, "glasswall": 4}

var shape := "floor"
var material_kind := "wood"


static func id_for(piece_shape: String, piece_material: String) -> String:
	return "s_%s_%s" % [piece_shape, piece_material]


static func parse(id: String) -> Array:
	var parts := id.split("_")
	if parts.size() < 3:
		return ["floor", "wood"]
	return [parts[1], parts[2]]


## [[item id, how many], ...] to build one.
static func cost_of(id: String) -> Array:
	var p := parse(id)
	var out := []
	var base: int = COST.get(p[0], 4)
	if base > 0:
		out.append(["planks" if p[1] == "wood" else "stone", base])
	if GLASS.has(p[0]):
		out.append(["glass", GLASS[p[0]]])
	return out


## Edge pieces sit on a cell's edge; corner pieces on a corner; the rest in a cell.
static func snap_kind(piece_shape: String) -> String:
	if piece_shape in ["wall", "window", "door", "glasswall", "railing"]:
		return "edge"
	if piece_shape == "pillar":
		return "corner"
	return "cell"


func build_look() -> void:
	var p := parse(item_id)
	shape = p[0]
	material_kind = p[1]
	var mat: Material = Materials.surface("fence_wood", Color(0.95, 0.82, 0.66)) if material_kind == "wood" else Materials.surface("concrete", Color(1.0, 1.0, 1.0))
	var trim: Material = Materials.surface("fence_wood", Color(0.7, 0.55, 0.42)) if material_kind == "wood" else Materials.surface("concrete", Color(0.8, 0.8, 0.84))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.88, 1.0, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	var w := CELL
	var h := WALL_HEIGHT
	var t := WALL_THICK
	match shape:
		"floor":
			_solid(Vector3(w, FLOOR_THICK, w), Vector3(0, FLOOR_THICK / 2.0, 0), mat)
		"wall":
			_solid(Vector3(w, h, t), Vector3(0, h / 2.0, 0), mat)
		"window":
			_solid(Vector3(w, 1.0, t), Vector3(0, 0.5, 0), mat)  # below
			_solid(Vector3(w, 0.5, t), Vector3(0, h - 0.25, 0), mat)  # above
			_solid(Vector3(0.5, 1.0, t), Vector3(-0.75, 1.5, 0), mat)
			_solid(Vector3(0.5, 1.0, t), Vector3(0.75, 1.5, 0), mat)
			_solid(Vector3(1.0, 1.0, 0.02), Vector3(0, 1.5, 0), glass)
			add_child(Build.box_mesh(Vector3(1.04, 0.05, t + 0.06), trim, Vector3(0, 1.0, 0)))
		"door":
			_solid(Vector3(0.5, h, t), Vector3(-0.75, h / 2.0, 0), mat)
			_solid(Vector3(0.5, h, t), Vector3(0.75, h / 2.0, 0), mat)
			_solid(Vector3(1.0, h - 2.15, t), Vector3(0, 2.15 + (h - 2.15) / 2.0, 0), mat)
		"glasswall":
			_solid(Vector3(w - 0.12, h - 0.12, 0.03), Vector3(0, h / 2.0, 0), glass)
			for x in [-w / 2.0 + 0.04, w / 2.0 - 0.04]:
				add_child(Build.box_mesh(Vector3(0.08, h, t), trim, Vector3(x, h / 2.0, 0)))
			for y in [0.04, h - 0.04]:
				add_child(Build.box_mesh(Vector3(w, 0.08, t), trim, Vector3(0, y, 0)))
		"pillar":
			_solid(Vector3(0.3, h, 0.3), Vector3(0, h / 2.0, 0), mat)
		"railing":
			_solid(Vector3(w, 0.08, 0.08), Vector3(0, 1.0, 0), trim)
			for k in 5:
				add_child(Build.box_mesh(Vector3(0.06, 1.0, 0.06), mat, Vector3(-w / 2.0 + 0.05 + k * (w - 0.1) / 4.0, 0.5, 0)))
			add_child(Build.box_shape(Vector3(w, 1.05, 0.12), Vector3(0, 0.525, 0)))
		"stairs":
			# Two cells long (so the slope is gentle enough to walk up), rising
			# one level towards -Z.
			var steps := 10
			var rise := h + FLOOR_THICK
			for k in steps:
				var step_h := rise * (k + 1) / steps
				add_child(Build.box_mesh(Vector3(w, step_h, CELL * 2.0 / steps), mat,
					Vector3(0, step_h / 2.0, CELL - (k + 0.5) * CELL * 2.0 / steps)))
			var ramp := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var length := sqrt(rise * rise + 4.0 * CELL * CELL)
			box.size = Vector3(w, 0.1, length)
			ramp.shape = box
			ramp.position = Vector3(0, rise / 2.0, 0)
			ramp.rotation.x = atan2(rise, CELL * 2.0)  # tips the +Z end down: low at +Z, high at -Z
			add_child(ramp)
		"roof":
			# A gentle slope, low at +Z, high at -Z.
			var slope := Node3D.new()
			slope.position = Vector3(0, 0.5, 0)
			slope.rotation.x = atan2(1.0, CELL)
			var tiles := Materials.surface("roof_tiles") if material_kind == "wood" else Materials.surface("roof")
			slope.add_child(Build.box_mesh(Vector3(w + 0.2, 0.12, sqrt(1.0 + CELL * CELL) + 0.2), tiles))
			add_child(slope)
			var roof_shape := Build.box_shape(Vector3(w + 0.2, 0.12, sqrt(1.0 + CELL * CELL) + 0.2), slope.position)
			roof_shape.rotation = slope.rotation  # (shapes must be the body's own children)
			add_child(roof_shape)


func _solid(size: Vector3, at: Vector3, mat: Material) -> void:
	add_child(Build.box_mesh(size, mat, at))
	add_child(Build.box_shape(size, at))


func footprint() -> Vector3:
	match shape:
		"floor":
			return Vector3(CELL, FLOOR_THICK, CELL)
		"wall", "window", "door", "glasswall":
			return Vector3(CELL, WALL_HEIGHT, WALL_THICK)
		"pillar":
			return Vector3(0.3, WALL_HEIGHT, 0.3)
		"railing":
			return Vector3(CELL, 1.05, 0.12)
		"stairs":
			return Vector3(CELL, WALL_HEIGHT + FLOOR_THICK, CELL * 2.0)
		"roof":
			return Vector3(CELL, 1.1, CELL)
	return Vector3.ONE


func info() -> String:
	return "%s (%s)" % [shape.capitalize().replace("Glasswall", "Glass wall"), material_kind]


func get_prompt() -> String:
	return "%s      [Hold E]  Take down (materials back)" % info()
