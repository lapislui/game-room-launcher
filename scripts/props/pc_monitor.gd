extends StaticBody3D
## The PC on the desk. Its monitor shows the library at a glance; E opens the
## library window (add a game, scan for games, cover art key).

signal library_requested

const SCREEN := Vector2(0.62, 0.36)
const PIXELS := Vector2i(620, 360)

var _count_label: Label
var _viewport: SubViewport


## Front (+Z) is the screen; origin is the desk surface. Call before adding to the tree.
func setup() -> void:
	name = "PCMonitor"
	var black := Materials.surface("metal", Color(0.16, 0.16, 0.18))
	Build.add_box(self, Vector3(SCREEN.x + 0.04, SCREEN.y + 0.04, 0.035), Vector3(0, 0.33, 0), black)
	Build.add_box(self, Vector3(0.05, 0.15, 0.04), Vector3(0, 0.08, -0.03), black, false)
	Build.add_box(self, Vector3(0.24, 0.015, 0.17), Vector3(0, 0.0075, -0.01), black, false)

	var viewport := SubViewport.new()
	viewport.size = PIXELS
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE  # a still screen
	_viewport = viewport
	add_child(viewport)
	var background := ColorRect.new()
	background.color = Color(0.05, 0.07, 0.13)
	background.size = Vector2(PIXELS)
	viewport.add_child(background)
	var box := VBoxContainer.new()
	box.size = Vector2(PIXELS)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	viewport.add_child(box)
	box.add_child(_label("GAME LIBRARY", 54, Color(0.4, 0.85, 1.0)))
	_count_label = _label("", 30, Color(0.85, 0.85, 0.9))
	box.add_child(_count_label)
	box.add_child(_label("[E] add games · scan · cover art", 24, Color(0.6, 0.6, 0.7)))

	var quad := QuadMesh.new()
	quad.size = SCREEN
	var screen_material := StandardMaterial3D.new()
	screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_material.albedo_texture = viewport.get_texture()
	quad.material = screen_material
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	screen.mesh = quad
	screen.position = Vector3(0, 0.33, 0.0185)
	add_child(screen)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 0.7, 1.0)
	glow.light_energy = 0.5
	glow.omni_range = 2.0
	glow.position = Vector3(0, 0.35, 0.4)
	add_child(glow)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _ready() -> void:
	add_to_group("interactable")


func set_game_count(count: int) -> void:
	_count_label.text = "%d game%s in the room" % [count, "" if count == 1 else "s"]
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_prompt() -> String:
	return "[E]  Open the game library (add, scan, cover art)"


func use(_player: Node) -> void:
	Sfx.play_at(self, "click")
	library_requested.emit()
