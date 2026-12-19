class_name Transit
extends Node3D
## Bus / microbus infrastructure: ONE terminal ("mawqef") per city (two in Cairo) and bus stops on the pavements.
## Everything is real geometry on the pavement edge: a shelter, a sign with Arabic + English text and a small crowd of
## people waiting (they get fewer when you take them on board).  Data lives in `terminals` / `stops`:
##   {district, pos (kerb point), n (outward normal, towards the road), waiting, figs, label, kind}

const MAX_FIGS := 7

var terminals: Array = []
var stops: Array = []
var _fig_meshes: Array[Mesh] = []
var _font: Font
var _t := 0.0
var _mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D


func lin(c: Color) -> Color:
	return c.srgb_to_linear()


## districts: Gameplay.districts; blocks / bd / bh: the flat block lists (centre, district index, platform half size)
func build(districts: Array, blocks: Array[Vector3], bd: Array[int], bh: Array[float]) -> void:
	_font = load("res://assets/ui/fonts/DejaVuSans-Bold.ttf")
	for kind in 3:
		for sk in 2:
			_fig_meshes.append(PedestrianMeshes.build(kind, PedestrianMeshes.SKIN[(kind * 2 + sk) % PedestrianMeshes.SKIN.size()]))
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.85
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.vertex_color_use_as_albedo = true
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1, 0.9, 0.6)
	_glow_mat.emission_energy_multiplier = 0.7
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for di in districts.size():
		var bis: Array[int] = []
		var cen := Vector3.ZERO
		for bi in blocks.size():
			if bd[bi] == di:
				bis.append(bi)
				cen += blocks[bi]
		if bis.is_empty():
			continue
		cen /= float(bis.size())
		var used: Array[int] = []
		var n_term := 2 if bis.size() > 20 else 1
		# terminal 1 = the block nearest the centre; terminal 2 (big city) = far from it
		var t1 := bis[0]
		var bdst := 1e12
		for bi in bis:
			var d := (blocks[bi] - cen).length()
			if d < bdst:
				bdst = d
				t1 = bi
		used.append(t1)
		_add_item("terminal", di, districts[di], blocks[t1], bh[t1], rng, districts)
		if n_term == 2:
			var t2 := t1
			var far := -1.0
			for bi in bis:
				var d := (blocks[bi] - blocks[t1]).length()
				if d > far and d < 420.0:
					far = d
					t2 = bi
			used.append(t2)
			_add_item("terminal", di, districts[di], blocks[t2], bh[t2], rng, districts)
		# stops: farthest-point sampling
		var n_stops := maxi(3, bis.size() / 9)
		for k in n_stops:
			var best := -1
			var bestd := -1.0
			for bi in bis:
				if used.has(bi):
					continue
				var md := 1e12
				for u in used:
					md = minf(md, (blocks[bi] - blocks[u]).length())
				if md > bestd:
					bestd = md
					best = bi
			if best < 0:
				break
			used.append(best)
			_add_item("stop", di, districts[di], blocks[best], bh[best], rng, districts)


func _add_item(kind: String, di: int, dist: Dictionary, bc: Vector3, half: float, rng: RandomNumberGenerator, districts: Array) -> void:
	var side := rng.randi() % 4
	var nrm: Vector3
	var h := half - 0.55
	var t := rng.randf_range(-half * 0.25, half * 0.25)
	var p: Vector3
	match side:
		0:
			nrm = Vector3(0, 0, -1)
			p = bc + Vector3(t, 0, -h)
		1:
			nrm = Vector3(0, 0, 1)
			p = bc + Vector3(t, 0, h)
		2:
			nrm = Vector3(-1, 0, 0)
			p = bc + Vector3(-h, 0, t)
		_:
			nrm = Vector3(1, 0, 0)
			p = bc + Vector3(h, 0, t)
	p.y = GameConfig.CURB_H
	var item := {"kind": kind, "district": di, "pos": p, "n": nrm, "waiting": rng.randi_range(6, 30) if kind == "terminal" else rng.randi_range(0, 14), "figs": [], "label": null, "name_en": "", "name_ar": ""}
	var idx_in_kind := (terminals.size() if kind == "terminal" else stops.size()) + 1
	item["name_en"] = ("%s Terminal %d" % [dist["name"], idx_in_kind]) if kind == "terminal" else ("%s Stop %d" % [dist["name"], idx_in_kind])
	item["name_ar"] = ("موقف %s" % dist["ar"]) if kind == "terminal" else ("محطة %s" % dist["ar"])
	_build_visual(item, rng)
	if kind == "terminal":
		terminals.append(item)
	else:
		stops.append(item)


