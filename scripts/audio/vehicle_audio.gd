class_name VehicleAudio
extends Node
## Re-uses the original game's sounds: engine loop (pitch follows speed), road noise, tyre skid, horn, crash.

var vehicle: ArcadeVehicle
var _engine: AudioStreamPlayer
var _road: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _crash: AudioStreamPlayer
var _reverse: AudioStreamPlayer
var _horn_was := false


func _ready() -> void:
	_engine = _make("engine_loop", true, -8.0)
	_road = _make("road_loop", true, -80.0)
	_skid = _make("skid_loop", true, -80.0)
	_reverse = _make("reverse_loop", true, -80.0)
	_horn = _make("horn", false, -3.0)
	_crash = _make("crash", false, -2.0)
	for p in [_engine, _road, _skid, _reverse]:
		p.play()


func _make(nm: String, loop: bool, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStream = load("res://assets/audio/%s.wav" % nm)
	if loop and s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		var bytes := 2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var frames := w.data.size() / (bytes * (2 if w.stereo else 1))
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = frames
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p


func connect_vehicle(v: ArcadeVehicle) -> void:
	vehicle = v
	v.impact.connect(_on_impact)


func _on_impact(strength: float) -> void:
	_crash.volume_db = lerpf(-14.0, 0.0, clampf(strength / 10.0, 0.0, 1.0))
	_crash.play()


func _process(_dt: float) -> void:
	if vehicle == null:
		return
	var spd := absf(vehicle.forward_speed)
	_engine.pitch_scale = lerpf(0.65, 2.1, vehicle.rpm_norm)
	_engine.volume_db = lerpf(-14.0, -5.0, clampf(vehicle.throttle_eff + vehicle.rpm_norm * 0.5, 0.0, 1.0))
	_road.volume_db = linear_to_db(clampf(spd / 25.0, 0.0, 1.0) * 0.5 + 0.0001)
	_road.pitch_scale = lerpf(0.8, 1.3, clampf(spd / 25.0, 0.0, 1.0))
	_skid.volume_db = linear_to_db(clampf(vehicle.skid, 0.0, 1.0) * 0.6 + 0.0001)
	var rev := vehicle.controls.reverse and vehicle.forward_speed < -0.5
	_reverse.volume_db = -8.0 if rev else -80.0
	if vehicle.controls.horn and not _horn_was:
		_horn.play()
	_horn_was = vehicle.controls.horn
