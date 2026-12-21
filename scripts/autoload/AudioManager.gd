extends Node

const BUS_NAME := "WorldAmbience"

var _bus_index := -1
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter
var _menu_streams := {}


func menu_stream(id: String) -> AudioStream:
	if id not in ["room_tone", "switch"]:
		return load(id) as AudioStream if not id.is_empty() and ResourceLoader.exists(id) else null
	if _menu_streams.has(id):
		return _menu_streams[id]
	var loop := id == "room_tone"
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 16000
	var count := 32000 if loop else 560
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var air := 0.0
	var rng := RandomNumberGenerator.new()
	for i in count:
		var t := float(i) / sample.mix_rate
		var hiss := rng.randf_range(-1.0, 1.0)
		air = lerpf(air, hiss, 0.06)
		var value := hiss * exp(-t * 190.0) + .28 * sin(TAU * 730 * t) * exp(-t * 130.)
		if loop:
			value = .21 * sin(TAU * 60 * t) + .09 * sin(TAU * 120 * t) + air + hiss * .028
		bytes.encode_s16(i * 2, int(clampf(value, -1., 1.) * 32767))
	sample.data = bytes
	if loop:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_end = count
	_menu_streams[id] = sample
	return sample


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	apply_saved_volumes()


func apply_saved_volumes() -> void:
	apply_volumes(GameSettings.master_volume, GameSettings.ambience_volume)


func apply_volumes(master: float, ambience: float) -> void:
	_set_volume(AudioServer.get_bus_index("Master"), master)
	_set_volume(_bus_index, ambience)


func _set_volume(bus: int, percent: float) -> void:
	if percent > 0:
		AudioServer.set_bus_volume_linear(bus, percent / 100.0)
	AudioServer.set_bus_mute(bus, percent <= 0)


func set_zone(_zone_name: String, room_size: float, damping: float, cutoff_hz: float) -> void:
	if _reverb != null:
		_reverb.room_size = clampf(room_size, 0.0, 1.0)
		_reverb.damping = clampf(damping, 0.0, 1.0)
	if _lowpass != null:
		_lowpass.cutoff_hz = clampf(cutoff_hz, 20.0, 20500.0)


func _ensure_bus() -> void:
	_bus_index = AudioServer.get_bus_index(BUS_NAME)
	if _bus_index == -1:
		AudioServer.add_bus()
		_bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_index, BUS_NAME)
		AudioServer.set_bus_send(_bus_index, "Master")
	_reverb = _find_or_add_reverb()
	_lowpass = _find_or_add_lowpass()


func _find_or_add_reverb() -> AudioEffectReverb:
	for index in AudioServer.get_bus_effect_count(_bus_index):
		var effect := AudioServer.get_bus_effect(_bus_index, index)
		if effect is AudioEffectReverb:
			return effect
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.6
	reverb.damping = 0.4
	reverb.wet = 0.2
	reverb.dry = 1.0
	AudioServer.add_bus_effect(_bus_index, reverb)
	return reverb


func _find_or_add_lowpass() -> AudioEffectLowPassFilter:
	for index in AudioServer.get_bus_effect_count(_bus_index):
		var effect := AudioServer.get_bus_effect(_bus_index, index)
		if effect is AudioEffectLowPassFilter:
			return effect
	var lowpass := AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_bus_index, lowpass)
	return lowpass
