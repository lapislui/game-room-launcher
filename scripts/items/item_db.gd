class_name ItemDB
extends RefCounted
## Every kind of item there is. Kinds:
##   "place"  - put it down in the world (it becomes a Placeable); hold E to pick it back up
##   "tool"   - held in your hand and used on things with LMB
##   "stack"  - plain goods (produce), stack up; LMB eats
##   "object" - a real object from the house (mug, game case...), carried in your hands
## All items, art and names are original.

const ICON_DIR := "res://assets/icons/%s.png"

const ITEMS := {
	# Solar and garden
	"solar_panel": {"name": "Solar panel", "kind": "place", "stack": 8, "desc": "Charges a battery bank nearby while the sun is up."},
	"battery": {"name": "Battery bank", "kind": "place", "stack": 4, "desc": "Stores power from panels and turbines within 12 m; lamps near it run on it."},
	"wind_turbine": {"name": "Wind turbine", "kind": "place", "stack": 4, "desc": "Small turbine: a little power, day and night."},
	"solar_lamp": {"name": "Garden lamp", "kind": "place", "stack": 16, "desc": "Lights up at night, powered by a battery bank within 12 m."},
	"planter": {"name": "Planter box", "kind": "place", "stack": 8, "desc": "Plant seeds in it, keep it watered, harvest."},
	"rain_barrel": {"name": "Rain barrel", "kind": "place", "stack": 4, "desc": "Collects rainwater slowly; fill the watering can from it."},
	"storage_crate": {"name": "Storage crate", "kind": "place", "stack": 4, "desc": "Holds 12 stacks. Look at it and press Tab."},
	"seeds_tomato": {"name": "Tomato seeds", "kind": "tool", "stack": 32, "desc": "LMB on an empty planter to sow.", "crop": "tomato"},
	"seeds_lettuce": {"name": "Lettuce seeds", "kind": "tool", "stack": 32, "desc": "LMB on an empty planter to sow.", "crop": "lettuce"},
	"seeds_sunflower": {"name": "Sunflower seeds", "kind": "tool", "stack": 32, "desc": "LMB on an empty planter to sow.", "crop": "sunflower"},
	"tomato": {"name": "Tomato", "kind": "stack", "stack": 64, "desc": "Fresh from the garden. LMB to eat."},
	"lettuce": {"name": "Lettuce", "kind": "stack", "stack": 64, "desc": "Crunchy. LMB to eat."},
	"sunflower": {"name": "Sunflower", "kind": "stack", "stack": 64, "desc": "Bright and cheerful. LMB to eat the seeds."},
	"watering_can": {"name": "Watering can", "kind": "tool", "stack": 1, "desc": "LMB on a planter to water it; on a rain barrel or the garden tap to fill it."},
	# Road trip
	"repair_kit": {"name": "Repair kit", "kind": "tool", "stack": 8, "desc": "LMB on the car to fix 50% of its damage."},
	"paraglider": {"name": "Paraglider", "kind": "tool", "stack": 1, "desc": "Jump in mid-air to open it (it only has to be in your backpack). W dives faster, S slows you down, jump again to let go."},
	"lantern": {"name": "Camping lantern", "kind": "tool", "stack": 1, "desc": "Lights up around you while it's in your hand."},
	"binoculars": {"name": "Binoculars", "kind": "tool", "stack": 1, "desc": "Hold LMB to look through them (5x zoom)."},
	# Fishing
	"fishing_rod": {"name": "Fishing rod", "kind": "tool", "stack": 1, "desc": "LMB at open water to cast. When the float dips, LMB to reel in. Rarer fish bite at night."},
	"sardine": {"name": "Sardine", "kind": "stack", "stack": 32, "desc": "A little silver fish. LMB to eat."},
	"bream": {"name": "Golden bream", "kind": "stack", "stack": 32, "desc": "A plump golden fish. LMB to eat."},
	"mackerel": {"name": "Mackerel", "kind": "stack", "stack": 32, "desc": "Blue and striped. LMB to eat."},
	"snapper": {"name": "Red snapper", "kind": "stack", "stack": 32, "desc": "A rare catch. LMB to eat."},
	"glowfin": {"name": "Glowfin", "kind": "stack", "stack": 32, "desc": "It glows! Only bites at night. LMB to eat (if you can bear to)."},
	"old_boot": {"name": "Old boot", "kind": "stack", "stack": 8, "desc": "Somebody lost this. Not for eating."},
	# Building materials (build mode, B)
	"planks": {"name": "Planks", "kind": "material", "stack": 64, "desc": "Wood for building: floors, walls, stairs, roofs (B to build)."},
	"stone": {"name": "Stone blocks", "kind": "material", "stack": 64, "desc": "Stone for building: sturdy floors and walls (B to build)."},
	"glass": {"name": "Glass panes", "kind": "material", "stack": 64, "desc": "For windows and glass walls (B to build)."},
	# Decor
	"wall_shelf": {"name": "Wall shelf", "kind": "place", "stack": 8, "desc": "Goes on a wall. A place for little things."},
	"wall_lamp": {"name": "Wall lamp", "kind": "place", "stack": 8, "desc": "Goes on a wall. Lights at night from a charged battery bank within 12 m."},
	"poster": {"name": "Poster", "kind": "place", "stack": 8, "desc": "Goes on a wall. A different print each time."},
	"potted_plant": {"name": "Potted plant", "kind": "place", "stack": 8, "desc": "A leafy friend for a corner."},
	"rug": {"name": "Rug", "kind": "place", "stack": 8, "desc": "Soft underfoot. Lies flat on a floor."},
	"bench": {"name": "Bench", "kind": "place", "stack": 4, "desc": "Somewhere to sit outside. E to sit."},
	"table": {"name": "Table", "kind": "place", "stack": 4, "desc": "A small wooden table."},
	# Post
	"letter": {"name": "Letter", "kind": "tool", "stack": 1, "desc": "LMB to read it."},
	"postcard": {"name": "Postcard", "kind": "tool", "stack": 1, "desc": "LMB to read it."},
}

