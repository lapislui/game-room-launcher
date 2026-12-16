class_name Placeable
extends StaticBody3D
## Something you put down from your inventory: a solar panel, a planter, a
## crate... Hold E to pick it back up. Subclasses build their look in
## build_look(), react to tools in use_tool(), and save extra state.

const SCRIPTS := {
	"solar_panel": "res://scripts/items/placeables/solar_panel.gd",
	"battery": "res://scripts/items/placeables/battery_bank.gd",
	"wind_turbine": "res://scripts/items/placeables/wind_turbine.gd",
	"solar_lamp": "res://scripts/items/placeables/solar_lamp.gd",
	"planter": "res://scripts/items/placeables/planter.gd",
	"rain_barrel": "res://scripts/items/placeables/rain_barrel.gd",
	"storage_crate": "res://scripts/items/placeables/storage_crate.gd",
}

var item_id := ""
## Finds a real object by its save reference while a save is being loaded
## (for crates holding pocketed objects). Set by SaveGame.
static var object_finder: Callable


static func script_for(id: String) -> Script:
	return load(SCRIPTS[id]) if SCRIPTS.has(id) else null


static func create(id: String) -> Placeable:
	var script := script_for(id)
	if script == null:
		return null
	var p: Placeable = script.new()
	p.item_id = id
	p.name = id.to_pascal_case()
	p.build_look()
	return p


static var _footprints := {}


static func footprint_of(id: String) -> Vector3:
	if not _footprints.has(id):
		var p := create(id)
		_footprints[id] = p.footprint() if p else Vector3(0.5, 0.5, 0.5)
		if p:
			p.free()
	return _footprints[id]


## Puts every mesh and light under `node` on a render layer (rooms are 1 and 2,
## outside is DayNight.OUTSIDE), so the right lights reach it.
static func apply_layer(node: Node, layer: int) -> void:
	for child in [node] + node.find_children("*", "", true, false):
		if child is VisualInstance3D and not child is Light3D:
			child.layers = layer
		elif child is Light3D:
			child.light_cull_mask = layer


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("placeable")


## Meshes and collision. The collision's bottom sits at y = 0.
func build_look() -> void:
	pass


## The box it takes up, for checking there's room to put it down.
func footprint() -> Vector3:
	return Vector3(0.6, 0.6, 0.6)


func info() -> String:
	return ItemDB.display_name(item_id)


func get_prompt() -> String:
	return "%s      [Hold E]  Pick up" % info()


## Does LMB with this tool do something here? (for the prompt)
func accepts_tool(_tool_id: String) -> bool:
	return false


## A tool used on this (LMB). Return true if it did something.
func use_tool(_tool_id: String, _player: Node) -> bool:
	return false


## Something that stops it being picked up (a crate with things in it).
func pick_up_blocker() -> String:
	return ""


func get_state() -> Dictionary:
	return {}


func set_state(_state: Dictionary) -> void:
	pass
