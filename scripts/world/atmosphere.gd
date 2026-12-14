class_name Atmosphere
extends Node
## Sky, sun, shadows, haze.  Stage 1 ships a fixed warm afternoon plus an instant day/night preview
## (debug key N / on-screen N button) so the night materials (lit windows, street lamps, headlights) can be checked.
## The continuous day-night cycle comes with the "living city" stage.

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var city: CityGenerator
var night: float = 0.0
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
	apply(0.0)


func set_night(on: bool) -> void:
	apply(1.0 if on else 0.0)


func apply(n: float) -> void:
	night = n
	var d := 1.0 - n
	sky_mat.sky_top_color = Color(0.20, 0.42, 0.80).lerp(Color(0.015, 0.025, 0.07), n)
	sky_mat.sky_horizon_color = Color(0.80, 0.84, 0.88).lerp(Color(0.07, 0.09, 0.15), n)
	sky_mat.ground_horizon_color = Color(0.78, 0.74, 0.66).lerp(Color(0.05, 0.06, 0.09), n)
	sky_mat.ground_bottom_color = Color(0.42, 0.37, 0.30).lerp(Color(0.02, 0.025, 0.04), n)
	sky_mat.sun_angle_max = 25.0 * d + 1.0
	sun.light_color = Color(1.0, 0.92, 0.78).lerp(Color(0.45, 0.55, 0.9), n)
	sun.light_energy = lerpf(1.6, 0.32, n)
	env.ambient_light_color = Color(0.78, 0.74, 0.68).lerp(Color(0.30, 0.36, 0.58), n)
	env.ambient_light_energy = lerpf(1.15, 1.0, n)
	env.fog_light_color = Color(0.82, 0.78, 0.70).lerp(Color(0.05, 0.06, 0.10), n)
	env.fog_density = lerpf(0.0011, 0.0016, n)
	if city:
		city.set_night(n)
	night_changed.emit(n)
