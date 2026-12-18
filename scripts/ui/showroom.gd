class_name Showroom
extends SubViewportContainer
## The 3D garage shown behind the start menu: a spot-lit turntable in its own World3D (so the city is not rendered
## while the menu is open).  Drag to look around; it slowly spins again when left alone.

var vp: SubViewport
var cam: Camera3D
var visual: VehicleVisual
var yaw := deg_to_rad(146.0)
var pitch := deg_to_rad(10.0)
var auto_spin := true
var shift := 0.0                      # 0..1: pushes the car to the right so the side panel does not cover it
var _idle := 0.0
var _dist := 6.0
var _focus := Vector3(0, 0.8, 0)
var _pivot: Node3D
var _ring_mat: StandardMaterial3D
var _beams: Array = []
var _flash: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _bob := 0.0
var _t := 0.0
var _model: Dictionary = {}

const SKY_CODE := """
shader_type sky;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 horizon = vec3(0.95, 0.42, 0.22);
	vec3 low = vec3(0.45, 0.16, 0.34);
	vec3 mid = vec3(0.12, 0.10, 0.30);
	vec3 top = vec3(0.025, 0.03, 0.11);
	vec3 col = mix(horizon, low, smoothstep(0.0, 0.10, y));
	col = mix(col, mid, smoothstep(0.08, 0.40, y));
	col = mix(col, top, smoothstep(0.35, 0.95, y));
	if (y < 0.0) { col = mix(horizon * 0.5, vec3(0.05, 0.03, 0.04), smoothstep(0.0, -0.3, y)); }
	// stars
	vec2 uv = vec2(atan(d.z, d.x) * 60.0, asin(clamp(y, -1.0, 1.0)) * 60.0);
	vec2 cell = floor(uv);
	float h = h21(cell);
	vec2 f = fract(uv) - 0.5;
	float star = step(0.985, h) * smoothstep(0.35, 0.0, length(f)) * smoothstep(0.08, 0.45, y);
	star *= 0.55 + 0.45 * sin(TIME * (1.5 + h * 3.0) + h * 40.0);
	col += vec3(0.9, 0.92, 1.0) * star;
	// the moon and its halo
	vec3 md = normalize(vec3(-0.55, 0.42, -0.72));
	float dm = dot(d, md);
	col += vec3(1.0, 0.8, 0.5) * smoothstep(0.96, 1.0, dm) * 0.35;
	col = mix(col, vec3(1.0, 0.93, 0.78), smoothstep(0.9965, 0.9975, dm));
	COLOR = col;
}
"""


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# --- environment: an Egyptian night - stars, a big moon, glowing horizon, pyramids on the dunes
	var sky_sh := Shader.new()
	sky_sh.code = SKY_CODE
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_sh
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color("#c4552f")
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# --- lights: warm key, cool rim, coloured accents
	var key := DirectionalLight3D.new()
	key.light_energy = 1.15
	key.light_color = Color(1.0, 0.88, 0.7)
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 30.0
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.7
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.rotation_degrees = Vector3(-20, 150, 0)
	vp.add_child(rim)
	for cfg in [[Vector3(-5.5, 2.2, -3.0), Color("#18c6c0")], [Vector3(5.5, 2.0, -3.5), Color("#ff6a2a")], [Vector3(0.0, 3.5, 6.0), Color("#ffc94a")]]:
		var ol := OmniLight3D.new()
		ol.position = cfg[0]
		ol.light_color = cfg[1]
		ol.light_energy = 1.1
		ol.omni_range = 11.0
		vp.add_child(ol)
	# --- turntable: dark polished disc, gold inlay rings, a glowing rim that breathes
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.2
	cyl.bottom_radius = 5.4
	cyl.height = 0.22
	cyl.radial_segments = 64
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#0e1118")
	fm.roughness = 0.22
	fm.metallic = 0.75
	cyl.material = fm
	floor_mi.mesh = cyl
	floor_mi.position.y = -0.11
	vp.add_child(floor_mi)
	var gold_m := StandardMaterial3D.new()
	gold_m.albedo_color = Color("#d9a521")
	gold_m.metallic = 0.9
	gold_m.roughness = 0.25
	for r in [1.9, 3.3, 4.5]:
		var t2 := TorusMesh.new()
		t2.inner_radius = r - 0.025
		t2.outer_radius = r + 0.025
		t2.rings = 64
		t2.ring_segments = 4
		t2.material = gold_m
		var tmi := MeshInstance3D.new()
		tmi.mesh = t2
		tmi.scale.y = 0.2
		tmi.position.y = 0.012
		vp.add_child(tmi)
	for k in 24:                                       # radial gold ticks
		var a2 := TAU * k / 24.0
		var tick := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.02, 0.6 if k % 2 == 0 else 0.3)
		bm.material = gold_m
		tick.mesh = bm
		tick.position = Vector3(cos(a2) * 4.9, 0.01, sin(a2) * 4.9)
		tick.rotation.y = -a2 + PI * 0.5
		vp.add_child(tick)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 5.2
	tor.outer_radius = 5.42
	tor.rings = 64
	tor.ring_segments = 8
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color("#FFC107")
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color("#FFB300")
	_ring_mat.emission_energy_multiplier = 2.2
	tor.material = _ring_mat
	ring.mesh = tor
	ring.scale.y = 0.35
	ring.position.y = 0.02
	vp.add_child(ring)
	# --- the dunes around the turntable fade into the haze; the Giza pyramids stand on the horizon
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#1a1420")
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.23
	vp.add_child(ground)
	var sil := StandardMaterial3D.new()
	sil.albedo_color = Color("#1c1224")
	sil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for pz in [[Vector3(-70, 0, -135), 44.0, 40.0], [Vector3(-26, 0, -150), 56.0, 52.0], [Vector3(30, 0, -140), 28.0, 26.0], [Vector3(150, 0, -60), 40.0, 36.0], [Vector3(-140, 0, 40), 36.0, 32.0]]:
		var py := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = float(pz[1])
		cm.height = float(pz[2])
		cm.radial_segments = 4
		cm.rings = 1
		cm.material = sil
		py.mesh = cm
		py.position = (pz[0] as Vector3) + Vector3(0, float(pz[2]) * 0.5 - 0.2, 0)
		py.rotation.y = PI * 0.25
		vp.add_child(py)
	for k in 14:                                       # palm-tree silhouettes
		var ang := TAU * (k + 0.3) / 14.0
		var rad := 62.0 + 25.0 * fmod(k * 0.618, 1.0)
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.25
		tm.bottom_radius = 0.4
		tm.height = 9.0
		tm.radial_segments = 5
		tm.material = sil
		trunk.mesh = tm
		trunk.position = Vector3(cos(ang) * rad, 4.3, sin(ang) * rad)
		vp.add_child(trunk)
		var crown := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 3.0
		sm.height = 2.4
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = sil
		crown.mesh = sm
		crown.position = trunk.position + Vector3(0, 4.8, 0)
		vp.add_child(crown)
	# --- floating golden sparkles
	var parts := GPUParticles3D.new()
	parts.amount = 90
	parts.lifetime = 7.0
	parts.preprocess = 7.0
	parts.position = Vector3(0, 0.1, 0)
	parts.visibility_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 10, 16))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_radius = 4.6
	pmat.emission_ring_inner_radius = 0.6
	pmat.emission_ring_height = 0.2
	pmat.emission_ring_axis = Vector3.UP
	pmat.direction = Vector3.UP
	pmat.spread = 12.0
	pmat.initial_velocity_min = 0.25
	pmat.initial_velocity_max = 0.7
	pmat.gravity = Vector3(0, 0.05, 0)
	pmat.scale_min = 0.25
	pmat.scale_max = 0.95
	pmat.color = Color(1.0, 0.82, 0.35, 0.9)
	parts.process_material = pmat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = _soft_dot(32)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.vertex_color_use_as_albedo = true
	qmat.albedo_color = Color(1.0, 0.85, 0.4)
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 0.8, 0.3)
	qmat.emission_energy_multiplier = 3.0
	qm.material = qmat
	parts.draw_pass_1 = qm
	vp.add_child(parts)
	# --- crossing stage beams (they sway slowly) + an expanding flash ring used when the vehicle changes
	var beam_sh := Shader.new()
	beam_sh.code = load("res://shaders/beam.gdshader").code
	for cfg in [[Vector3(-3.2, 0.0, -2.0), Color("#ffd27a"), 0.0], [Vector3(3.4, 0.0, -2.6), Color("#6fe3ff"), 1.7], [Vector3(0.2, 0.0, 4.2), Color("#ff9a5a"), 3.1]]:
		var pivot := Node3D.new()
		pivot.position = Vector3(cfg[0].x, 7.5, cfg[0].z)
		var cone := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.08
		cm2.bottom_radius = 1.5
		cm2.height = 7.6
		cm2.radial_segments = 20
		cm2.rings = 1
		var bmat := ShaderMaterial.new()
		bmat.shader = beam_sh
		bmat.set_shader_parameter("tint", cfg[1])
		cm2.material = bmat
		cone.mesh = cm2
		cone.position.y = -3.8
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		vp.add_child(pivot)
		_beams.append([pivot, cfg[2], cfg[0]])
	_flash = MeshInstance3D.new()
	var ft := TorusMesh.new()
	ft.inner_radius = 0.95
	ft.outer_radius = 1.0
	ft.rings = 48
	ft.ring_segments = 6
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(1, 0.85, 0.4, 0.0)
	ft.material = _flash_mat
	_flash.mesh = ft
	_flash.scale = Vector3(1, 0.3, 1)
	_flash.position.y = 0.05
	vp.add_child(_flash)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	_update_cam()


