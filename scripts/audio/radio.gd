class_name RadioPlayer
extends Node
## Car radio with the original game's Egyptian music tracks.  Stations behave like real radio: they keep "playing"
## while you listen to another one, so switching back never restarts a song from the beginning.
## next_station() cycles  station 1 -> ... -> station 7 -> radio off -> station 1 ...

signal station_changed(index: int, title: String)

const STATIONS := [
	{"title": "Baladi", "file": "music_eg_baladi"},
	{"title": "Nay", "file": "music_eg_nay"},
	{"title": "Yalla", "file": "music_eg_yalla"},
	{"title": "Zaffa", "file": "music_eg_zaffa"},
	{"title": "Shaabi", "file": "music_shaabi"},
	{"title": "Calm", "file": "music_calm"},
	{"title": "Road Mix", "file": "music_loop"},
]

var index := -1                       # -1 = off
var _player: AudioStreamPlayer
var _streams: Array[AudioStream] = []
var _offsets: Array[float] = []       # per-station "broadcast clock" offsets so stations are not in sync
var _fade: Tween


func _ready() -> void:
	for st in STATIONS:
		var s: AudioStream = load("res://assets/audio/%s.ogg" % st["file"])
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_streams.append(s)
		_offsets.append(randf() * 120.0)
	_player = AudioStreamPlayer.new()
	_player.volume_db = -80.0
	add_child(_player)
	if GameConfig.RADIO_START_ON:
		set_station(0)


func title() -> String:
	return "Radio off" if index < 0 else STATIONS[index]["title"]


func next_station() -> void:
	set_station(-1 if index == STATIONS.size() - 1 else index + 1)


func set_station(i: int) -> void:
	index = i
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if i < 0:
		_fade.tween_property(_player, "volume_db", -80.0, 0.2)
		_fade.tween_callback(_player.stop)
	else:
		var s := _streams[i]
		var len := maxf(s.get_length(), 1.0)
		_player.stream = s
		_player.volume_db = -40.0
		_player.play(fposmod(Time.get_ticks_msec() / 1000.0 + _offsets[i], len))
		_fade.tween_property(_player, "volume_db", GameConfig.RADIO_VOLUME_DB, 0.35)
	station_changed.emit(i, title())
