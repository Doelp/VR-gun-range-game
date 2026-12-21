## Turns a Godot microphone recording into what speech recognisers want:
## 16 kHz, mono, 16-bit PCM WAV. Pure functions, so tests can check them.
class_name WavUtil
extends RefCounted

const SPEECH_RATE := 16000


## 16-bit little-endian PCM (as AudioStreamWAV.data holds it) to mono floats
## in [-1, 1], averaging the two channels of stereo data.
static func pcm16_to_mono(data: PackedByteArray, stereo: bool) -> PackedFloat32Array:
	var channels := 2 if stereo else 1
	var frames := data.size() / (2 * channels)
	var out := PackedFloat32Array()
	out.resize(frames)
	for i in frames:
		var base := i * 2 * channels
		var v := float(data.decode_s16(base))
		if stereo:
			v = (v + float(data.decode_s16(base + 2))) * 0.5
		out[i] = v / 32768.0
	return out


## Downsample by averaging each output sample's window of input samples (a box
## low-pass, so 48 kHz -> 16 kHz doesn't alias). Upsampling interpolates.
static func resample(samples: PackedFloat32Array, from_rate: int, to_rate: int) -> PackedFloat32Array:
	if from_rate == to_rate or samples.is_empty():
		return samples
	var ratio := float(from_rate) / float(to_rate)
	var count := int(floor(samples.size() / ratio))
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var start := i * ratio
		if ratio <= 1.0:
			var j := int(start)
			var t := start - j
			var next := samples[min(j + 1, samples.size() - 1)]
			out[i] = lerpf(samples[j], next, t)
			continue
		var a := int(start)
		var b := mini(int((i + 1) * ratio), samples.size())
		var total := 0.0
		for j in range(a, b):
			total += samples[j]
		out[i] = total / max(b - a, 1)
	return out


## Scale so the loudest sample sits at `target` (quiet headset mics help no
## recogniser). Near-silence is left alone rather than amplified into noise.
static func normalize(samples: PackedFloat32Array, target := 0.9) -> PackedFloat32Array:
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	if peak < 0.01 or peak >= target:
		return samples
	var gain := target / peak
	var out := PackedFloat32Array()
	out.resize(samples.size())
	for i in samples.size():
		out[i] = samples[i] * gain
	return out


## Mono floats -> a complete 16-bit PCM WAV file.
static func encode_wav(samples: PackedFloat32Array, rate: int) -> PackedByteArray:
	var data_size := samples.size() * 2
	var out := PackedByteArray()
	out.resize(44 + data_size)
	out.encode_u32(0, 0x46464952) # "RIFF"
	out.encode_u32(4, 36 + data_size)
	out.encode_u32(8, 0x45564157) # "WAVE"
	out.encode_u32(12, 0x20746d66) # "fmt "
	out.encode_u32(16, 16) # fmt chunk size
	out.encode_u16(20, 1) # PCM
	out.encode_u16(22, 1) # mono
	out.encode_u32(24, rate)
	out.encode_u32(28, rate * 2) # byte rate
	out.encode_u16(32, 2) # block align
	out.encode_u16(34, 16) # bits per sample
	out.encode_u32(36, 0x61746164) # "data"
	out.encode_u32(40, data_size)
	for i in samples.size():
		out.encode_s16(44 + i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	return out


## Seconds of audio in mono samples at `rate`.
static func duration(samples: PackedFloat32Array, rate: int) -> float:
	return samples.size() / float(rate)


## A recording (AudioStreamWAV from AudioEffectRecord) as 16 kHz mono floats.
static func speech_samples(recording: AudioStreamWAV) -> PackedFloat32Array:
	if recording == null or recording.format != AudioStreamWAV.FORMAT_16_BITS:
		return PackedFloat32Array()
	var mono := pcm16_to_mono(recording.data, recording.stereo)
	return normalize(resample(mono, recording.mix_rate, SPEECH_RATE))
