class_name RadioPlayer
extends Node
## Music for the menu and the car radio.
##   * the 7 original Egyptian-style stations of the game (they loop and behave like a real radio: switching away and
##     back does not restart them),
##   * "My songs": any .mp3 / .ogg files the player adds (copied to user://music/) or drops into the music folder.
##     They play as a playlist: a finished song moves on to the next one.
## next_station() is the in-game button: station 1 -> ... -> last track -> radio off -> station 1 ...
## next_track() / prev_track() / toggle_pause() are for the music page of the menu.

signal station_changed(index: int, title: String)

const BUILTIN := [
	{"title": "Baladi", "ar": "بلدي", "file": "music_eg_baladi"},
	{"title": "Nay", "ar": "ناي", "file": "music_eg_nay"},
	{"title": "Yalla", "ar": "يلا", "file": "music_eg_yalla"},
	{"title": "Zaffa", "ar": "زفة", "file": "music_eg_zaffa"},
	{"title": "Shaabi", "ar": "شعبي", "file": "music_shaabi"},
	{"title": "Calm", "ar": "هادئ", "file": "music_calm"},
	{"title": "Road Mix", "ar": "ميكس الطريق", "file": "music_loop"},
]
const USER_DIR := "user://music"
const EXTRA_DIRS := ["/storage/emulated/0/Music/TukTuk", "/storage/emulated/0/Music/Tuk-Tuk"]   # Android, if readable

var tracks: Array = []                # {title, ar, stream, user: bool, path: String}
var index := -1                       # -1 = off
var paused := false
var _player: AudioStreamPlayer
var _offsets: Array[float] = []       # per-station "broadcast clock" offsets so stations are not in sync
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -80.0
	_player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	_player.finished.connect(_on_finished)
	add_child(_player)
	for st in BUILTIN:
		var s: AudioStream = load("res://assets/audio/%s.ogg" % st["file"])
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		tracks.append({"title": st["title"], "ar": st["ar"], "stream": s, "user": false, "path": ""})
		_offsets.append(randf() * 120.0)
	reload_user_tracks()


func builtin_count() -> int:
	return BUILTIN.size()


## Rescans the music folders (call after adding or removing songs).
func reload_user_tracks() -> void:
	while tracks.size() > BUILTIN.size():
		tracks.pop_back()
		_offsets.pop_back()
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var seen := {}
	for dir in [USER_DIR] + EXTRA_DIRS:
		var da := DirAccess.open(dir)
		if da == null:
			continue
		var files := Array(da.get_files())
		files.sort()
		for fn in files:
			var ext := String(fn).get_extension().to_lower()
			if ext != "mp3" and ext != "ogg":
				continue
			var path: String = dir.path_join(fn)
			if seen.has(String(fn)):
				continue
			seen[String(fn)] = true
			var st := _load_file(path)
			if st:
				tracks.append({"title": String(fn).get_basename(), "ar": "", "stream": st, "user": true, "path": path})
				_offsets.append(0.0)


func _load_file(path: String) -> AudioStream:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	match path.get_extension().to_lower():
		"mp3":
			var m := AudioStreamMP3.new()
			m.data = bytes
			return m
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
	return null


## Copies a song the player picked into the game's music folder.  Returns "" on success or an error text.
func add_user_file(src_path: String) -> String:
	var ext := src_path.get_extension().to_lower()
	if ext != "mp3" and ext != "ogg":
		return "Only .mp3 and .ogg files are supported."
	var bytes := FileAccess.get_file_as_bytes(src_path)
	if bytes.is_empty():
		return "Could not read the file (storage permission?)."
	DirAccess.make_dir_recursive_absolute(USER_DIR)
	var f := FileAccess.open(USER_DIR.path_join(src_path.get_file()), FileAccess.WRITE)
	if f == null:
		return "Could not save the song."
	f.store_buffer(bytes)
	f.close()
	reload_user_tracks()
	return ""


func remove_user_track(i: int) -> void:
	if i < BUILTIN.size() or i >= tracks.size():
		return
	var path: String = tracks[i]["path"]
	if path.begins_with("user://"):
		DirAccess.remove_absolute(path)
	if index == i:
		set_station(-1)
	reload_user_tracks()
	if index >= tracks.size():
		index = -1


func title() -> String:
	return "Radio off" if index < 0 else String(tracks[index]["title"])


func is_playing() -> bool:
	return index >= 0 and not paused and _player.playing


func set_volume_scale(v: float) -> void:
	pass   # volume lives on the "Music" bus now (Settings page)


func next_station() -> void:
	set_station(-1 if index == tracks.size() - 1 else index + 1)


func next_track() -> void:
	set_station(0 if index < 0 else (index + 1) % tracks.size())


func prev_track() -> void:
	set_station(tracks.size() - 1 if index <= 0 else index - 1)


func toggle_pause() -> void:
	if index < 0:
		set_station(0)
		return
	paused = not paused
	_player.stream_paused = paused
	station_changed.emit(index, title())


func set_station(i: int) -> void:
	index = i
	paused = false
	_player.stream_paused = false
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if i < 0:
		_fade.tween_property(_player, "volume_db", -80.0, 0.2)
		_fade.tween_callback(_player.stop)
	else:
		var s: AudioStream = tracks[i]["stream"]
		var len := maxf(s.get_length(), 1.0)
		_player.stream = s
		_player.volume_db = -40.0
		var from := fposmod(Time.get_ticks_msec() / 1000.0 + _offsets[i], len) if not tracks[i]["user"] else 0.0
		_player.play(from)
		_fade.tween_property(_player, "volume_db", GameConfig.RADIO_VOLUME_DB, 0.35)
	station_changed.emit(i, title())


func _on_finished() -> void:
	# built-in stations loop; a finished user song moves on to the next song
	if index >= 0 and tracks[index]["user"]:
		next_track()
