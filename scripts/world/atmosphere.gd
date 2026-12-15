class_name Atmosphere
extends Node
## Sky, sun, shadows, haze and (Stage 3) the continuous 24 h day / night cycle.
## `hour` runs 0..24; the sun travels east -> west, sunrise 06:00, sunset 18:00, with orange dawn / dusk sky and a
## smooth fade of lit windows, street lamps and headlights (night = 0 day .. 1 night).  Debug key N / the N button
## jumps between noon and late evening.

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var city: CityGenerator
var night: float = 0.0
var hour: float = GameConfig.START_HOUR
var cycle_on: bool = GameConfig.DAY_NIGHT_CYCLE
var _acc := 1.0
signal night_changed(value: float)


func setup(parent: Node3D, city_node: CityGenerator) -> void:
	city = city_node
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57.0, 42.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	parent.add_child(sun)
	_update_time()


func set_night(on: bool) -> void:
	set_time(22.0 if on else 12.0)


func set_time(h: float) -> void:
	hour = fposmod(h, 24.0)
	_update_time()


func _process(dt: float) -> void:
	if sun == null or not cycle_on:
		return
	hour = fposmod(hour + dt * 24.0 / GameConfig.DAY_LENGTH_SEC, 24.0)
	_acc += dt
	if _acc >= 0.2:                          # 5 updates / s is plenty (the sun moves ~0.6 deg per second)
		_acc = 0.0
		_update_time()


func clock_text() -> String:
	var h := int(hour)
	var m := int((hour - h) * 60.0)
	return "%02d:%02d" % [h, m]


## Sun height above the horizon in degrees (negative = below).
func sun_elevation() -> float:
	return sin((hour - 6.0) / 24.0 * TAU) * 65.0


func _update_time() -> void:
	var elev := sun_elevation()
	var sun_k := smoothstep(-2.0, 22.0, elev)                      # 0 = no sun .. 1 = full daylight
	var n := 1.0 - smoothstep(-5.0, 12.0, elev)
	var dusk := clampf(1.0 - absf(elev - 3.0) / 13.0, 0.0, 1.0)  # strongest right around sunrise / sunset
	var az := 42.0 + (hour - 12.0) * 7.5                          # sweeps across the sky during the day
	var q_sun := Basis.from_euler(Vector3(deg_to_rad(-maxf(elev, 6.0)), deg_to_rad(az), 0.0)).get_rotation_quaternion()
	var q_moon := Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(az + 150.0), 0.0)).get_rotation_quaternion()
	sun.basis = Basis(q_moon.slerp(q_sun, sun_k))
	apply(n, dusk, sun_k)


func apply(n: float, dusk: float = 0.0, sun_k: float = -1.0) -> void:
	night = n
	var d := 1.0 - n
	if sun_k < 0.0:
		sun_k = d
	sky_mat.sky_top_color = Color(0.20, 0.42, 0.80).lerp(Color(0.015, 0.025, 0.07), n).lerp(Color(0.30, 0.30, 0.55), dusk * 0.55)
	sky_mat.sky_horizon_color = Color(0.80, 0.84, 0.88).lerp(Color(0.07, 0.09, 0.15), n).lerp(Color(1.0, 0.58, 0.30), dusk * 0.8)
	sky_mat.ground_horizon_color = Color(0.78, 0.74, 0.66).lerp(Color(0.05, 0.06, 0.09), n).lerp(Color(0.85, 0.55, 0.35), dusk * 0.5)
	sky_mat.ground_bottom_color = Color(0.42, 0.37, 0.30).lerp(Color(0.02, 0.025, 0.04), n)
	sky_mat.sun_angle_max = 25.0 * d + 1.0
	sun.light_color = Color(0.45, 0.55, 0.9).lerp(Color(1.0, 0.92, 0.78), sun_k).lerp(Color(1.0, 0.62, 0.35), dusk * 0.85)
	sun.light_energy = lerpf(0.32, 1.6, sun_k)
	env.ambient_light_color = Color(0.78, 0.74, 0.68).lerp(Color(0.30, 0.36, 0.58), n).lerp(Color(0.80, 0.58, 0.50), dusk * 0.35)
	env.ambient_light_energy = lerpf(1.15, 1.0, n)
	env.fog_light_color = Color(0.82, 0.78, 0.70).lerp(Color(0.05, 0.06, 0.10), n).lerp(Color(0.95, 0.62, 0.40), dusk * 0.5)
	env.fog_density = lerpf(0.0011, 0.0016, n)
	if city:
		city.set_night(n)
	night_changed.emit(n)
