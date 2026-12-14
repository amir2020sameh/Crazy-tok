class_name ChaseCamera
extends Camera3D
## GTA-style third person camera: sits behind and above the vehicle, swings around smoothly when the
## vehicle turns, pulls back and widens the FOV with speed, never clips through buildings, and can be
## orbited with a finger drag on the free part of the screen (recentres itself afterwards).

@export var distance: float = 6.3
@export var height: float = 2.7
@export var look_height: float = 1.1
@export var look_ahead: float = 2.5

var target: ArcadeVehicle
var yaw: float = 0.0
var pitch_off: float = 0.0
var yaw_off: float = 0.0
var _idle_time: float = 10.0
var _dist_cur: float = 6.3
var _look_cur: Vector3 = Vector3.ZERO
var _fov_cur: float = 66.0
var _first: bool = true


func orbit(delta_yaw: float, delta_pitch: float) -> void:
	yaw_off = clampf(yaw_off + delta_yaw, -PI, PI)
	pitch_off = clampf(pitch_off + delta_pitch, -0.35, 0.9)
	_idle_time = 0.0


func snap() -> void:
	_first = true


func _process(delta: float) -> void:
	if target == null:
		return
	var xf: Transform3D = target.get_render_transform()
	var pos: Vector3 = xf.origin
	var heading_fwd: Vector3 = -xf.basis.z
	var vel: Vector3 = target.linear_velocity
	var planar := Vector3(vel.x, 0.0, vel.z)
	var spd := planar.length()
	var head_yaw := atan2(-heading_fwd.x, -heading_fwd.z)

	# look a little towards where the vehicle is actually travelling (slides, sharp turns) but never flip when reversing
	var desired := head_yaw
	if spd > 4.0 and target.forward_speed > 1.0:
		var vel_yaw := atan2(-planar.x, -planar.z)
		var w := clampf((spd - 4.0) / 12.0, 0.0, 0.45)
		desired = head_yaw + angle_difference(head_yaw, vel_yaw) * w
	if _first:
		yaw = desired
	var follow := 3.4 + clampf(spd / 20.0, 0.0, 1.0) * 1.6
	yaw = lerp_angle(yaw, desired, 1.0 - exp(-follow * delta))

	# manual orbit recentres after a short pause
	_idle_time += delta
	if _idle_time > 2.2:
		var k := 1.0 - exp(-2.5 * delta)
		yaw_off = lerpf(yaw_off, 0.0, k)
		pitch_off = lerpf(pitch_off, 0.0, k)

	var spd_k := clampf(spd / GameConfig.BASE_TOP_SPEED, 0.0, 1.2)
	var want_dist := distance + spd_k * 1.8
	_dist_cur = lerpf(_dist_cur, want_dist, 1.0 - exp(-2.0 * delta))
	var cyaw := yaw + yaw_off
	var fwd := Vector3(-sin(cyaw), 0.0, -cos(cyaw))
	var focus := pos + Vector3(0, look_height, 0) + fwd * look_ahead * (0.4 + spd_k)
	if _first:
		_look_cur = focus
	_look_cur = _look_cur.lerp(focus, 1.0 - exp(-9.0 * delta))
	var up_off := height + pitch_off * 3.2 + spd_k * 0.35
	var cam_pos := pos + Vector3(0, up_off, 0) - fwd * _dist_cur * cos(pitch_off * 0.5)

	# keep the camera out of walls: ray from the vehicle to the wanted position
	var space := get_world_3d().direct_space_state
	var from := pos + Vector3(0, look_height + 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, cam_pos, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var back: Vector3 = (from - cam_pos).normalized()
		cam_pos = hit.position + back * 0.35
	# never below the ground
	cam_pos.y = maxf(cam_pos.y, 0.45)

	global_position = cam_pos
	look_at(_look_cur, Vector3.UP)

	var want_fov := 64.0 + spd_k * 14.0
	_fov_cur = lerpf(_fov_cur, want_fov, 1.0 - exp(-3.0 * delta))
	fov = _fov_cur
	_first = false
