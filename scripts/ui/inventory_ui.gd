class_name InventoryUI
extends Control
## The hotbar along the bottom of the screen, and the backpack window (Tab):
## your 18 backpack slots and 9 hotbar slots, plus a crate's or the car boot's
## slots when you opened one. Drag items between slots; drag one out of the
## window to drop it; Shift+click moves it straight across.

const SLOT := 60
const GAP := 6

var player: Node
var _hotbar: Array[Panel] = []
var _window: PanelContainer
var _title: Label
var _container_box: VBoxContainer
var _container_grid: GridContainer
var _backpack_grid: GridContainer
var _window_hotbar_grid: GridContainer
var _info: Label
var _container: Inventory
var _views: Array[Panel] = []  # every slot view currently in the window
var _backdrop: ColorRect
var _cursor := 0  # controller: the highlighted slot in _views
var _picked: Panel = null  # controller: the slot picked up with A, to put down on another


func _init() -> void:
	name = "InventoryUI"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(owner_player: Node) -> void:
	player = owner_player
	var bar := HBoxContainer.new()
	bar.name = "Hotbar"
	bar.add_theme_constant_override("separation", GAP)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	var width := 9 * SLOT + 8 * GAP
	bar.offset_left = -width / 2.0
	bar.offset_right = width / 2.0
	bar.offset_top = -SLOT - 14
	bar.offset_bottom = -14
	add_child(bar)
	for i in 9:
		var view := _make_slot(player.inventory, i, false)
		bar.add_child(view)
		_hotbar.append(view)
	_build_window()
	player.inventory.changed.connect(refresh)
	player.hotbar_changed.connect(refresh)
	refresh()


func is_open() -> bool:
	return _window.visible


func open(container: Inventory, title: String) -> void:
	if _container and _container.changed.is_connected(refresh):
		_container.changed.disconnect(refresh)
	_container = container
	_container_box.visible = container != null
	_title.text = title
	for child in _container_grid.get_children():
		child.free()
	_views.clear()
	if container:
		container.changed.connect(refresh)
		_container_grid.columns = 6 if container.size() <= 12 else 9
		for i in container.size():
			var view := _make_slot(container, i, true)
			_container_grid.add_child(view)
			_views.append(view)
	for child in _backpack_grid.get_children() + _window_hotbar_grid.get_children():
		_views.append(child)
	_cursor = 0
	_picked = null
	_window.visible = true
	_backdrop.visible = true
	player.input_locked = true
	player.release_held_into_pocket()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_info.text = _help_text()
	refresh()


func close() -> void:
	if not _window.visible:
		return
	_window.visible = false
	_backdrop.visible = false
	if _container and _container.changed.is_connected(refresh):
		_container.changed.disconnect(refresh)
	_container = null
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _help_text() -> String:
	if Glyphs.style == Glyphs.PLAYSTATION:
		return "D-pad move.  Cross pick up / put down.  Square move across.  L2 drop.  Circle back."
	if Glyphs.is_pad():
		return "D-pad move.  A pick up / put down.  X move across.  LT drop.  B back."
	return "Drag to move.  Shift+click to move across.  Drag out of the window to drop."


func _input(event: InputEvent) -> void:
	if not _window.visible:
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if _pad_input(event):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("menu") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


## The backpack window with a controller: a highlighted slot moved with the
## d-pad or stick, A to pick a slot up and A again to put it down.
func _pad_input(event: InputEvent) -> bool:
	for dir: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(dir[0]):
			move_cursor(dir[1])
			return true
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		pad_accept()
	elif event.is_action_pressed("interact"):
		var view := _views[_cursor]
		_shift_move(view)
	elif event.is_action_pressed("use_held"):
		var view := _views[_cursor]
		_drop_in_world({"inventory": view.get_meta("inventory"), "index": view.get_meta("index")})
	elif event.is_action_pressed("crouch_toggle") or event.is_action_pressed("ui_cancel"):
		if _picked:
			_picked = null
			refresh()
		else:
			close()
	elif event.is_action_pressed("inventory") or event.is_action_pressed("menu"):
		close()
	else:
		return false
	return true


