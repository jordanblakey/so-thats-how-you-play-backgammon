class_name AudioManager
extends Node

const SFX_PATHS := {
	"click": "res://assets/audio/sfx_click.wav",
	"dice": "res://assets/audio/sfx_dice.wav",
	"move": "res://assets/audio/sfx_move.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"bearoff": "res://assets/audio/sfx_bearoff.wav",
	"win": "res://assets/audio/sfx_win.wav",
	"hint": "res://assets/audio/sfx_hint.wav",
}

const BGM_TRACKS := [
	"res://assets/audio/bgm_minimal.mp3",
	"res://assets/audio/bgm_lounge.mp3",
	"res://assets/audio/bgm_serene.mp3",
]

const CROSSFADE_SEC := 4.0
const BGM_DB_ON := -6.0
const BGM_DB_OFF := -80.0

var sfx_muted := false
var music_muted := false

var _sfx_streams: Dictionary = {}
var _bgm_streams: Array[AudioStream] = []
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_bgm: AudioStreamPlayer
var _current_track_index := 0
var _crossfading := false


func _ready() -> void:
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx_streams[key] = load(path)

	for path in BGM_TRACKS:
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamMP3:
				stream.loop = false
			_bgm_streams.append(stream)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.bus = &"BGM"
	_bgm_a.volume_db = BGM_DB_OFF
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.bus = &"BGM"
	_bgm_b.volume_db = BGM_DB_OFF
	add_child(_bgm_b)

	_active_bgm = _bgm_a
	_apply_bus_mutes()
	start_bgm()


func _process(_delta: float) -> void:
	if _bgm_streams.is_empty() or music_muted or _crossfading:
		return
	if _active_bgm.playing and _active_bgm.stream != null:
		var length := _active_bgm.stream.get_length()
		if length > CROSSFADE_SEC + 1.0 and _active_bgm.get_playback_position() >= length - CROSSFADE_SEC:
			_crossfade_to_next()
	elif not _active_bgm.playing:
		_crossfade_to_next()


func start_bgm() -> void:
	if _bgm_streams.is_empty():
		return
	_active_bgm.stream = _bgm_streams[_current_track_index]
	_active_bgm.volume_db = BGM_DB_OFF
	_active_bgm.play()
	if not music_muted:
		var tween := create_tween()
		tween.tween_property(_active_bgm, "volume_db", BGM_DB_ON, 2.0)


func _crossfade_to_next() -> void:
	if _bgm_streams.is_empty():
		return
	_crossfading = true
	_current_track_index = (_current_track_index + 1) % _bgm_streams.size()
	var outgoing := _active_bgm
	var incoming := _bgm_b if _active_bgm == _bgm_a else _bgm_a
	incoming.stream = _bgm_streams[_current_track_index]
	incoming.volume_db = BGM_DB_OFF
	incoming.play()

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(outgoing, "volume_db", BGM_DB_OFF, CROSSFADE_SEC)
	tween.tween_property(incoming, "volume_db", BGM_DB_ON, CROSSFADE_SEC)
	tween.chain().tween_callback(func():
		outgoing.stop()
		_active_bgm = incoming
		_crossfading = false
	)


func play_sfx(key: String) -> void:
	if sfx_muted or not _sfx_streams.has(key):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _sfx_streams[key]
	p.bus = &"SFX"
	p.volume_db = -5.0 if (key == "click" or key == "hint") else -2.5
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func set_muted(muted: bool) -> void:
	sfx_muted = muted
	_apply_bus_mutes()


func set_music_muted(muted: bool) -> void:
	music_muted = muted
	_apply_bus_mutes()
	if not music_muted and _active_bgm != null and not _active_bgm.playing:
		start_bgm()


func _apply_bus_mutes() -> void:
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, sfx_muted)
	var bgm_idx := AudioServer.get_bus_index(&"BGM")
	if bgm_idx >= 0:
		AudioServer.set_bus_mute(bgm_idx, music_muted)
