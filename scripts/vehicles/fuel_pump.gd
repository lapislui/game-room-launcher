extends StaticBody3D
## A pump at the fuel station. Park the car next to it and press E to fill up
## (free for now: money comes with the unlocks phase). Holding the jerrycan,
## RMB on the pump refills that instead.

const REACH := 7.0  # how close the car must be
const FILL_RATE := 8.0  # litres per second

var filling := false
var _car: Car


func _init() -> void:
	name = "FuelPump"
	var body := Materials.surface("metal", Color(0.85, 0.85, 0.88))
	var dark := Build.material(Color(0.05, 0.05, 0.06), 0.4)
	add_child(Build.box_mesh(Vector3(0.7, 1.6, 0.45), body, Vector3(0, 0.8, 0)))
	add_child(Build.box_mesh(Vector3(0.75, 0.25, 0.5), Build.material(Color(0.85, 0.15, 0.2), 0.5), Vector3(0, 1.72, 0)))
	add_child(Build.box_mesh(Vector3(0.42, 0.3, 0.02), Build.glow_material(Color(0.2, 1.0, 0.5), 1.2), Vector3(0, 1.2, 0.235)))
	add_child(Build.box_mesh(Vector3(0.08, 0.3, 0.12), dark, Vector3(0.39, 0.9, 0.05)))  # nozzle
	add_child(Build.box_shape(Vector3(0.75, 1.85, 0.5), Vector3(0, 0.92, 0)))


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("fuel_pump")


func nearby_car() -> Car:
	for node in get_tree().get_nodes_in_group("car"):
		if node is Car and node.global_position.distance_to(global_position) < REACH:
			return node
	return null


func get_prompt() -> String:
	var car := nearby_car()
	if filling:
		return "Filling up... %d%%" % roundi(_car.fuel_share() * 100.0)
	if car == null:
		return "Fuel pump: park the car here to fill up"
	if car.fuel_share() > 0.99:
		return "The tank is full"
	return "[E]  Fill up the car (%d%%)" % roundi(car.fuel_share() * 100.0)


func use(_player: Node) -> void:
	var car := nearby_car()
	if car == null or filling or car.fuel_share() > 0.99:
		return
	_car = car
	filling = true
	Sfx.play_at(self, "click")


func _physics_process(delta: float) -> void:
	if not filling:
		return
	if not is_instance_valid(_car) or _car.global_position.distance_to(global_position) > REACH + 2.0 or _car.driver != null:
		filling = false  # drove off with the nozzle in
		return
	if _car.add_fuel(FILL_RATE * delta) <= 0.0:
		filling = false
		Sfx.play_at(self, "chime")
