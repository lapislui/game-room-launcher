class_name GameLauncher
extends RefCounted
## Starts a game's .exe (or .lnk shortcut) with its own folder as the working directory.
## Many games only find their data files when started from their own folder,
## which a plain OS.create_process() doesn't do. On Windows we hand the job to
## PowerShell + .NET ProcessStartInfo: literal paths (brackets in repack folder
## names are safe), working directory set, and UAC prompts still work.


## Returns "" on success, otherwise a message to show the player.
static func launch(exe_path: String) -> String:
	if not FileAccess.file_exists(exe_path):
		return "File not found: %s" % exe_path

	var pid := -1
	if OS.get_name() == "Windows":
		var script := (
			"$p = New-Object System.Diagnostics.ProcessStartInfo; "
			+ "$p.FileName = '%s'; " % _ps_literal(exe_path)
			+ "$p.WorkingDirectory = '%s'; " % _ps_literal(exe_path.get_base_dir())
			+ "$p.UseShellExecute = $true; "
			+ "[System.Diagnostics.Process]::Start($p) | Out-Null"
		)
		pid = OS.create_process(
			"powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", script]
		)
	else:
		pid = OS.create_process(exe_path, [])  # dev/testing on Linux or macOS

	if pid == -1:
		return "Could not start %s" % exe_path.get_file()
	return ""


# Inside single quotes PowerShell treats everything literally except ' itself.
static func _ps_literal(text: String) -> String:
	return text.replace("'", "''")