func move_cursor(direction: Vector2) -> void:
	if _views.is_empty():
		return
	var here := _views[_cursor].get_global_rect().get_center()
	var best := -1
	var best_score := INF
	for i in _views.size():
		var offset := _views[i].get_global_rect().get_center() - here
		var along := offset.dot(direction)
		if along < 4.0:
			continue
		var score := along + absf(offset.dot(Vector2(direction.y, direction.x))) * 3.0
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		_cursor = best
		_describe(_views[_cursor])
		refresh()


func pad_accept() -> void:
	var view := _views[_cursor]
	if _picked == null:
		if not (view.get_meta("inventory") as Inventory).is_empty_slot(view.get_meta("index")):
			_picked = view
	else:
		Inventory.move(_picked.get_meta("inventory"), _picked.get_meta("index"), view.get_meta("inventory"), view.get_meta("index"))
		_picked = null
	refresh()


func cursor_view() -> Panel:
	return _views[_cursor] if _cursor < _views.size() else null


func refresh() -> void:
	for view in _hotbar:
		_show_slot(view)
	if _window.visible:
		for view in _views:
			_show_slot(view)


# ---------------------------------------------------------------- building

func _build_window() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0, 0, 0, 0.35)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	# Dropping something on the backdrop (outside the window) drops it in the world.
	_backdrop.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("inventory"),
		func(_at: Vector2, data: Variant) -> void: _drop_in_world(data))
	add_child(_backdrop)

	_window = PanelContainer.new()
	_window.name = "Backpack"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.12, 0.94)
	style.border_color = Color(0.55, 0.35, 0.95, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(18)
	_window.add_theme_stylebox_override("panel", style)
	_window.set_anchors_preset(Control.PRESET_CENTER)
	_window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_window.grow_vertical = Control.GROW_DIRECTION_BOTH
	_window.visible = false
	add_child(_window)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_window.add_child(box)

	_container_box = VBoxContainer.new()
	box.add_child(_container_box)
	_title = _heading("")
	_container_box.add_child(_title)
	_container_grid = GridContainer.new()
	_container_grid.add_theme_constant_override("h_separation", GAP)
	_container_grid.add_theme_constant_override("v_separation", GAP)
	_container_box.add_child(_container_grid)

	box.add_child(_heading("Backpack"))
	_backpack_grid = _grid(9)
	box.add_child(_backpack_grid)
	for i in 18:
		_backpack_grid.add_child(_make_slot(player.inventory, 9 + i, true))
	box.add_child(_heading("Hotbar  (1-9 to select)"))
	_window_hotbar_grid = _grid(9)
	box.add_child(_window_hotbar_grid)
	for i in 9:
		_window_hotbar_grid.add_child(_make_slot(player.inventory, i, true))

	_info = Label.new()
	_info.custom_minimum_size = Vector2(9 * SLOT + 8 * GAP, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.modulate = Color(1, 1, 1, 0.8)
	box.add_child(_info)


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	return label


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	return grid


func _make_slot(inv: Inventory, index: int, interactive: bool) -> Panel:
	var view := Panel.new()
	view.custom_minimum_size = Vector2(SLOT, SLOT)
	view.set_meta("inventory", inv)
	view.set_meta("index", index)
	view.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 6
	icon.offset_top = 6
	icon.offset_right = -6
	icon.offset_bottom = -6
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(icon)

	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.color = Color(0.3, 0.65, 1.0)
	bar.position = Vector2(6, SLOT - 8)
	bar.size = Vector2(SLOT - 12, 3)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(bar)

	var count := Label.new()
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count.set_anchors_preset(Control.PRESET_FULL_RECT)
	count.offset_right = -5
	count.offset_bottom = -1
	count.add_theme_font_size_override("font_size", 16)
	count.add_theme_constant_override("outline_size", 5)
	count.add_theme_color_override("font_outline_color", Color.BLACK)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(count)

	if not interactive:
		var key := Label.new()
		key.text = str(index + 1)
		key.position = Vector2(5, 1)
		key.add_theme_font_size_override("font_size", 12)
		key.modulate = Color(1, 1, 1, 0.6)
		view.add_child(key)
	else:
		view.set_drag_forwarding(
			func(_at: Vector2) -> Variant: return _start_drag(view),
			func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("inventory"),
			func(_at: Vector2, data: Variant) -> void: _drop_on(view, data))
		view.gui_input.connect(func(event: InputEvent) -> void: _slot_input(view, event))
		view.mouse_entered.connect(func() -> void: _describe(view))
	return view


# ---------------------------------------------------------------- showing

func _show_slot(view: Panel) -> void:
	var inv: Inventory = view.get_meta("inventory")
	var index: int = view.get_meta("index")
	var s: Variant = inv.get_slot(index)
	var icon: TextureRect = view.get_node("Icon")
	var count: Label = view.get_node("Count")
	var bar: ColorRect = view.get_node("Bar")
	var is_selected: bool = inv == player.inventory and index == player.selected and not view.mouse_filter == Control.MOUSE_FILTER_STOP
	var in_window := view.mouse_filter == Control.MOUSE_FILTER_STOP and _window.visible
	var is_cursor := in_window and Glyphs.is_pad() and _cursor < _views.size() and _views[_cursor] == view
	var is_picked := in_window and _picked == view
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.16, 0.78)
	style.border_color = Color(0.95, 0.8, 0.35) if is_selected else Color(0.45, 0.35, 0.7, 0.8)
	if is_picked:
		style.border_color = Color(1.0, 0.55, 0.2)
		style.bg_color = Color(0.3, 0.18, 0.1, 0.85)
	elif is_cursor:
		style.border_color = Color(0.3, 0.95, 1.0)
	style.set_border_width_all(3 if is_selected or is_cursor or is_picked else 1)
	style.set_corner_radius_all(6)
	view.add_theme_stylebox_override("panel", style)
	bar.visible = false
	if s == null:
		icon.texture = null
		count.text = ""
		return
	if s["id"] == "object":
		icon.texture = ItemDB.object_icon(s["node"])
		count.text = ""
		return
	icon.texture = ItemDB.icon(s["id"])
	count.text = str(s["count"]) if int(s["count"]) > 1 else ""
	if s["id"] == "watering_can":
		var water := float(s.get("data", {}).get("water", 0.0))
		bar.visible = true
		bar.size.x = (SLOT - 12) * water / WateringCan.CAPACITY


func _describe(view: Panel) -> void:
	var s: Variant = (view.get_meta("inventory") as Inventory).get_slot(view.get_meta("index"))
	if s == null:
		return
	if s["id"] == "object":
		_info.text = str(s["node"].display_name).capitalize()
	else:
		_info.text = "%s: %s" % [ItemDB.display_name(s["id"]), ItemDB.def(s["id"])["desc"]]


# ---------------------------------------------------------------- moving things

func _start_drag(view: Panel) -> Variant:
	var inv: Inventory = view.get_meta("inventory")
	var index: int = view.get_meta("index")
	if inv.is_empty_slot(index):
		return null
	var preview := TextureRect.new()
	preview.texture = (view.get_node("Icon") as TextureRect).texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(SLOT - 12, SLOT - 12)
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return {"inventory": inv, "index": index}


func _drop_on(view: Panel, data: Dictionary) -> void:
	Inventory.move(data["inventory"], data["index"], view.get_meta("inventory"), view.get_meta("index"))


func _drop_in_world(data: Dictionary) -> void:
	var inv: Inventory = data["inventory"]
	player.drop_from(inv, data["index"])


func _slot_input(view: Panel, event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not click.shift_pressed:
		return
	_shift_move(view)


func _shift_move(view: Panel) -> void:
	var inv: Inventory = view.get_meta("inventory")
	var index: int = view.get_meta("index")
	var target: Inventory
	if inv == player.inventory:
		target = _container
	else:
		target = player.inventory
	if target == null:  # no crate open: swap between backpack and hotbar
		_quick_move_within(index)
		return
	quick_move(inv, index, target)


## Moves a slot into another inventory: onto matching stacks, then a free slot.
static func quick_move(from: Inventory, index: int, to: Inventory) -> void:
	var s: Variant = from.get_slot(index)
	if s == null:
		return
	if s["id"] == "object":
		for i in to.size():
			if to.is_empty_slot(i):
				Inventory.move(from, index, to, i)
				return
		return
	var left := to.add(s["id"], s["count"], s.get("data", {}))
	if left == 0:
		from.set_slot(index, null)
	else:
		s["count"] = left
		from.changed.emit()


func _quick_move_within(index: int) -> void:
	var inv: Inventory = player.inventory
	var lo := 9 if index < 9 else 0
	var hi := inv.size() if index < 9 else 9
	for i in range(lo, hi):
		if inv.is_empty_slot(i):
			Inventory.move(inv, index, inv, i)
			return
