class_name IVVoice
extends RefCounted

# Single gain and routing source for every IV appearance.
const VOICE_BUS: StringName = &"Dialogue"
const VOICE_VOLUME_DB := -20.0

# The same six samples for all IV appearances.
const BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]


static func play(
	player: AudioStreamPlayer,
	pitch: float = 0.567,
	variation: float = 0.067
) -> void:
	if not is_instance_valid(player):
		return

	player.bus = VOICE_BUS
	player.stream = BLIPS.pick_random()
	player.pitch_scale = maxf(
		0.1,
		pitch + randf_range(-variation, variation)
	)
	player.volume_db = VOICE_VOLUME_DB
	player.play()


static func play_character(
	character: String,
	player: AudioStreamPlayer,
	pitch: float = 0.567,
	variation: float = 0.067
) -> void:
	if character in [" ", "\n", ".", ",", "!", "?", ":", ";"]:
		return

	play(player, pitch, variation)
