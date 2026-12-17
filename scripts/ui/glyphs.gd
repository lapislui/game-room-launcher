class_name Glyphs
extends RefCounted
## Button names in prompts. Prompts are written with keyboard keys ("[E]  Open",
## "[Hold E]  Pick up"); with a controller in hand they show its buttons
## instead: Xbox letters (also used for generic USB pads, which SDL maps to the
## same layout) or PlayStation shapes.

const KEYBOARD := "keyboard"
const XBOX := "xbox"
const PLAYSTATION := "playstation"
const GENERIC := "generic"

const PAD := {
	XBOX: {"E": "X", "Hold E": "Hold X", "LMB": "RT", "RMB": "LT", "Tab": "Y", "Z": "Y", "R": "D-pad right",
		"Q": "D-pad down", "G": "D-pad left", "F": "D-pad up", "M": "View", "Esc": "Menu", "C": "B", "Space": "A",
		"X": "-", "1-9": "LB/RB", "H": "R3", "B": "B"},
	PLAYSTATION: {"E": "Square", "Hold E": "Hold Square", "LMB": "R2", "RMB": "L2", "Tab": "Triangle", "Z": "Triangle",
		"R": "D-pad right", "Q": "D-pad down", "G": "D-pad left", "F": "D-pad up", "M": "Share", "Esc": "Options",
		"C": "Circle", "Space": "Cross", "X": "-", "1-9": "L1/R1", "H": "R3", "B": "Circle"},
}

const WALK_HINTS := {
	XBOX: "L stick move   R stick look   L3 sprint   A jump / glide   B crouch / crawl (sprinting: slide)   A at a ledge climb / vault   X use / pocket   hold X carry   LB RB select   Y backpack   RT use / throw   LT use held   D-pad: up light, down drop, left pocket, right rotate   R3 tidy up   View map   Menu",
	PLAYSTATION: "L stick move   R stick look   L3 sprint   Cross jump / glide   Circle crouch / crawl (sprinting: slide)   Cross at a ledge climb / vault   Square use / pocket   hold Square carry   L1 R1 select   Triangle backpack   R2 use / throw   L2 use held   D-pad: up light, down drop, left pocket, right rotate   R3 tidy up   Share map   Options menu",
}
const DRIVE_HINTS := {
	XBOX: "RT drive   LT brake / reverse   L stick steer   A handbrake   Y camera   LB lights   RB radio   X get out   View map   Menu",
	PLAYSTATION: "R2 drive   L2 brake / reverse   L stick steer   Cross handbrake   Triangle camera   L1 lights   R1 radio   Square get out   Share map   Options menu",
}

static var style := KEYBOARD


## The pad family from its name, as the OS reports it.
static func style_for(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word in ["playstation", "dualshock", "dualsense", "ps4", "ps5", "ps3", "sony", "wireless controller"]:
		if n.contains(word):
			return PLAYSTATION
	for word in ["xbox", "xinput", "x-box", "microsoft"]:
		if n.contains(word):
			return XBOX
	return GENERIC


static func is_pad() -> bool:
	return style != KEYBOARD


static func _table() -> Dictionary:
	return PAD[PLAYSTATION] if style == PLAYSTATION else PAD[XBOX]


## Swaps every [Key] in a prompt for the controller's button.
static func translate(text: String) -> String:
	if not is_pad() or text.is_empty():
		return text
	var table := _table()
	var out := ""
	var i := 0
	while i < text.length():
		var open := text.find("[", i)
		if open < 0:
			out += text.substr(i)
			break
		var close := text.find("]", open)
		if close < 0:
			out += text.substr(i)
			break
		var key := text.substr(open + 1, close - open - 1)
		out += text.substr(i, open - i) + "[" + str(table.get(key, key)) + "]"
		i = close + 1
	return out


static func walk_hint(keyboard_hint: String) -> String:
	if not is_pad():
		return keyboard_hint
	return WALK_HINTS[PLAYSTATION] if style == PLAYSTATION else WALK_HINTS[XBOX]


static func drive_hint(keyboard_hint: String) -> String:
	if not is_pad():
		return keyboard_hint
	return DRIVE_HINTS[PLAYSTATION] if style == PLAYSTATION else DRIVE_HINTS[XBOX]
