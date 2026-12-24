## Live video of the desktop. FFmpeg does the grabbing in its own process and
## writes raw frames to a pipe; a thread reads them, and the newest one is put
## in `texture` once per game frame. Sound isn't captured: the game and the
## desktop already play through the same PC.
class_name DesktopStream
extends Node

signal status_changed(text: String)

const SIZE := Vector2i(1280, 720)
const FPS := 30

var texture: ImageTexture
var monitor := 0
## Whether the picture is every screen together rather than just `monitor`.
var whole_desktop := false
## Full path of ffmpeg; looked up on PATH when empty.
var ffmpeg_path := ""
## Tests replace the FFmpeg command lines here.
var commands_override: Array = []

var _commands: Array = []
var _pid := -1
var _thread: Thread
var _mutex := Mutex.new()
var _pipe: FileAccess
var _errors: FileAccess
var _latest := PackedByteArray()
var _ended := false
var _got_frame := false


## FFmpeg argument lists to try in order (empty: platform not supported).
static func commands(os_name: String, screen: int, display := ":0.0") -> Array:
	match os_name:
		"Windows":
			return [
				# Desktop Duplication: fast, one monitor
				_command(["-f", "lavfi", "-i", "ddagrab=output_idx=%d:framerate=%d,hwdownload,format=bgra" % [screen, FPS]]),
				# GDI: slower, all monitors at once, but works where the above can't
				_command(["-f", "gdigrab", "-framerate", str(FPS), "-i", "desktop"]),
			]
		"Linux":
			return [_command(["-f", "x11grab", "-framerate", str(FPS), "-i", display])]
	return []


static func _command(input: Array) -> PackedStringArray:
	var fit := "scale=%d:%d:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2" \
		% [SIZE.x, SIZE.y, SIZE.x, SIZE.y]
	return PackedStringArray(["-hide_banner", "-nostdin", "-loglevel", "error"] + input
		+ ["-vf", fit, "-pix_fmt", "rgb24", "-f", "rawvideo", "pipe:1"])


func is_running() -> bool:
	return _thread != null


func start() -> void:
	stop()
	if ffmpeg_path.is_empty():
		ffmpeg_path = ProcessRunner.find_program("ffmpeg")
	if ffmpeg_path.is_empty():
		_fail("FFmpeg not found. Install it (winget install ffmpeg), then restart the game.")
		return
	var display := OS.get_environment("DISPLAY")
	_commands = commands_override.duplicate() if not commands_override.is_empty() \
		else commands(OS.get_name(), monitor, display if not display.is_empty() else ":0.0")
	if _commands.is_empty():
		_fail("Desktop capture isn't supported on %s." % OS.get_name())
		return
	_launch()


func stop() -> void:
	_commands.clear()
	_close()
	texture = null


func _launch() -> void:
	var command: PackedStringArray = _commands.pop_front()
	whole_desktop = not " ".join(command).contains("ddagrab")
	var process := OS.execute_with_pipe(ffmpeg_path, command)
	if process.is_empty():
		_fail("Could not start FFmpeg.")
		return
	_pid = process.pid
	_pipe = process.stdio
	_errors = process.stderr
	_latest = PackedByteArray()
	_ended = false
	_got_frame = false
	_thread = Thread.new()
	_thread.start(_read_frames.bind(_pipe))
	status_changed.emit("Starting desktop capture...")


func _close() -> void:
	if _thread == null:
		return
	if OS.is_process_running(_pid):
		OS.kill(_pid) # closes the pipe, which ends the reading thread
	_thread.wait_to_finish()
	_thread = null
	_pipe = null
	_errors = null


func _read_frames(pipe: FileAccess) -> void:
	var frame_bytes := SIZE.x * SIZE.y * 3
	while true:
		var frame := PackedByteArray()
		while frame.size() < frame_bytes:
			var chunk := pipe.get_buffer(frame_bytes - frame.size())
			if chunk.is_empty():
				_mutex.lock()
				_ended = true
				_mutex.unlock()
				return
			frame.append_array(chunk)
		_mutex.lock()
		_latest = frame
		_mutex.unlock()


func _process(_delta: float) -> void:
	if _thread == null:
		return
	_mutex.lock()
	var frame := _latest
	_latest = PackedByteArray()
	var ended := _ended
	_mutex.unlock()
	if not frame.is_empty():
		var image := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8, frame)
		if texture == null:
			texture = ImageTexture.create_from_image(image)
		else:
			texture.update(image)
		if not _got_frame:
			_got_frame = true
			status_changed.emit("")
	elif ended:
		var reason := _errors.get_buffer(2000).get_string_from_utf8().strip_edges()
		var had_frame := _got_frame
		_close()
		if not had_frame and not _commands.is_empty():
			_launch()
		else:
			texture = null
			_fail("Desktop capture stopped. " + reason)


func _fail(text: String) -> void:
	Diagnostics.report(text)
	status_changed.emit(text)


func _exit_tree() -> void:
	stop()
