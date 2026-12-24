## Moves and clicks the real mouse, so the lounge TV can be used like a touch
## screen. Godot can't move the cursor outside its own window, so Windows uses
## a small PowerShell helper fed through a pipe, and Linux uses xdotool. Only
## numbers and the words below are ever sent to them.
class_name DesktopMouse
extends Node

const BUTTONS := ["left", "right"]
## Reads "move x y", "down left" and so on, one per line.
const HELPER := """
Add-Type -Namespace W -Name U -MemberDefinition '
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, int e);
'
[W.U]::SetProcessDPIAware() | Out-Null
$flags = @{ 'down left' = 2; 'up left' = 4; 'down right' = 8; 'up right' = 16 }
while (($line = [Console]::In.ReadLine()) -ne $null) {
	$p = $line.Split(' ')
	if ($p[0] -eq 'move') { [W.U]::SetCursorPos([int]$p[1], [int]$p[2]) | Out-Null }
	elseif ($flags.ContainsKey($line)) { [W.U]::mouse_event($flags[$line], 0, 0, 0, 0) }
}
"""

## Tests take the commands here instead of the real mouse.
var sink := Callable()

var _pid := -1
var _pipe: FileAccess
var _down := ""


func move(to: Vector2i) -> void:
	_send("move %d %d" % [to.x, to.y])


func press(button: String) -> void:
	if button in BUTTONS and _down.is_empty():
		_down = button
		_send("down " + button)


func release() -> void:
	if not _down.is_empty():
		_send("up " + _down)
		_down = ""


func is_down() -> bool:
	return not _down.is_empty()


## The desktop pixel under a point on the screen (`uv` from its top left), or
## null if it is on the black bars around the picture. `area` is what is being
## captured, in the system's mouse coordinates.
static func desktop_point(uv: Vector2, area: Rect2i) -> Variant:
	var frame := Vector2(DesktopStream.SIZE)
	var scale := minf(frame.x / area.size.x, frame.y / area.size.y)
	var picture := Vector2(area.size) * scale
	var at := (uv * frame - (frame - picture) / 2.0) / scale
	if at.x < 0 or at.y < 0 or at.x >= area.size.x or at.y >= area.size.y:
		return null
	# the nudge stops 959.9999 landing on pixel 959
	return area.position + Vector2i(at + Vector2(0.01, 0.01))


func _send(line: String) -> void:
	if sink.is_valid():
		sink.call(line)
	elif OS.get_name() == "Windows":
		_send_windows(line)
	elif OS.get_name() == "Linux":
		var parts := Array(line.split(" "))
		if parts[0] == "move":
			OS.create_process("xdotool", ["mousemove", parts[1], parts[2]])
		else:
			OS.create_process("xdotool", ["mouse" + parts[0], "1" if parts[1] == "left" else "3"])


func _send_windows(line: String) -> void:
	if _pipe == null or not OS.is_process_running(_pid):
		var encoded := Marshalls.raw_to_base64(HELPER.to_utf16_buffer())
		var process := OS.execute_with_pipe("powershell.exe",
			["-NoProfile", "-NonInteractive", "-EncodedCommand", encoded])
		if process.is_empty():
			Diagnostics.report("Could not start PowerShell for the TV mouse.")
			return
		_pid = process.pid
		_pipe = process.stdio
	_pipe.store_line(line)
	_pipe.flush()


func _exit_tree() -> void:
	release()
	if _pipe != null and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pipe = null
