class_name Notifier
extends RefCounted
## Windows notifications (the toasts that slide in bottom-right and stay in
## the notification centre), shown through the PowerShell 5.1 that comes with
## Windows, so nothing needs installing.
##
## They come from the "Game Room" app identity DesktopLink registers (with
## the tray icon); until that exists they fall back to PowerShell's own.
## Clicking a notification, or its Snooze / Dismiss buttons, opens a
## gameroom: link that DesktopLink hands back to the running game.
##
## sender can be swapped for tests: Callable(script: String, toast_xml: String).

const APP_ID := "LapisLui.GameRoomLauncher"
const POWERSHELL_APP_ID := "{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\\WindowsPowerShell\\v1.0\\powershell.exe"
const GROUP := "gameroom"

var enabled := true
var sender: Callable
## What was sent last (for tests and debugging).
var last_xml := ""
var sent := 0


func _init() -> void:
	sender = _send_windows


## A plain notification. Clicking it opens the game. tag: a later one with
## the same tag replaces it (the heads-up turns into the on-time one).
func notify(title: String, body: String, tag := "") -> void:
	var xml := '<toast launch="gameroom:open" activationType="protocol">%s<audio src="ms-winsoundevent:Notification.Default"/></toast>' % _visual(title, body)
	_show(xml, tag)


## An alarm: stays on screen until you press Snooze or Dismiss.
func alarm(title: String, body: String, item_id: int) -> void:
	var xml := ('<toast launch="gameroom:open" activationType="protocol" scenario="reminder">%s'
		+ '<actions><action content="Snooze 5 min" activationType="protocol" arguments="gameroom:snooze?id=%d"/>'
		+ '<action content="Dismiss" activationType="protocol" arguments="gameroom:dismiss?id=%d"/></actions>'
		+ '<audio src="ms-winsoundevent:Notification.Reminder"/></toast>') % [_visual(title, body), item_id, item_id]
	_show(xml, "plan%d" % item_id)


## Take a notification back off the screen and out of the notification centre.
func withdraw(tag: String) -> void:
	if not enabled:
		return
	sender.call(_script("[Windows.UI.Notifications.ToastNotificationManager]::History.Remove('%s', '%s', $id)" % [tag, GROUP]), "")


func _show(xml: String, tag: String) -> void:
	if not enabled:
		return
	last_xml = xml
	sent += 1
	var show := ("$x = New-Object Windows.Data.Xml.Dom.XmlDocument\n$x.LoadXml('%s')\n"
		+ "$t = [Windows.UI.Notifications.ToastNotification]::new($x)\n$t.Group = '%s'\n%s"
		+ "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($id).Show($t)") \
		% [xml.replace("'", "''"), GROUP, ("$t.Tag = '%s'\n" % tag) if not tag.is_empty() else ""]
	sender.call(_script(show), xml)


static func _visual(title: String, body: String) -> String:
	return '<visual><binding template="ToastGeneric"><text>%s</text><text>%s</text></binding></visual>' % [escape(title), escape(body)]


static func escape(text: String) -> String:
	return text.xml_escape(true)


## The PowerShell around a toast call: load the WinRT types, pick the app id.
static func _script(body: String) -> String:
	return ("$ErrorActionPreference = 'Stop'\n"
		+ "[void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]\n"
		+ "[void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]\n"
		+ "$id = '%s'\n" % APP_ID
		+ "if (-not (Test-Path ('HKCU:\\Software\\Classes\\AppUserModelId\\' + $id))) { $id = '%s' }\n" % POWERSHELL_APP_ID
		+ body + "\n")


## Runs a script in a hidden Windows PowerShell without waiting for it.
## -EncodedCommand (UTF-16 base64) means no quoting trouble with the text.
static func run_hidden(script: String) -> void:
	if OS.get_name() != "Windows":
		return
	OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
		"-ExecutionPolicy", "Bypass", "-EncodedCommand", encode(script)])


static func encode(script: String) -> String:
	return Marshalls.raw_to_base64(script.to_utf16_buffer())


func _send_windows(script: String, _xml: String) -> void:
	run_hidden(script)
