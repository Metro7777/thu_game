extends Node


# ==========================================
# MUSIC ASSIGNMENTS
# ==========================================

const TRACKS := {

	# INTRO
	"intro": null,

	# SCENE 1
	"hide_and_seek": preload("res://audio/music/childhood.mp3"),
	"tv_scene": preload("res://audio/music/childhood.mp3"),


	# SCENE 2
	"shopping": null,
	"post_shopping": null,
	"mother_battle": null,

	# SCENE 2.5
	"iv_intro": null,
	"iv_battle": null,

	# SCENE 3
	"vacuum_first": null,
	"electronics_story": null,
	"vacuum_second": preload("res://audio/music/one_minute_left.mp3"),
	"father_final": null,

	# SCENE 4
	"bye_home": null,
	"station": null,
	"finale": preload("res://audio/music/there_was_nothing.mp3")
}


# ==========================================
# STATE
# ==========================================

var player: AudioStreamPlayer
var current_track := ""
var fade_tween: Tween
var playback_id := 0


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.name = "MusicPlayer"
	player.bus = &"Music"
	add_child(player)


# ==========================================
# TRACK ACCESS
# ==========================================

func get_track(track_id: String) -> AudioStream:
	return TRACKS.get(track_id, null) as AudioStream


# ==========================================
# PLAYBACK
# ==========================================

func play_track(
	track_id: String,
	scene_owner: Node,
	volume: float = -10.0,
	fade_in: float = 0.0,
	loop: bool = true
) -> void:
	stop()

	# Childhood begins immediately, regardless of the caller's fade setting.
	if track_id in ["hide_and_seek", "tv_scene"]:
		fade_in = 0.0

	var track := get_track(track_id)

	if track == null:
		return

	var stream := track.duplicate() as AudioStream

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop

	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop

	current_track = track_id

	scene_owner.tree_exiting.connect(
		_stop_if_current.bind(playback_id),
		CONNECT_ONE_SHOT
	)

	player.stream = stream
	player.volume_db = -60.0 if fade_in > 0.0 else volume
	player.play()

	if fade_in > 0.0:
		fade_tween = create_tween()
		fade_tween.tween_property(
			player,
			"volume_db",
			volume,
			fade_in
		)


# ==========================================
# STOP & FADE
# ==========================================

func stop() -> void:
	playback_id += 1

	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()

	player.stop()
	current_track = ""


func _stop_if_current(id: int) -> void:
	if id == playback_id:
		stop()


func fade_out(duration: float = 2.0) -> void:
	if not player.playing:
		return

	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()

	fade_tween = create_tween()

	fade_tween.tween_property(
		player,
		"volume_db",
		-60.0,
		duration
	)

	fade_tween.tween_callback(stop)
