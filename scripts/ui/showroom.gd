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
var _model: Dictionary = {}


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# --- environment: warm dusk studio
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#27324d")
	sky_mat.sky_horizon_color = Color("#b9824f")
	sky_mat.ground_horizon_color = Color("#6b4a30")
	sky_mat.ground_bottom_color = Color("#1b130d")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# --- lights
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.92, 0.8)
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 30.0
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.55
	rim.light_color = Color(0.6, 0.75, 1.0)
	rim.rotation_degrees = Vector3(-20, 150, 0)
	vp.add_child(rim)
	# --- turntable floor
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.2
	cyl.bottom_radius = 5.2
	cyl.height = 0.12
	cyl.radial_segments = 48
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#2a2724")
	fm.roughness = 0.55
	fm.metallic = 0.25
	cyl.material = fm
	floor_mi.mesh = cyl
	floor_mi.position.y = -0.06
	vp.add_child(floor_mi)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 5.05
	tor.outer_radius = 5.2
	tor.rings = 48
	tor.ring_segments = 6
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("#FFC107")
	rm.emission_enabled = true
	rm.emission = Color("#FFB300")
	rm.emission_energy_multiplier = 1.6
	tor.material = rm
	ring.mesh = tor
	ring.scale.y = 0.35
	ring.position.y = 0.0
	vp.add_child(ring)
	# --- the ground around the turntable fades into darkness
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#15110d")
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.13
	vp.add_child(ground)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	_update_cam()


## Shows a vehicle model (a VehicleDefs entry) with a look (see VehicleVisual.apply_look).
func set_vehicle(model: Dictionary, look: Dictionary, driver: Dictionary) -> void:
	if _model.get("id", "") != model.get("id", "x") or visual == null:
		_model = model
		for c in _pivot.get_children():
			c.queue_free()
		visual = VehicleVisual.new()
		_pivot.add_child(visual)
		visual.build(model["glb"], look["body"], driver, false)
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
