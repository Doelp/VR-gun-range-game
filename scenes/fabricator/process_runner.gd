## Runs slow work (external programs, big loops) on a thread while the game
## keeps rendering, and finds programs on PATH.
class_name ProcessRunner
extends RefCounted


## Async. Runs `work` on a thread, awaiting frames on `host` until it ends,
## and returns what `work` returned.
static func run_threaded(host: Node, work: Callable) -> Variant:
	var thread := Thread.new()
	thread.start(work)
	while thread.is_alive():
		await host.get_tree().process_frame
	return thread.wait_to_finish()


## Async. OS.execute on a thread. Returns {exit_code, output}.
static func run(host: Node, path: String, args: PackedStringArray, read_stderr := true) -> Dictionary:
	var output: Array = []
	var code = await run_threaded(host, func(): return OS.execute(path, args, output, read_stderr))
	return {"exit_code": code, "output": str(output[0]) if not output.is_empty() else ""}


## Full path of `program` on PATH, or "". On Windows prefers a .exe match:
## .cmd/.bat wrappers can't be launched directly by OS.execute.
static func find_program(program: String) -> String:
	var out: Array = []
	var windows := OS.get_name() == "Windows"
	var code := OS.execute("where" if windows else "which", [program], out)
	if code != 0 or out.is_empty():
		return ""
	var lines := str(out[0]).strip_edges().split("\n")
	if windows:
		for line in lines:
			if line.strip_edges().to_lower().ends_with(".exe"):
				return line.strip_edges()
		return ""
	return lines[0].strip_edges() if lines.size() > 0 else ""
