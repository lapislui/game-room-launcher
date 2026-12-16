extends Placeable
## Stores power for garden lamps. A strip of LEDs shows how full it is.

const CAPACITY := 100.0
const REACH := 12.0  # panels, turbines and lamps within this connect to it

var charge := 0.0
var _leds: Array[StandardMaterial3D] = []


func build_look() -> void:
	add_child(Build.box_mesh(Vector3(0.5, 0.7, 0.35), Build.material(Color(0.18, 0.19, 0.22), 0.5), Vector3(0, 0.35, 0)))
	add_child(Build.box_mesh(Vector3(0.52, 0.06, 0.37), Materials.surface("metal", Color(0.6, 0.6, 0.65)), Vector3(0, 0.71, 0)))
	for k in 4:
		var led := Build.glow_material(Color(0.2, 1.0, 0.45), 0.0)
		_leds.append(led)
		add_child(Build.box_mesh(Vector3(0.08, 0.05, 0.01), led, Vector3(-0.15 + k * 0.1, 0.55, 0.18)))
	add_child(Build.box_shape(Vector3(0.5, 0.74, 0.35), Vector3(0, 0.37, 0)))
	_show_charge()


func footprint() -> Vector3:
	return Vector3(0.5, 0.74, 0.35)


func info() -> String:
	return "Battery bank: %d%%" % roundi(charge / CAPACITY * 100.0)


func add_charge(amount: float) -> void:
	charge = clampf(charge + amount, 0.0, CAPACITY)
	_show_charge()


func _show_charge() -> void:
	for k in _leds.size():
		_leds[k].emission_energy_multiplier = 2.5 if charge / CAPACITY > k / 4.0 + 0.01 else 0.0


func get_state() -> Dictionary:
	return {"charge": charge}


func set_state(state: Dictionary) -> void:
	charge = clampf(float(state.get("charge", 0.0)), 0.0, CAPACITY)
	_show_charge()
