## Windows' built-in dictation (System.Speech, via Windows PowerShell). Nothing
## to install, but less accurate than whisper.cpp. Needs powershell.exe (5.1;
## PowerShell 7 lacks System.Speech) and a speech recogniser for the Windows
## language, which English installs have.
class_name WindowsSpeechTranscriber
extends Transcriber

var powershell_path: String = "powershell.exe"


func _init() -> void:
	id = "windows_speech"
	display_name = "Windows speech"


func is_available() -> bool:
	return OS.get_name() == "Windows"


func unavailable_reason() -> String:
	return "only on Windows"


## The script runs with -EncodedCommand (base64 of UTF-16LE), which sidesteps
## OS.execute's quoting entirely.
static func script_for(wav_path: String) -> String:
	var path := wav_path.replace("'", "''")
	return "\n".join([
		"$ErrorActionPreference = 'Stop'",
		"Add-Type -AssemblyName System.Speech",
		"$r = New-Object System.Speech.Recognition.SpeechRecognitionEngine",
		"$r.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar))",
		"$r.SetInputToWaveFile('%s')" % path,
		"$parts = @()",
		"for ($i = 0; $i -lt 30; $i++) { $res = $r.Recognize(); if ($null -eq $res) { break }; $parts += $res.Text }",
		"$r.Dispose()",
		"[Console]::Out.Write(($parts -join ' '))",
	])


static func encode_command(script: String) -> String:
	return Marshalls.raw_to_base64(script.to_utf16_buffer())


func build_args(wav_path: String) -> PackedStringArray:
	return PackedStringArray([
		"-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
		"-EncodedCommand", encode_command(script_for(wav_path)),
	])


func transcribe(host: Node, wav_path: String) -> Dictionary:
	var run: Dictionary = await ProcessRunner.run(host, powershell_path, build_args(wav_path), true)
	if run.exit_code != 0:
		return fail("Windows speech failed (%d): %s" % [run.exit_code, str(run.output).strip_edges().left(200)])
	var text := clean_text(run.output)
	return ok(text) if not text.is_empty() else fail("heard nothing")
