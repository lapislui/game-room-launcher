class_name GameLauncher
extends RefCounted
## Starts a game's .exe (or .lnk shortcut) with its own folder as the working directory.
## Many games only find their data files when started from their own folder,
## which a plain OS.create_process() doesn't do, so on Windows PowerShell +
## .NET ProcessStartInfo does the starting: literal paths (brackets in repack
## folder names are safe) and the working directory set.
##
## Games start directly (CreateProcess), like Steam and Playnite start them.
## Going through the Windows shell instead makes Windows show "Open File -
## Security Warning" for every game whose files came out of a downloaded zip.
## The shell is only used when it's actually needed: for .lnk shortcuts, and
## for games that must run as administrator (CreateProcess fails with error
## 740), which then get the normal UAC prompt.

const ERROR_ELEVATION_REQUIRED := 740


## Returns "" on success, otherwise a message to show the player.
static func launch(exe_path: String) -> String:
	if not FileAccess.file_exists(exe_path):
		return "File not found: %s" % exe_path

	var pid := -1
	if OS.get_name() == "Windows":
		pid = OS.create_process(
			"powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", windows_script(exe_path)]
		)
	else:
		pid = OS.create_process(exe_path, [])  # dev/testing on Linux or macOS

	if pid == -1:
		return "Could not start %s" % exe_path.get_file()
	return ""


## The PowerShell that starts the game. No double quotes inside, so Godot can
## pass it as a single quoted argument. Note: no ";" between try {} and catch,
## PowerShell treats that as a try without a catch.
static func windows_script(exe_path: String) -> String:
	var is_shortcut := exe_path.get_extension().to_lower() == "lnk"
	return (
		"$p = New-Object System.Diagnostics.ProcessStartInfo; "
		+ "$p.FileName = '%s'; " % _ps_literal(exe_path)
		+ "$p.WorkingDirectory = '%s'; " % _ps_literal(exe_path.get_base_dir())
		+ "$p.UseShellExecute = $%s; " % ("true" if is_shortcut else "false")
		+ "try { [System.Diagnostics.Process]::Start($p) | Out-Null } "
		+ "catch { "
		+ "$code = 0; $e = $_.Exception; "
		+ "while ($e) { if ($e.NativeErrorCode) { $code = $e.NativeErrorCode }; $e = $e.InnerException }; "
		+ "if ($code -ne %d) { throw }; " % ERROR_ELEVATION_REQUIRED
		+ "$p.UseShellExecute = $true; $p.Verb = 'runas'; "
		+ "[System.Diagnostics.Process]::Start($p) | Out-Null "
		+ "}"
	)


# Inside single quotes PowerShell treats everything literally except ' itself.
static func _ps_literal(text: String) -> String:
	return text.replace("'", "''")