func _build_visual(item: Dictionary, rng: RandomNumberGenerator) -> void:
	var is_term: bool = item["kind"] == "terminal"
	var nrm: Vector3 = item["n"]
	var yaw := atan2(nrm.x, nrm.z)                                   # local +Z = towards the road
	var frame := Transform3D(Basis(Vector3.UP, yaw), item["pos"])
	var holder := Node3D.new()
	holder.transform = frame
	add_child(holder)
	var mb := MeshBuilder.new()
	var gb := MeshBuilder.new()
	var roof_col := lin(Color("c62828")) if is_term else lin(Color("1565c0"))
	var white := lin(Color("eceff1"))
	var steel := lin(Color("546e7a"))
	var glass := lin(Color("5f8fa6"))
	var wood := lin(Color("8d6e4a"))
	var half_w := 7.5 if is_term else 2.5
	var depth := 3.6 if is_term else 2.4
	var roof_y := 3.7 if is_term else 2.7
	# roof + stripe, back glass wall, pillars, benches
	mb.box(Vector3(-half_w, roof_y, -depth), Vector3(half_w, roof_y + 0.18, -0.15), white)
	mb.box(Vector3(-half_w - 0.1, roof_y + 0.18, -depth - 0.05), Vector3(half_w + 0.1, roof_y + 0.4, -depth + 0.25), roof_col)
	mb.box(Vector3(-half_w - 0.1, roof_y - 0.02, -0.35), Vector3(half_w + 0.1, roof_y + 0.26, -0.15), roof_col)
	mb.box(Vector3(-half_w, 0.25, -depth - 0.02), Vector3(half_w, roof_y, -depth + 0.1), glass)
	var px := -half_w + 0.3
	var step := 4.5 if is_term else 4.4
	while px <= half_w - 0.2:
		mb.cylinder(Vector3(px, 0.0, -0.45), 0.08, 0.08, roof_y, 6, steel)
		px += step
	var nb := 3 if is_term else 1
	for k in nb:
		var bx := (k - (nb - 1) * 0.5) * 4.2
		mb.box(Vector3(bx - 1.6, 0.42, -depth + 0.45), Vector3(bx + 1.6, 0.52, -depth + 1.0), wood)
		mb.box(Vector3(bx - 1.5, 0.0, -depth + 0.55), Vector3(bx - 1.35, 0.42, -depth + 0.9), steel)
		mb.box(Vector3(bx + 1.35, 0.0, -depth + 0.55), Vector3(bx + 1.5, 0.42, -depth + 0.9), steel)
	# sign pole with a glowing plate
	var sx := (half_w + 0.8) if is_term else 3.0
	var pole_h := 6.2 if is_term else 3.6
	mb.cylinder(Vector3(sx, 0.0, -0.7), 0.09, 0.09, pole_h, 6, steel)
	var plate_w := 1.5 if is_term else 0.7
	var plate_h := 1.6 if is_term else 0.9
	gb.box(Vector3(sx - plate_w, pole_h - plate_h, -0.8), Vector3(sx + plate_w, pole_h, -0.62), lin(Color("ffc107")) if is_term else lin(Color("2196f3")))
	# painted bay on the road in front of the shelter (a long white rectangle)
	var bay_l := 12.0 if is_term else 6.0
	var lw := 0.14
	var bz0 := 1.2
	var bz1 := 4.4
	for z in [bz0, bz1]:
		mb.box(Vector3(-bay_l * 0.5, -GameConfig.CURB_H + 0.02, z), Vector3(bay_l * 0.5, -GameConfig.CURB_H + 0.02 + 0.03, z + lw), white)
	for x in [-bay_l * 0.5, bay_l * 0.5 - lw]:
		mb.box(Vector3(x, -GameConfig.CURB_H + 0.02, bz0), Vector3(x + lw, -GameConfig.CURB_H + 0.02 + 0.03, bz1 + lw), white)
	var mesh := ArrayMesh.new()
	mb.append_to(mesh, _mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 700.0
	holder.add_child(mi)
	var gmesh := ArrayMesh.new()
	gb.append_to(gmesh, _glow_mat)
	var gi := MeshInstance3D.new()
	gi.mesh = gmesh
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.visibility_range_end = 700.0
	holder.add_child(gi)
	# text on the plate + a small "waiting" counter above the shelter
	var plate := Label3D.new()
	plate.text = ("P\nموقف" if is_term else "BUS\nمحطة")
	plate.font = _font
	plate.font_size = 120
	plate.pixel_size = 0.0075 if is_term else 0.0055
	plate.outline_size = 8
	plate.modulate = Color(0.1, 0.06, 0.0) if is_term else Color(1, 1, 1)
	plate.outline_modulate = Color(1, 1, 1, 0.0)
	plate.position = Vector3(sx, pole_h - plate_h * 0.5, -0.5)
	plate.visibility_range_end = 400.0
	holder.add_child(plate)
	plate = plate.duplicate()
	plate.position.z = -0.9
	plate.rotation.y = PI
	holder.add_child(plate)
	var lbl := Label3D.new()
	lbl.font = _font
	lbl.font_size = 96
	lbl.pixel_size = 0.0065
	lbl.outline_size = 12
	lbl.modulate = Color(1, 0.95, 0.7)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.position = Vector3(0, roof_y + 1.3, -1.5)
	lbl.visibility_range_end = 160.0
	holder.add_child(lbl)
	item["label"] = lbl
	# the crowd
	var yaw_fig := atan2(-nrm.x, -nrm.z)
	for i in MAX_FIGS:
		var fx := (i - (MAX_FIGS - 1) * 0.5) * (half_w * 2.0 - 1.5) / float(MAX_FIGS - 1)
		var fz := -depth + 1.7 + rng.randf_range(-0.2, 0.2)
		var fi := MeshInstance3D.new()
		fi.mesh = _fig_meshes[rng.randi() % _fig_meshes.size()]
		fi.transform = Transform3D(Basis(Vector3.UP, PI + rng.randf_range(-0.5, 0.5)), Vector3(fx, 0.0, fz))
		fi.visibility_range_end = 150.0
		holder.add_child(fi)
		(item["figs"] as Array).append(fi)
	_refresh(item)


func _refresh(item: Dictionary) -> void:
	var w := int(item["waiting"])
	var shown := mini(MAX_FIGS, int(ceil(float(w) / (3.0 if item["kind"] == "terminal" else 2.0))))
	for i in (item["figs"] as Array).size():
		((item["figs"] as Array)[i] as Node3D).visible = i < shown
	var lbl: Label3D = item["label"]
	if lbl:
		lbl.text = "%s\n%d waiting | %d منتظر" % [item["name_ar"], w, w]


func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0:
		return
	_t = 0.0
	for it in terminals:
		if int(it["waiting"]) < 70 and randf() < 0.8:
			it["waiting"] = int(it["waiting"]) + 1
			_refresh(it)
	for it in stops:
		if int(it["waiting"]) < 25 and randf() < 0.4:
			it["waiting"] = int(it["waiting"]) + 1
			_refresh(it)


func take(item: Dictionary, n: int) -> int:
	var k := mini(n, int(item["waiting"]))
	item["waiting"] = int(item["waiting"]) - k
	_refresh(item)
	return k


func give(item: Dictionary, n: int) -> void:
	item["waiting"] = int(item["waiting"]) + n
	_refresh(item)


func nearest_terminal(pos: Vector3, district: int = -1) -> int:
	var best := -1
	var bd := 1e12
	for i in terminals.size():
		if district >= 0 and int(terminals[i]["district"]) != district:
			continue
		var p: Vector3 = terminals[i]["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < bd:
			bd = d
			best = i
	return best


## Three stops of one city in a sensible order, starting near `from`.
func pick_loop(district: int, from: Vector3, n: int) -> Array:
	var pool: Array[int] = []
	for i in stops.size():
		if int(stops[i]["district"]) == district:
			pool.append(i)
	var out: Array = []
	var cur := from
	for k in mini(n, pool.size()):
		var best := -1
		var bd := 1e12
		for i in pool:
			if out.has(i):
				continue
			var p: Vector3 = stops[i]["pos"]
			var d := Vector2(p.x - cur.x, p.z - cur.z).length()
			if d < bd and d > 40.0:
				bd = d
				best = i
		if best < 0:
			break
		out.append(best)
		cur = stops[best]["pos"]
	return out
