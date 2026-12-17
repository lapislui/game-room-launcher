extends Placeable
## A planter box. LMB with seeds to sow, LMB with the watering can to water.
## A crop grows while it has water (each watering lasts WATER_HOURS game
## hours) and is ripe after GROW_HOURS hours of growing. E harvests it.

const GROW_HOURS := 8.0
const WATER_HOURS := 6.0
const HARVEST := {"tomato": 3, "lettuce": 1, "sunflower": 1}

var crop := ""
var growth := 0.0  # 0..1
var water_hours := 0.0
var _plant: Node3D
var _soil: StandardMaterial3D
var _shown_stage := -1


func build_look() -> void:
	var wood := Materials.surface("fence_wood")
	add_child(Build.box_mesh(Vector3(1.0, 0.35, 0.6), wood, Vector3(0, 0.175, 0)))
	_soil = Build.material(Color(0.32, 0.22, 0.14), 1.0)
	add_child(Build.box_mesh(Vector3(0.92, 0.02, 0.52), _soil, Vector3(0, 0.34, 0)))
	_plant = Node3D.new()
	_plant.position = Vector3(0, 0.35, 0)
	add_child(_plant)
	add_child(Build.box_shape(Vector3(1.0, 0.36, 0.6), Vector3(0, 0.18, 0)))
	_show()


func footprint() -> Vector3:
	return Vector3(1.0, 0.4, 0.6)


func is_ripe() -> bool:
	return not crop.is_empty() and growth >= 1.0


func info() -> String:
	if crop.is_empty():
		return "Planter: empty (LMB with seeds to sow)"
	if is_ripe():
		return "Planter: %s, ripe!      [E]  Harvest" % ItemDB.display_name(crop).to_lower()
	var thirst := "needs water" if water_hours <= 0.0 else "watered"
	return "Planter: %s, %d%% grown, %s" % [ItemDB.display_name(crop).to_lower(), roundi(growth * 100.0), thirst]


## Called by ItemSystems as game time passes.
func grow(hours: float) -> void:
	if crop.is_empty() or growth >= 1.0:
		return
	if water_hours > 0.0:
		var growing := minf(hours, water_hours)
		water_hours -= hours
		growth = minf(1.0, growth + growing / GROW_HOURS)
	water_hours = maxf(0.0, water_hours)
	_soil.albedo_color = Color(0.22, 0.15, 0.1) if water_hours > 0.0 else Color(0.32, 0.22, 0.14)
	_show()


func accepts_tool(tool_id: String) -> bool:
	return tool_id == "watering_can" or (crop.is_empty() and ItemDB.def(tool_id).has("crop"))


func use_tool(tool_id: String, player: Node) -> bool:
	var seed_crop: String = ItemDB.def(tool_id).get("crop", "")
	if not seed_crop.is_empty():
		if not crop.is_empty():
			player.toast("Something's already growing here.")
			return true
		crop = seed_crop
		growth = 0.0
		player.consume_selected(1)
		Sfx.play_at(self, "pickup", -6.0, 0.8)
		_show()
		return true
	if tool_id == "watering_can":
		var data: Dictionary = player.selected_data()
		if float(data.get("water", 0.0)) < WateringCan.PER_POUR:
			player.toast("The watering can is empty. Fill it at a rain barrel or the garden tap.")
			return true
		data["water"] = float(data["water"]) - WateringCan.PER_POUR
		water_hours = WATER_HOURS
		_soil.albedo_color = Color(0.22, 0.15, 0.1)
		Sfx.play_at(self, "drawer", -8.0, 0.5)
		return true
	return false


func use(player: Node) -> void:
	if not is_ripe():
		return
	var produce: int = HARVEST.get(crop, 1)
	var left: int = player.give(crop, produce)
	player.did("harvest:" + crop)
	player.give(ItemDB.CROP_SEEDS[crop], 2)
	if left < produce:
		player.toast("Harvested %d %s." % [produce - left, ItemDB.display_name(crop).to_lower()])
	crop = ""
	growth = 0.0
	Sfx.play_at(self, "pickup")
	_show()


func pick_up_blocker() -> String:
	return "" if crop.is_empty() else "Harvest or wait for the %s first." % ItemDB.display_name(crop).to_lower()


func get_state() -> Dictionary:
	return {"crop": crop, "growth": growth, "water_hours": water_hours}


func set_state(state: Dictionary) -> void:
	crop = str(state.get("crop", ""))
	if not ItemDB.CROP_SEEDS.has(crop):
		crop = ""
	growth = clampf(float(state.get("growth", 0.0)), 0.0, 1.0)
	water_hours = maxf(0.0, float(state.get("water_hours", 0.0)))
	_show()


## The plant: a sprout, then leaves, then the crop itself.
func _show() -> void:
	var stage := -1 if crop.is_empty() else mini(3, int(growth * 3.0 + 0.0001))
	if stage == _shown_stage and stage != 3:
		return
	_shown_stage = stage
	for child in _plant.get_children():
		child.queue_free()
	if stage < 0:
		return
	var green := Build.material(Color(0.3, 0.65, 0.25), 0.8)
	var size := 0.3 + 0.7 * growth
	for x in [-0.28, 0.0, 0.28]:
		var spot := Node3D.new()
		spot.position = Vector3(x, 0, 0)
		_plant.add_child(spot)
		match crop:
			"sunflower":
				spot.add_child(Build.cylinder_mesh(0.015, 0.9 * size, green, Vector3(0, 0.45 * size, 0)))
				if stage >= 1:
					spot.add_child(Build.box_mesh(Vector3(0.16, 0.01, 0.08) * size, green, Vector3(0.05, 0.4 * size, 0), Vector3(0, 0, 0.4)))
				if stage == 3:
					var head := Node3D.new()
					head.position = Vector3(0, 0.92 * size, 0.03)
					head.rotation.x = PI / 2.0 - 0.3
					head.add_child(Build.cylinder_mesh(0.1, 0.02, Build.material(Color(1.0, 0.78, 0.15), 0.7)))
					head.add_child(Build.cylinder_mesh(0.045, 0.03, Build.material(Color(0.35, 0.2, 0.1), 0.9)))
					spot.add_child(head)
			"lettuce":
				spot.add_child(Build.sphere_mesh(0.05 + 0.08 * size, Build.material(Color(0.5, 0.82, 0.32), 0.8), Vector3(0, 0.03 + 0.05 * size, 0)))
			_:
				spot.add_child(Build.cylinder_mesh(0.012, 0.45 * size, green, Vector3(0, 0.225 * size, 0)))
				spot.add_child(Build.sphere_mesh(0.06 * size + 0.02, green, Vector3(0, 0.4 * size, 0)))
				if stage == 3:
					for k in 3:
						var a := k * TAU / 3.0
						spot.add_child(Build.sphere_mesh(0.035, Build.material(Color(0.9, 0.2, 0.15), 0.35), Vector3(cos(a) * 0.06, 0.3, sin(a) * 0.06)))
