class_name BuildBar
extends PanelContainer
## The strip along the bottom in build mode (it takes the hotbar's place):
## Place / Build tabs, the material, and what you can put down with what it
## costs or how many you have.

const CELL := 74

var build: BuildMode
var _header: Label
var _row: HBoxContainer


func setup(mode: BuildMode) -> void:
	name = "BuildBar"
	build = mode
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.12, 0.9)
	style.border_color = Color(0.95, 0.6, 0.25, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -10
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_header = Label.new()
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.add_theme_font_size_override("font_size", 15)
	box.add_child(_header)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)
	visible = false
	build.changed.connect(refresh)
	build.player.inventory.changed.connect(refresh)


func refresh() -> void:
	visible = build.active
	if not visible:
		return
	var tabs := "[ PLACE ]   build" if build.tab == "place" else "place   [ BUILD ]"
	var material_text := "   [F] Material: %s" % build.material_kind.capitalize() if build.tab == "build" else ""
	_header.text = Glyphs.translate("BUILD MODE    %s   [Tab] Switch%s   [R] Rotate   [B] Done" % [tabs, material_text])
	for child in _row.get_children():
		child.free()
	var list := build.entries()
	if list.is_empty():
		var empty := Label.new()
		empty.text = "Nothing to place in your backpack. The stalls in town have plenty, or press Tab to build."
		empty.modulate = Color(1, 1, 1, 0.7)
		_row.add_child(empty)
		return
	for k in list.size():
		_row.add_child(_cell(list[k], k, k == build.index))


func _cell(id: String, k: int, chosen: bool) -> Control:
	var cell := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.2, 0.85) if build.can_afford(id) else Color(0.25, 0.08, 0.1, 0.85)
	style.border_color = Color(1.0, 0.75, 0.3) if chosen else Color(0.45, 0.35, 0.7, 0.7)
	style.set_border_width_all(3 if chosen else 1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4)
	cell.add_theme_stylebox_override("panel", style)
	cell.custom_minimum_size = Vector2(CELL, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	cell.add_child(box)
	var key := Label.new()
	key.text = str(k + 1) if k < 9 else ""
	key.add_theme_font_size_override("font_size", 11)
	key.modulate = Color(1, 1, 1, 0.55)
	box.add_child(key)
	var icon := TextureRect.new()
	icon.texture = BuildMode.icon_of(id)
	icon.custom_minimum_size = Vector2(CELL - 16, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	var label := Label.new()
	label.text = BuildMode.name_of(id).split(" (")[0]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	label.clip_text = true
	label.custom_minimum_size = Vector2(CELL - 10, 0)
	box.add_child(label)
	var cost := Label.new()
	cost.text = build.cost_text(id).replace("planks", "pl").replace("stone blocks", "st").replace("glass panes", "gl")
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 10)
	cost.modulate = Color(1.0, 0.85, 0.55) if build.can_afford(id) else Color(1.0, 0.5, 0.45)
	box.add_child(cost)
	return cell
