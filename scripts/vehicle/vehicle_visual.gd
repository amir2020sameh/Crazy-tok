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
var kind: String = "three"
var look: Dictionary = {}
var _accent_orig: Array[Color] = []
var _glass_orig: Array[Color] = []
var _rim_mats: Array[StandardMaterial3D] = []
var _rim_orig: Array[Color] = []
var _acc_root: Node3D
var _acc_body_mats: Array[StandardMaterial3D] = []   # accessory parts that follow the body colour (spoiler, delivery box)


func build(glb_name: String, tint: Color, driver: Dictionary, with_headlights: bool = true) -> void:
	model_id = glb_name
	var ps: PackedScene = load("res://assets/models/%s.glb" % glb_name)
	var scene_root: Node3D = ps.instantiate()
	add_child(scene_root)
	# the .glb scenes are  <file name> -> "Model" -> Body / Wheel_n ; older exports had Body / Wheel_n directly under the root
	var root: Node3D = scene_root.get_node_or_null("Model") as Node3D
	if root == null:
		root = scene_root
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
		for pair in _paint(wn, tint, driver):
			if pair[0] == "metal" or pair[0] == "chrome":
				_rim_mats.append(pair[1])
				_rim_orig.append((pair[1] as StandardMaterial3D).albedo_color)
	if _body:
		_paint(_body, tint, driver)
		_body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	kind = PaintDefs.kind_of(glb_name)
	for m in _mats.get("paint", []):
		_accent_orig.append((m as StandardMaterial3D).albedo_color)
	for m in _mats.get("glass", []):
		_glass_orig.append((m as StandardMaterial3D).albedo_color)
	# headlights (off by day).  Traffic vehicles skip the real spot lights (too expensive for 20+ cars on a phone)
	# and use the glow of their emissive lamp materials instead, see set_glow().
	for sx in ([-0.28, 0.28] if with_headlights else []):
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


## Brightness of the emissive head/tail lamp materials (night traffic).
func set_glow(energy: float) -> void:
	for k in _mats:
		if String(k).begins_with("light"):
			for m in _mats[k]:
				m.emission_energy_multiplier = energy


