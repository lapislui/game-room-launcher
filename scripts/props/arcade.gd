extends StaticBody3D
## A retro arcade cabinet. It doesn't run anything itself: E on it picks a
## random game from your library and launches that.

signal random_game_requested

var _prompt_text: Label3D


## Front (+Z) faces the player. Call before adding to the tree.
func setup(accent: Color) -> void:
	name = "Arcade"
	var body := Materials.surface("black_wood")
	var side := Materials.surface("shelf_wood", accent.lightened(0.2))
	Build.add_box(self, Vector3(0.7, 1.8, 0.75), Vector3(0, 0.9, 0), body)
	for x in [-0.36, 0.36]:
		Build.add_box(self, Vector3(0.02, 1.82, 0.77), Vector3(x, 0.91, 0), side, false)
	# Screen, tilted back.
	var screen := Build.box_mesh(Vector3(0.56, 0.44, 0.02), Build.glow_material(Color(0.05, 0.1, 0.25), 1.0), Vector3(0, 1.28, 0.3))
	screen.rotation.x = -0.25
	add_child(screen)
	_prompt_text = Label3D.new()
	_prompt_text.text = "PRESS E\nRANDOM GAME"
	_prompt_text.font_size = 40
	_prompt_text.pixel_size = 0.002
	_prompt_text.modulate = Color(1.0, 0.9, 0.3)
	_prompt_text.outline_size = 6
	_prompt_text.position = Vector3(0, 1.28, 0.315)
	_prompt_text.rotation.x = -0.25
	add_child(_prompt_text)
	# Control panel with a joystick and buttons.
	var panel := Build.box_mesh(Vector3(0.66, 0.05, 0.3), Build.material(Color(0.12, 0.12, 0.14), 0.5), Vector3(0, 0.98, 0.42))
	panel.rotation.x = 0.35
	add_child(panel)
	add_child(Build.cylinder_mesh(0.012, 0.1, Build.material(Color(0.1, 0.1, 0.1)), Vector3(-0.17, 1.05, 0.44)))
	add_child(Build.box_mesh(Vector3(0.045, 0.045, 0.045), Build.material(Color(0.9, 0.1, 0.1), 0.3), Vector3(-0.17, 1.11, 0.44)))
	for i in 3:
		var button_color := [Color(0.9, 0.2, 0.2), Color(0.2, 0.6, 1.0), Color(1.0, 0.85, 0.2)][i] as Color
		add_child(Build.cylinder_mesh(0.022, 0.02, Build.glow_material(button_color, 0.8), Vector3(0.04 + i * 0.075, 1.02, 0.43)))
	# Glowing marquee on top.
	Build.add_box(self, Vector3(0.66, 0.22, 0.12), Vector3(0, 1.72, 0.3), Build.glow_material(accent, 2.0), false)
	var marquee := Label3D.new()
	marquee.text = "ARCADE"
	marquee.font_size = 64
	marquee.pixel_size = 0.0025
	marquee.outline_size = 10
	marquee.position = Vector3(0, 1.72, 0.362)
	add_child(marquee)


func _ready() -> void:
	add_to_group("interactable")


func _process(_delta: float) -> void:
	_prompt_text.visible = int(Time.get_ticks_msec() / 600.0) % 2 == 0  # blinking "insert coin" style


func get_prompt() -> String:
	return "[E]  Play a random game"


func use(_player: Node) -> void:
	Sfx.play_at(self, "chime")
	random_game_requested.emit()
