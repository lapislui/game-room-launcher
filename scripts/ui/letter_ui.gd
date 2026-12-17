class_name LetterUI
extends PanelUI
## Reading a letter or postcard (LMB with it in your hand).

var _title: Label
var _text: Label


func setup(owner_player: Node) -> void:
	name = "LetterView"
	player = owner_player
	close_actions = ["menu", "interact", "throw"]
	_title = heading("")
	box.add_child(_title)
	_text = Label.new()
	_text.custom_minimum_size = Vector2(480, 0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 18)
	box.add_child(_text)
	var hint := Label.new()
	hint.text = Glyphs.translate("[E]  Put it away")
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)


func show_letter(data: Dictionary) -> void:
	_title.text = str(data.get("title", "A note"))
	_text.text = str(data.get("text", "(It's blank.)"))
	open_window()