## Meshes further away than `r` metres are not drawn at all (saves draw calls for distant traffic).
func limit_range(r: float) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = r
		(mi as MeshInstance3D).visibility_range_end_margin = 20.0
		(mi as MeshInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


func set_tint(tint: Color) -> void:
	for m in _mats.get("body", []):
		m.albedo_color = tint


func set_wheel(i: int, travel: float, steer: float, spin: float) -> void:
	if i >= _pivots.size():
		return
	_pivots[i].position = _rest[i] + Vector3(0, travel, 0)
	_pivots[i].rotation.y = steer
	_spinners[i].rotation.x = spin


func _paint(mi: MeshInstance3D, tint: Color, driver: Dictionary) -> Array:
	var made := []
	var mesh := mi.mesh
	if mesh == null:
		return made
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
		made.append([nm, m])
	return made


# =====================================================================================================================
#  Garage look: paint (body / accent / finish) and accessories.  Everything below changes the real 3D materials and
#  meshes of the model - nothing is a picture.
# =====================================================================================================================

## look = {"body": Color, "accent": Color or null (= factory colour), "finish": "gloss"|"matte"|"metallic",
##         "acc": {accessory id: option id}}
func apply_look(new_look: Dictionary) -> void:
	look = new_look
	var body: Color = look.get("body", Color(PaintDefs.DEFAULT_BODY))
	var accent: Variant = look.get("accent", null)
	var fin := _finish(String(look.get("finish", "gloss")))
	for m in _mats.get("body", []):
		_set_paint(m, body, fin)
	var mats_paint: Array = _mats.get("paint", [])
	for i in mats_paint.size():
		var c: Color = accent if accent is Color else _accent_orig[i]
		_set_paint(mats_paint[i], c, fin)
	var acc: Dictionary = look.get("acc", {})
	_apply_tint(String(acc.get("tint", "none")))
	_apply_rims(String(acc.get("rims", "stock")))
	_build_accessories(acc, body, fin)


func _finish(id: String) -> Dictionary:
	for f in PaintDefs.FINISHES:
		if f["id"] == id:
			return f
	return PaintDefs.FINISHES[0]


func _set_paint(m: StandardMaterial3D, c: Color, fin: Dictionary) -> void:
	m.albedo_color = c
	m.roughness = fin["rough"]
	m.metallic = fin["metal"]
	m.metallic_specular = 0.5


func _apply_tint(opt: String) -> void:
	var gm: Array = _mats.get("glass", [])
	for i in gm.size():
		var m: StandardMaterial3D = gm[i]
		match opt:
			"light":
				m.albedo_color = Color(0.07, 0.09, 0.11, 0.62)
			"dark":
				m.albedo_color = Color(0.01, 0.01, 0.015, 0.93)
			_:
				m.albedo_color = _glass_orig[i]


const RIM_COLORS := {"silver": Color("#C9CED3"), "black": Color("#17181B"), "gold": Color("#D6A92B"), "red": Color("#D32F2F"), "blue": Color("#1E6FD9")}

func _apply_rims(opt: String) -> void:
	for i in _rim_mats.size():
		var m := _rim_mats[i]
		if opt == "stock" or not RIM_COLORS.has(opt):
			m.albedo_color = _rim_orig[i]
		else:
			m.albedo_color = RIM_COLORS[opt]
			m.metallic = 0.85
			m.roughness = 0.25


func _mk_mat(c: Color, emit: float = 0.0, rough: float = 0.5, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, sides: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Where accessories attach (metres, model space, forward = -Z).  Defaults come from the model's bounding box; the
## per-model table nudges the ones whose roof / boot lines differ.
const MOUNTS := {
	# roof_z: roof-bar position along z   roof_y: roof height    spoil_y/spoil_z: wing position    box_y/box_z: delivery box position
	"ape": {"roof_z": -0.55, "roof_y": 1.70}, "tuk": {"roof_z": -0.55, "roof_y": 1.69}, "koko": {"roof_z": -0.55, "roof_y": 1.69},
}

var _faces: PackedVector3Array = PackedVector3Array()

## Highest point of the body shell near (x, z), found by dropping a vertical ray through the body's triangles.
## (The models are low-poly with big flat triangles, so sampling vertices would miss most surfaces.)
func _top_at(x: float, z: float, rx: float = 0.25, rz: float = 0.3, fallback: float = 1.0) -> float:
	if _faces.is_empty() and _body and _body.mesh:
		_faces = _body.mesh.get_faces()
	var best := -1000.0
	for off in [Vector2.ZERO, Vector2(rx, 0), Vector2(-rx, 0), Vector2(0, rz), Vector2(0, -rz)]:
		best = maxf(best, _height_at(x + off.x, z + off.y))
	return best if best > -999.0 else fallback


func _height_at(px: float, pz: float) -> float:
	var best := -1000.0
	var n := _faces.size()
	var i := 0
	while i + 2 < n:
		var a := _faces[i]
		var b := _faces[i + 1]
		var c := _faces[i + 2]
		i += 3
		if (px < a.x and px < b.x and px < c.x) or (px > a.x and px > b.x and px > c.x):
			continue
		if (pz < a.z and pz < b.z and pz < c.z) or (pz > a.z and pz > b.z and pz > c.z):
			continue
		var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(d) < 1e-9:
			continue
		var w1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / d
		var w2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / d
		var w3 := 1.0 - w1 - w2
		if w1 < -0.001 or w2 < -0.001 or w3 < -0.001:
			continue
		var y := w1 * a.y + w2 * b.y + w3 * c.y
		if y > best:
			best = y
	return best


func _mount(key: String, fallback: float) -> float:
	var d: Dictionary = MOUNTS.get(model_id, {})
	return float(d.get(key, fallback))


func _build_accessories(acc: Dictionary, body: Color, fin: Dictionary) -> void:
	if _acc_root:
		_acc_root.queue_free()
	_acc_root = Node3D.new()
	_acc_root.name = "Accessories"
	add_child(_acc_root)
	_acc_body_mats.clear()
	var meta: Dictionary = ModelMeta.DATA[model_id]
	var bmin: Vector3 = meta["bmin"]
	var bmax: Vector3 = meta["bmax"]
	var half_w := (bmax.x - bmin.x) * 0.5
	var len := bmax.z - bmin.z

	if String(acc.get("roof_lights", "off")) == "on":
		var rz := _mount("roof_z", bmin.z + len * 0.36)
		var ry := _top_at(0.0, rz, half_w * 0.5, 0.2, bmax.y)
		var bar := Node3D.new()
		bar.position = Vector3(0, ry + 0.035, rz)
		_acc_root.add_child(bar)
		var w := minf(half_w * 1.5, 1.1)
		_add_box(bar, Vector3(w, 0.05, 0.16), Vector3.ZERO, _mk_mat(Color(0.05, 0.05, 0.06), 0.0, 0.4, 0.5))
		var n := 6
		for i in n:
			var x := (float(i) / (n - 1) - 0.5) * (w - 0.14)
			_add_box(bar, Vector3(0.1, 0.07, 0.17), Vector3(x, 0.035, -0.005), _mk_mat(Color(1.0, 0.92, 0.7), 2.4))

	if String(acc.get("spoiler", "off")) == "on":
		var sz := _mount("spoil_z", bmax.z - 0.32)
		var sy := _top_at(0.0, sz, half_w * 0.6, 0.25, bmax.y * 0.7) + 0.13
		var wm := _mk_mat(body, 0.0, fin["rough"], fin["metal"])
		_acc_body_mats.append(wm)
		var ww := half_w * 1.6
		_add_box(_acc_root, Vector3(ww, 0.05, 0.28), Vector3(0, sy, sz), wm, Vector3(-6, 0, 0))
		var dark := _mk_mat(Color(0.06, 0.06, 0.07), 0.0, 0.6)
		for sx in [-1.0, 1.0]:
			_add_box(_acc_root, Vector3(0.05, 0.16, 0.12), Vector3(sx * ww * 0.36, sy - 0.1, sz + 0.02), dark)
			_add_box(_acc_root, Vector3(0.04, 0.12, 0.30), Vector3(sx * ww * 0.5, sy + 0.02, sz), dark)

	if String(acc.get("rear_box", "off")) == "on":
		var bz := _mount("box_z", bmax.z - 0.30)
		var by := _top_at(0.0, bz, 0.15, 0.3, 0.8) + 0.25
		var bm := _mk_mat(body, 0.0, fin["rough"], fin["metal"])
		_acc_body_mats.append(bm)
		_add_box(_acc_root, Vector3(0.52, 0.46, 0.5), Vector3(0, by, bz), bm)
		_add_box(_acc_root, Vector3(0.53, 0.05, 0.51), Vector3(0, by + 0.1, bz), _mk_mat(Color(0.95, 0.95, 0.95), 0.0, 0.5))
		_add_box(_acc_root, Vector3(0.3, 0.03, 0.02), Vector3(0, by - 0.05, bz + 0.26), _mk_mat(Color(0.9, 0.1, 0.1), 1.2))

	var ug := String(acc.get("underglow", "off"))
	if ug != "off":
		var uc: Color = {"blue": Color(0.1, 0.45, 1.0), "red": Color(1.0, 0.1, 0.12), "green": Color(0.1, 1.0, 0.35), "purple": Color(0.65, 0.15, 1.0), "white": Color(0.95, 0.95, 1.0)}.get(ug, Color.WHITE)
		var um := _mk_mat(uc, 3.0)
		var ux := {"two": 0.2, "three": 0.5, "four": half_w - 0.12}[kind] as float
		var ulen := len * ({"two": 0.5, "three": 0.5, "four": 0.62}[kind] as float)
		for sx in [-1.0, 1.0]:
			_add_box(_acc_root, Vector3(0.05, 0.03, ulen), Vector3(sx * ux, 0.12, (bmin.z + bmax.z) * 0.5), um)
		if kind == "four":
			_add_box(_acc_root, Vector3(half_w * 1.5, 0.03, 0.05), Vector3(0, 0.12, bmin.z + 0.45), um)
			_add_box(_acc_root, Vector3(half_w * 1.5, 0.03, 0.05), Vector3(0, 0.12, bmax.z - 0.45), um)
		var ol := OmniLight3D.new()
		ol.light_color = uc
		ol.light_energy = 1.3
		ol.omni_range = 4.0
		ol.shadow_enabled = false
		ol.position = Vector3(0, 0.25, (bmin.z + bmax.z) * 0.5)
		_acc_root.add_child(ol)

	if String(acc.get("fanous", "off")) == "on":
		var fz := bmin.z + len * 0.30
		var fp := Vector3(0.0, _top_at(0.0, fz, 0.2, 0.25, bmax.y) - 0.3, fz)
		if kind == "two":
			fp = Vector3(0.0, 1.0, bmin.z + 0.32)
		elif kind == "three":
			fz = bmin.z + 0.62
			fp = Vector3(0.0, _top_at(0.0, fz, 0.25, 0.25, 1.5) - 0.16, fz)
		_acc_root.add_child(_make_fanous(fp))

	if String(acc.get("flag", "off")) == "on":
		var fx := half_w * 0.82
		var fz := bmax.z - 0.3
		if kind == "three":
			fx = half_w * 0.72
			fz = bmax.z - 0.35
		elif kind == "two":
			fx = 0.0
			fz = bmax.z - 0.2
		var fy := _top_at(fx, fz, 0.15, 0.2, 0.9)
		_acc_root.add_child(_make_flag(Vector3(fx, fy - 0.02, fz)))

	# the new accessories take the finish and body colour like the rest of the paint
	for m in _acc_body_mats:
		m.albedo_color = body


func _make_fanous(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var gold := _mk_mat(Color("#C99A2E"), 0.0, 0.3, 0.9)
	var glow := _mk_mat(Color("#FF7A1A"), 2.2)
	_add_cyl(n, 0.004, 0.004, 0.12, Vector3(0, 0.06, 0), gold, 6)                 # string
	_add_cyl(n, 0.03, 0.05, 0.03, Vector3(0, 0.0, 0), gold, 6)                    # top cap
	_add_cyl(n, 0.055, 0.055, 0.1, Vector3(0, -0.065, 0), glow, 6)                # glowing body
	_add_cyl(n, 0.05, 0.02, 0.03, Vector3(0, -0.13, 0), gold, 6)                  # bottom cap
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.55, 0.15)
	ol.light_energy = 0.4
	ol.omni_range = 1.2
	ol.position = Vector3(0, -0.065, 0)
	n.add_child(ol)
	return n


func _make_flag(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	_add_cyl(n, 0.008, 0.008, 0.62, Vector3(0, 0.31, 0), _mk_mat(Color(0.75, 0.75, 0.78), 0.0, 0.3, 0.9), 6)
	var fw := 0.3
	var fh := 0.06
	var cols := [Color("#CE1126"), Color("#FFFFFF"), Color("#000000")]
	for i in 3:
		_add_box(n, Vector3(0.008, fh, fw), Vector3(0, 0.58 - fh * (i + 0.5), fw * 0.5 + 0.012), _mk_mat(cols[i], 0.0, 0.9))
	_add_box(n, Vector3(0.01, 0.03, 0.03), Vector3(0.003, 0.58 - fh * 1.5, fw * 0.5 + 0.012), _mk_mat(Color("#C09B2D"), 0.0, 0.4, 0.8))
	return n
