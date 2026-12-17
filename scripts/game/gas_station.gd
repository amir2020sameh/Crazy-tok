class_name GasStation
extends RefCounted
## Two gas stations on the main avenue (one on each side, in the lane you naturally drive in):
## pump island + pumps + striped canopy + a tall "FUEL" sign you can see from far away.
## Stop in the marked lane next to the pumps (below ~9 km/h) and the tank fills automatically; you pay the pump price.
## Each station is described by a Dictionary: {pos, zone (Rect2 in x/z), tow_pos, tow_yaw, name}.

static func build(city: CityGenerator, parent: Node3D) -> Array:
	var out: Array = []
	var g: int = GameConfig.GRID_HALF
	var body := StaticBody3D.new()
	body.name = "GasStations"
	body.set_meta("grip", 0.95)
	parent.add_child(body)
	var mb := MeshBuilder.new()
	var sign_mb := MeshBuilder.new()
	var red := Color(0.78, 0.12, 0.10)
	var white := Color(0.93, 0.92, 0.88)
	var conc := Color(0.62, 0.60, 0.56)
	var dark := Color(0.16, 0.17, 0.19)
	# station 1: east of the roundabout, south side of the avenue (eastbound lane, z > 0)
	# station 2: west of the roundabout, north side of the avenue (westbound lane, z < 0)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var i0 := g if k == 0 else g - 1                 # segment between line i0 and i0 + 1
		var a0: float = city.line_c[i0] + city.line_w[i0] * 0.5
		var a1: float = city.line_c[i0 + 1] - city.line_w[i0 + 1] * 0.5
		var cx := (a0 + a1) * 0.5
		var half_w: float = city.line_w[g] * 0.5            # 8 m: kerb of the avenue
		var z_in: float = half_w - 1.4                       # island inner edge
		# --- pump island
		var zs := [minf(s * z_in, s * half_w), maxf(s * z_in, s * half_w)]
		mb.box(Vector3(cx - 7.5, 0.0, zs[0]), Vector3(cx + 7.5, 0.22, zs[1]), conc)
		_box_collider(body, Vector3(cx, 0.11, s * (z_in + half_w) * 0.5), Vector3(15.0, 0.22, 1.4))
		# --- pumps
		var zc := s * (z_in + half_w) * 0.5
		for px in [cx - 3.0, cx + 3.0]:
			mb.box(Vector3(px - 0.28, 0.22, zc - 0.25), Vector3(px + 0.28, 1.55, zc + 0.25), red)
			mb.box(Vector3(px - 0.22, 1.0, zc - 0.27), Vector3(px + 0.22, 1.35, zc + 0.27), dark)      # display
			mb.box(Vector3(px - 0.30, 1.55, zc - 0.27), Vector3(px + 0.30, 1.65, zc + 0.27), white)
			_box_collider(body, Vector3(px, 0.9, zc), Vector3(0.6, 1.4, 0.55))
		# --- canopy: two poles on the island + slab + red front edge
		for px in [cx - 6.5, cx + 6.5]:
			mb.cylinder(Vector3(px, 0.22, zc), 0.15, 0.15, 4.4, 8, white)
			_cyl_collider(body, Vector3(px, 2.4, zc), 0.18, 4.4)
		var zlo := minf(s * (z_in - 4.2), s * (half_w + 1.0))
		var zhi := maxf(s * (z_in - 4.2), s * (half_w + 1.0))
		mb.box(Vector3(cx - 8.5, 4.6, zlo), Vector3(cx + 8.5, 5.05, zhi), white)
		mb.box(Vector3(cx - 8.6, 4.5, zlo - 0.05), Vector3(cx + 8.6, 5.35, zlo + 0.18), red)
		mb.box(Vector3(cx - 8.6, 4.5, zhi - 0.18), Vector3(cx + 8.6, 5.35, zhi + 0.05), red)
		# --- sign pylon on the pavement + glowing sign
		var sx := cx - 9.6
		var sz := s * (half_w + 0.7)
		mb.cylinder(Vector3(sx, 0.2, sz), 0.12, 0.12, 8.0, 8, dark)
		_cyl_collider(body, Vector3(sx, 4.2, sz), 0.14, 8.0)
		sign_mb.box(Vector3(sx - 1.4, 7.5, sz - 0.14), Vector3(sx + 1.4, 9.1, sz + 0.14), Color(1.0, 0.82, 0.12))
		sign_mb.box(Vector3(sx - 1.25, 7.65, sz - 0.16), Vector3(sx + 1.25, 8.95, sz + 0.16), Color(0.75, 0.10, 0.08))
		var lbl := Label3D.new()
		lbl.text = "FUEL"
		lbl.font_size = 140
		lbl.pixel_size = 0.0075
		lbl.outline_size = 10
		lbl.modulate = Color(1, 0.95, 0.75)
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lbl.position = Vector3(sx, 8.3, sz)
		lbl.no_depth_test = false
		parent.add_child(lbl)
		# refuel zone = the lane next to the island
		var lane_a := z_in - 3.8
		var lane_b := z_in - 0.3
		var zone := Rect2(cx - 8.0, minf(s * lane_a, s * lane_b), 16.0, lane_b - lane_a)
		out.append({
			"name": "Gas station %d" % (k + 1),
			"pos": Vector3(cx, 0.0, s * (z_in - 2.1)),
			"zone": zone,
			"tow_pos": Vector3(cx - 14.0, 0.45, s * (z_in - 2.12)),
			"tow_yaw": -PI * 0.5 if s > 0.0 else PI * 0.5,       # eastbound / westbound
		})
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	var mesh := ArrayMesh.new()
	mb.append_to(mesh, mat)
	var mi := MeshInstance3D.new()
	mi.name = "GasStationMesh"
	mi.mesh = mesh
	parent.add_child(mi)
	var smat := StandardMaterial3D.new()
	smat.vertex_color_use_as_albedo = true
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.8, 0.3)
	smat.emission_energy_multiplier = 0.6
	var smesh := ArrayMesh.new()
	sign_mb.append_to(smesh, smat)
	var smi := MeshInstance3D.new()
	smi.name = "GasStationSigns"
	smi.mesh = smesh
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(smi)
	return out


static func _box_collider(body: StaticBody3D, c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = c
	body.add_child(cs)


static func _cyl_collider(body: StaticBody3D, c: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = c
	body.add_child(cs)
