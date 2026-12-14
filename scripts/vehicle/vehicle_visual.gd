class_name VehicleVisual
extends Node3D
## Loads one of the ORIGINAL vehicle models (exported from the Flutter game's 3D kit, assets/models/*.glb),
## paints it with the player's chosen colour + the driver's skin / shirt / hat colours and animates the wheels.
## Wheels are split into  pivot (suspension height + steering)  ->  spinner (rolling)  ->  mesh.

var _pivots: Array[Node3D] = []
var _spinners: Array[Node3D] = []
var _rest: Array[Vector3] = []
var _headlights: Array[SpotLight3D] = []
var _body: MeshInstance3D
var _mats: Dictionary = {}          # material name -> Array[StandardMaterial3D] (our private copies)
var model_id: String = ""


func build(glb_name: String, tint: Color, driver: Dictionary) -> void:
	model_id = glb_name
	var ps: PackedScene = load("res://assets/models/%s.glb" % glb_name)
	var root: Node3D = ps.instantiate()
	add_child(root)
	_body = root.get_node_or_null("Body") as MeshInstance3D
	var wheel_nodes: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("Wheel_"):
			wheel_nodes.append(c)
	wheel_nodes.sort_custom(func(a, b): return int(String(a.name).substr(6)) < int(String(b.name).substr(6)))
	for wn in wheel_nodes:
		var pivot := Node3D.new()
		pivot.name = "Pivot_" + String(wn.name)
		var spin := Node3D.new()
		spin.name = "Spin"
		root.add_child(pivot)
		pivot.position = wn.position
		pivot.add_child(spin)
		wn.get_parent().remove_child(wn)
		spin.add_child(wn)
		wn.position = Vector3.ZERO
		_pivots.append(pivot)
		_spinners.append(spin)
		_rest.append(pivot.position)
		_paint(wn, tint, driver)
	if _body:
		_paint(_body, tint, driver)
		_body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# headlights (off by day)
	for sx in [-0.28, 0.28]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(sx, 0.8, -2.1)
		sl.rotation_degrees = Vector3(-6, 0, 0)
		sl.spot_range = 45.0
		sl.spot_angle = 32.0
		sl.spot_attenuation = 0.9
		sl.light_energy = 6.0
		sl.light_color = Color(1.0, 0.95, 0.82)
		sl.shadow_enabled = false
		sl.visible = false
		add_child(sl)
		_headlights.append(sl)


func set_headlights(on: bool) -> void:
	for l in _headlights:
		l.visible = on


func set_tint(tint: Color) -> void:
	for m in _mats.get("body", []):
		m.albedo_color = tint


func set_wheel(i: int, travel: float, steer: float, spin: float) -> void:
	if i >= _pivots.size():
		return
	_pivots[i].position = _rest[i] + Vector3(0, travel, 0)
	_pivots[i].rotation.y = steer
	_spinners[i].rotation.x = spin


func _paint(mi: MeshInstance3D, tint: Color, driver: Dictionary) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		var src := mesh.surface_get_material(s)
		if not (src is StandardMaterial3D):
			continue
		var m: StandardMaterial3D = src.duplicate()
		var nm := String(src.resource_name)
		match nm:
			"body":
				m.albedo_color = tint
				m.roughness = 0.34
				m.metallic = 0.18
			"skin":
				m.albedo_color = VehicleDefs.argb(driver["skin"])
			"shirt":
				m.albedo_color = VehicleDefs.argb(driver["shirt"])
			"hat":
				m.albedo_color = VehicleDefs.argb(driver["hat"])
			"glass":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.roughness = 0.04
				m.metallic_specular = 0.9
			_:
				if nm.begins_with("light"):
					m.emission_energy_multiplier = 1.6
		mi.set_surface_override_material(s, m)
		if not _mats.has(nm):
			_mats[nm] = []
		_mats[nm].append(m)
