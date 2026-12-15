extends Pickable
## A green jerrycan (Poly Haven's metal_jerrycan_green, CC0) in the garage.
## Carry it to the car and RMB to pour its 10 litres in; RMB at a fuel pump
## fills it up again.

const LITRES := 10.0

var litres := LITRES


func _init() -> void:
	name = "Jerrycan"
	display_name = "jerrycan"
	mass = 3.0
	add_child(Materials.model("metal_jerrycan_green"))
	add_child(Build.box_shape(Vector3(0.35, 0.52, 0.17), Vector3(0, 0.22, 0)))
	hold_offset = Vector3(0.0, -0.45, -0.9)


func get_prompt() -> String:
	return "[E]  Pick up the jerrycan (%s)" % ("full" if litres > 0.0 else "empty")


func get_held_prompt() -> String:
	var target: Node = holder.focused if holder else null
	if target is Car:
		return "[RMB]  Pour fuel in" if litres > 0.0 else "The jerrycan is empty"
	if target and target.is_in_group("fuel_pump"):
		return "[RMB]  Fill the jerrycan" if litres < LITRES else "The jerrycan is full"
	return "Jerrycan: %s" % ("full" if litres > 0.0 else "empty")


func use_held(player: Node) -> void:
	var target: Node = player.focused
	if target is Car and litres > 0.0:
		litres -= target.add_fuel(litres)
		Sfx.play_at(self, "drawer", -4.0, 0.7)
	elif target and target.is_in_group("fuel_pump") and litres < LITRES:
		litres = LITRES
		Sfx.play_at(self, "chime", -6.0)