func _soft_dot(n: int) -> ImageTexture:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := (Vector2(x + 0.5, y + 0.5) - Vector2(n, n) * 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## A golden ring flies outwards from the turntable (the car was just swapped).
func pulse() -> void:
	if _flash == null:
		return
	_flash.scale = Vector3(1.0, 0.3, 1.0)
	_flash_mat.albedo_color.a = 0.9
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_flash, "scale", Vector3(5.6, 0.3, 5.6), 0.7)
	t.tween_property(_flash_mat, "albedo_color:a", 0.0, 0.7)
	if _pivot:
		_pivot.scale = Vector3.ONE * 0.86
		create_tween().tween_property(_pivot, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows a vehicle model (a VehicleDefs entry) with a look (see VehicleVisual.apply_look).
func set_vehicle(model: Dictionary, look: Dictionary, driver: Dictionary) -> void:
	if _model.get("id", "") != model.get("id", "x") or visual == null:
		var first := visual == null
		_model = model
		for c in _pivot.get_children():
			c.queue_free()
		visual = VehicleVisual.new()
		_pivot.add_child(visual)
		visual.build(model["glb"], look["body"], driver, false)
		visual.set_glow(3.2)                                 # head / tail lamps shine on the stage
		if not first:
			pulse()
		var meta: Dictionary = ModelMeta.DATA[model["glb"]]
		var bmin: Vector3 = meta["bmin"]
		var bmax: Vector3 = meta["bmax"]
		var size := bmax - bmin
		_focus = Vector3((bmin.x + bmax.x) * 0.5, bmax.y * 0.42, (bmin.z + bmax.z) * 0.5)
		_dist = maxf(size.z, size.y * 1.8) * 2.0 + 1.6
	visual.apply_look(look)
	_update_cam()


func set_look(look: Dictionary) -> void:
	if visual:
		visual.apply_look(look)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		yaw -= (event as InputEventMouseMotion).relative.x * 0.009
		pitch = clampf(pitch + (event as InputEventMouseMotion).relative.y * 0.005, deg_to_rad(-4.0), deg_to_rad(40.0))
		_idle = 0.0
	elif event is InputEventScreenDrag:
		yaw -= (event as InputEventScreenDrag).relative.x * 0.009
		pitch = clampf(pitch + (event as InputEventScreenDrag).relative.y * 0.005, deg_to_rad(-4.0), deg_to_rad(40.0))
		_idle = 0.0


func _process(dt: float) -> void:
	_t += dt
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 2.0 + 0.9 * sin(_t * 1.8)
	_bob += dt
	for b in _beams:
		var pv: Node3D = b[0]
		pv.rotation = Vector3(sin(_t * 0.55 + float(b[1])) * 0.18, 0.0, cos(_t * 0.43 + float(b[1])) * 0.22)
	if _pivot:
		_pivot.position.y = sin(_bob * 1.6) * 0.012                          # the car breathes on its suspension
		_pivot.rotation.z = sin(_bob * 1.1) * 0.0035
		_pivot.rotation.x = sin(_bob * 0.8 + 1.0) * 0.0025
	if cam:
		cam.fov = 38.0 + sin(_t * 0.35) * 0.9
	_idle += dt
	if auto_spin and _idle > 2.5:
		yaw += dt * deg_to_rad(14.0)
	_update_cam()


func _update_cam() -> void:
	if cam == null:
		return
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = _focus + dir * _dist
	cam.look_at(_focus, Vector3.UP)
	# slide the picture sideways: aim at a point to the LEFT of the car so the car appears on the right
	if shift != 0.0:
		var right := cam.global_transform.basis.x
		cam.look_at(_focus - right * (_dist * 0.42 * shift), Vector3.UP)