const FISH := ["sardine", "bream", "mackerel", "snapper", "glowfin"]
const INEDIBLE := ["old_boot"]

const CROP_SEEDS := {"tomato": "seeds_tomato", "lettuce": "seeds_lettuce", "sunflower": "seeds_sunflower"}

static var _icons := {}


static func has(id: String) -> bool:
	return ITEMS.has(id)


static func def(id: String) -> Dictionary:
	return ITEMS.get(id, {"name": id.capitalize(), "kind": "object", "stack": 1, "desc": ""})


static func display_name(id: String) -> String:
	return def(id)["name"]


static func kind(id: String) -> String:
	return def(id)["kind"]


static func max_stack(id: String) -> int:
	return int(def(id)["stack"])


static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := ICON_DIR % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else load(ICON_DIR % "generic")
	return _icons[id]


## Icon for a real object from the house: game cases show their cover.
static func object_icon(node: Node) -> Texture2D:
	if node.get("kind") == "game":
		var cover: Texture2D = node.get("cover_texture")
		return cover if cover else icon("game_case")
	var key := String(node.name).to_snake_case()
	for known in ["jerrycan", "mug", "book", "notebook", "gamepad", "rubber_duck"]:
		if key.begins_with(known):
			return icon(known)
	if key.contains("remote"):
		return icon("remote")
	return icon("generic")


