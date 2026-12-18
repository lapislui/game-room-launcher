class_name Tray
extends Node
## The Game Room icon in the Windows notification area (system tray), with a
## menu: open the game, the planner, what's next, snooze or dismiss a ringing
## alarm, notifications and start-with-Windows switches, and Quit.
## Built on Godot's StatusIndicator (Windows and macOS). Where that isn't
## available (Linux, headless tests) the menu still exists, it just isn't shown.

const OPEN := 0
const PLANNER := 1
const NEXT := 2
const SNOOZE := 3
const DISMISS := 4
const NOTIFICATIONS := 5
const AUTOSTART := 6
const QUIT := 7

var main: Node
var indicator: StatusIndicator
var menu: PopupMenu
var _refresh := 0.0


func _init(owner_main: Node) -> void:
	name = "Tray"
	main = owner_main
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	menu = PopupMenu.new()
	menu.name = "TrayMenu"
	menu.add_item("Open Game Room", OPEN)
	menu.add_item("Planner", PLANNER)
	menu.add_separator()
	menu.add_item("Next: nothing timed today", NEXT)
	menu.set_item_disabled(menu.get_item_index(NEXT), true)
	menu.add_item("Snooze alarm 5 min", SNOOZE)
	menu.add_item("Dismiss alarm", DISMISS)
	menu.add_separator()
	menu.add_check_item("Windows notifications", NOTIFICATIONS)
	menu.add_check_item("Start with Windows", AUTOSTART)
	menu.add_separator()
	menu.add_item("Quit", QUIT)
	menu.id_pressed.connect(handle)
	add_child(menu)
	if DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		indicator = StatusIndicator.new()
		indicator.icon = load("res://assets/icons/tray.png")
		indicator.tooltip = "Game Room"
		add_child(indicator)
		indicator.menu = indicator.get_path_to(menu)
	refresh()


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 3.0
		refresh()


## Brings the menu and tooltip up to date.
func refresh() -> void:
	if menu == null or main.settings == null or main.planner == null:
		return
	var next: Dictionary = main.planner.next_up()
	var next_text := "Next: " + (Planner.describe(next) if not next.is_empty() else "nothing timed today")
	menu.set_item_text(menu.get_item_index(NEXT), next_text)
	var ringing: bool = main.is_alarm_ringing()
	menu.set_item_disabled(menu.get_item_index(SNOOZE), not ringing)
	menu.set_item_disabled(menu.get_item_index(DISMISS), not ringing)
	menu.set_item_checked(menu.get_item_index(NOTIFICATIONS), main.settings.notifications)
	menu.set_item_checked(menu.get_item_index(AUTOSTART), main.settings.start_with_windows)
	if indicator:
		indicator.tooltip = "Game Room\n" + next_text


func handle(id: int) -> void:
	match id:
		OPEN:
			main.show_from_tray()
		PLANNER:
			main.show_from_tray()
			main.open_planner()
		SNOOZE:
			main.dismiss_alarm(5)
		DISMISS:
			main.dismiss_alarm()
		NOTIFICATIONS:
			main.settings.notifications = not main.settings.notifications
			main.apply_desktop_settings()
		AUTOSTART:
			main.settings.start_with_windows = not main.settings.start_with_windows
			main.apply_desktop_settings()
		QUIT:
			main.quit_launcher()
	refresh()