## A small model for the item: shown in your hand, on stall shelves, and for
## dropped stacks. Placeables use their real look, scaled down.
static func model(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"seeds_tomato", "seeds_lettuce", "seeds_sunflower":
			var colour: Color = {"seeds_tomato": Color(0.9, 0.26, 0.18), "seeds_lettuce": Color(0.37, 0.75, 0.29), "seeds_sunflower": Color(1.0, 0.79, 0.16)}[id]
			root.add_child(Build.box_mesh(Vector3(0.1, 0.13, 0.02), Build.material(Color(0.95, 0.9, 0.79), 0.8), Vector3(0, 0.065, 0)))
			root.add_child(Build.box_mesh(Vector3(0.06, 0.05, 0.021), Build.material(colour, 0.6), Vector3(0, 0.07, 0)))
		"sardine", "bream", "mackerel", "snapper", "glowfin":
			var colour: Color = {"sardine": Color(0.62, 0.7, 0.78), "bream": Color(0.88, 0.7, 0.28), "mackerel": Color(0.24, 0.5, 0.69),
				"snapper": Color(0.89, 0.34, 0.3), "glowfin": Color(0.25, 0.84, 0.84)}[id]
			var mat := Build.material(colour, 0.35, 0.3)
			if id == "glowfin":
				mat = Build.glow_material(colour, 1.5)
			var fish_body := Build.sphere_mesh(0.05, mat, Vector3(0, 0.04, 0))
			fish_body.scale = Vector3(0.7, 0.8, 2.0)
			root.add_child(fish_body)
			root.add_child(Build.box_mesh(Vector3(0.01, 0.07, 0.05), mat, Vector3(0, 0.04, 0.11)))
		"old_boot":
			var leather := Build.material(Color(0.42, 0.29, 0.2), 0.9)
			root.add_child(Build.box_mesh(Vector3(0.09, 0.16, 0.1), leather, Vector3(0, 0.08, 0.03)))
			root.add_child(Build.box_mesh(Vector3(0.09, 0.07, 0.2), leather, Vector3(0, 0.035, -0.04)))
		"fishing_rod":
			root.add_child(Build.box_mesh(Vector3(0.02, 0.02, 0.9), Build.material(Color(0.79, 0.54, 0.29), 0.6), Vector3(0, 0.02, -0.35), Vector3(0.5, 0, 0)))
			root.add_child(Build.cylinder_mesh(0.03, 0.04, Build.material(Color(0.75, 0.78, 0.84), 0.3, 0.8), Vector3(0, -0.05, 0.03)))
		"binoculars":
			var dark := Build.material(Color(0.22, 0.24, 0.29), 0.6)
			for x in [-0.045, 0.045]:
				root.add_child(Build.box_mesh(Vector3(0.06, 0.06, 0.13), dark, Vector3(x, 0.03, 0)))
		"letter", "postcard":
			var paper := Build.material(Color(1.0, 0.96, 0.86) if id == "letter" else Color(1.0, 0.98, 0.94), 0.9)
			root.add_child(Build.box_mesh(Vector3(0.16, 0.005, 0.11), paper, Vector3(0, 0.003, 0)))
			root.add_child(Build.box_mesh(Vector3(0.03, 0.006, 0.03), Build.material(Color(0.85, 0.29, 0.29), 0.5), Vector3(0, 0.004, 0) if id == "letter" else Vector3(0.05, 0.004, -0.03)))
		"tomato":
			root.add_child(Build.sphere_mesh(0.045, Build.material(Color(0.9, 0.22, 0.15), 0.35), Vector3(0, 0.045, 0)))
		"lettuce":
			root.add_child(Build.sphere_mesh(0.07, Build.material(Color(0.55, 0.85, 0.35), 0.8), Vector3(0, 0.06, 0)))
		"sunflower":
			root.add_child(Build.cylinder_mesh(0.08, 0.02, Build.material(Color(1.0, 0.78, 0.15), 0.7), Vector3(0, 0.08, 0)))
			root.add_child(Build.cylinder_mesh(0.035, 0.03, Build.material(Color(0.35, 0.2, 0.1), 0.9), Vector3(0, 0.08, 0)))
		"watering_can":
			var green := Build.material(Color(0.25, 0.6, 0.48), 0.4, 0.3)
			root.add_child(Build.cylinder_mesh(0.09, 0.2, green, Vector3(0, 0.1, 0)))
			root.add_child(Build.box_mesh(Vector3(0.03, 0.03, 0.22), green, Vector3(0, 0.14, 0.15), Vector3(0.7, 0, 0)))
			root.add_child(Build.box_mesh(Vector3(0.02, 0.12, 0.02), green, Vector3(0, 0.22, -0.05)))
		"repair_kit":
			root.add_child(Build.box_mesh(Vector3(0.28, 0.16, 0.12), Build.material(Color(0.83, 0.23, 0.23), 0.5), Vector3(0, 0.08, 0)))
			root.add_child(Build.box_mesh(Vector3(0.1, 0.03, 0.03), Build.material(Color(0.1, 0.1, 0.1), 0.5), Vector3(0, 0.18, 0)))
		"paraglider":
			root.add_child(Build.box_mesh(Vector3(0.22, 0.26, 0.12), Build.material(Color(1.0, 0.48, 0.24), 0.8), Vector3(0, 0.13, 0)))
			root.add_child(Build.box_mesh(Vector3(0.23, 0.05, 0.13), Build.material(Color(1.0, 0.83, 0.3), 0.8), Vector3(0, 0.18, 0)))
			root.add_child(Build.box_mesh(Vector3(0.18, 0.04, 0.02), Build.material(Color(0.23, 0.37, 0.85), 0.6), Vector3(0, 0.08, 0.065)))
		"lantern":
			root.add_child(Build.box_mesh(Vector3(0.12, 0.03, 0.12), Build.material(Color(0.2, 0.2, 0.22), 0.5), Vector3(0, 0.015, 0)))
			root.add_child(Build.cylinder_mesh(0.045, 0.14, Build.glow_material(Color(1.0, 0.82, 0.45), 2.5), Vector3(0, 0.1, 0)))
			root.add_child(Build.box_mesh(Vector3(0.12, 0.03, 0.12), Build.material(Color(0.2, 0.2, 0.22), 0.5), Vector3(0, 0.185, 0)))
		_:
			var real := Placeable.create(id)
			if real:
				# Just the look (no body, groups or scripts), scaled down.
				var preview := Node3D.new()
				preview.scale = Vector3.ONE * 0.18
				for child in real.get_children():
					real.remove_child(child)
					if child is CollisionShape3D or child is Light3D:
						child.free()
					else:
						preview.add_child(child)
				real.free()
				root.add_child(preview)
			else:
				root.add_child(Build.box_mesh(Vector3(0.12, 0.12, 0.12), Build.material(Color(0.6, 0.6, 0.65), 0.6), Vector3(0, 0.06, 0)))
	return root
