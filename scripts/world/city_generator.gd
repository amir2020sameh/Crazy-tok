class_name CityGenerator
extends Node3D
## Builds the whole Stage 1 district at runtime (real 3D geometry + colliders, no sprites):
##   * a 6 x 6 block grid with two wide avenues, ordinary streets, junctions, zebra crossings, lane markings
##   * every block: bevelled painted curbs + sidewalk, perimeter buildings (4-9 floors, some towers, some
##     unfinished raw-brick buildings) with shops, awnings, balconies, AC units, parapets, water tanks
##   * a central roundabout with an obelisk, palm-lined avenue medians, street lamps, trees
##   * a mosque with dome + minaret as a landmark, open desert around the city, hills on the horizon
## Everything is merged per block (3 draw calls per block) and uses a handful of shared materials, so it is
## cheap on mobile.  Collision: one static body per block (convex curb platform + one box per building).

signal progress(fraction: float)

const BAY_W := 3.2
const SHOP_W := 4.4
const GROUND_H := 4.2
const FLOOR_H := 3.1
const HALF := GameConfig.BLOCK * 0.5            # 32
const PLAT_HALF := GameConfig.BLOCK * 0.5 + GameConfig.SIDEWALK   # 35

var rng := RandomNumberGenerator.new()
var line_c: Array[float] = []
var line_w: Array[float] = []
var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0
var city_half := 0.0
## Everything the traffic / pedestrian / passenger systems need to know about every paved district (main city + satellite cities):
##   road_segs : {"h": runs along X?, "c": fixed coordinate, "a": from, "b": to}  (centre line of every driveable road)
##   districts : {"name", "ar", "blocks": Array[Vector3] block centres, "half": platform half size}
##   extra_stations : gas stations outside the main city (same dictionary format as GasStation.build)
var road_segs: Array = []
var districts: Array = []
var extra_stations: Array = []

var mat_facade: ShaderMaterial
var mat_road: ShaderMaterial
var mat_pave: ShaderMaterial
var mat_ground: ShaderMaterial
var mat_detail: StandardMaterial3D
var mat_prop: StandardMaterial3D
var mat_lamp: StandardMaterial3D
var mat_lamp_pole: StandardMaterial3D

var _props_body: StaticBody3D
var _tpl_lamp_pole: MeshBuilder
var _tpl_lamp_head: MeshBuilder
var _tpl_tree: MeshBuilder
var _tpl_palm: MeshBuilder
var _tpl_shelter: MeshBuilder
var _tpl_sign: MeshBuilder
var _mosque_block := Vector2i(2, 1)

const PAINTS := [
	Color("e0cfa5"), Color("ece6d6"), Color("d9a47c"), Color("ecd98c"), Color("b9cfb5"),
	Color("c5c5bf"), Color("e6b9ae"), Color("a9b9c9"), Color("d8c08e"), Color("f2efe6"),
]
const AWNING_COLS := [Color("c62828"), Color("1565c0"), Color("2e7d32"), Color("f9a825"), Color("6a1b9a"), Color("ef6c00")]


static func lin(c: Color) -> Color:
	return c.srgb_to_linear()


func set_night(v: float) -> void:
	if mat_facade == null:
		return
	mat_facade.set_shader_parameter("night", v)
	mat_road.set_shader_parameter("night", v)
	mat_lamp.emission_energy_multiplier = lerpf(0.0, 4.0, v)


# =====================================================================================================
func generate(seed_value: int = 7) -> void:
	rng.seed = seed_value
	_make_materials()
	_make_prop_templates()
	_compute_lines()
	_register_main_roads()
	_props_body = StaticBody3D.new()
	_props_body.name = "PropColliders"
	_props_body.collision_layer = 1
	_props_body.set_meta("grip", 0.95)
	add_child(_props_body)
	_make_ground()
	_make_roads()
	progress.emit(0.05)
	await get_tree().process_frame
	var n := line_c.size() - 1
	var total := n * n
	var done := 0
	for bj in n:
		for bi in n:
			_make_block(bi, bj)
			done += 1
			progress.emit(0.05 + 0.85 * done / total)
			if done % 3 == 0:
				await get_tree().process_frame
	_make_avenue_medians()
	_make_roundabout()
	_make_highway_edges()
	Landmarks.build(self)
	_make_hills()
	progress.emit(1.0)


func _make_materials() -> void:
	mat_facade = ShaderMaterial.new()
	mat_facade.shader = load("res://shaders/facade.gdshader")
	mat_road = ShaderMaterial.new()
	mat_road.shader = load("res://shaders/road.gdshader")
	mat_pave = ShaderMaterial.new()
	mat_pave.shader = load("res://shaders/pavement.gdshader")
	mat_ground = ShaderMaterial.new()
	mat_ground.shader = load("res://shaders/ground.gdshader")
	mat_detail = StandardMaterial3D.new()
	mat_detail.vertex_color_use_as_albedo = true
	mat_detail.roughness = 0.92
	mat_prop = StandardMaterial3D.new()
	mat_prop.vertex_color_use_as_albedo = true
	mat_prop.roughness = 0.95
	mat_prop.cull_mode = BaseMaterial3D.CULL_DISABLED      # palm fronds are double sided
	mat_lamp = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.95, 0.8)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.85, 0.55)
	mat_lamp.emission_energy_multiplier = 0.0
	mat_lamp_pole = StandardMaterial3D.new()
	mat_lamp_pole.albedo_color = Color(0.25, 0.27, 0.28)
	mat_lamp_pole.metallic = 0.6
	mat_lamp_pole.roughness = 0.5


func _compute_lines() -> void:
	var g := GameConfig.GRID_HALF
	var n := 2 * g + 1
	line_c.resize(n)
	line_w.resize(n)
	for i in n:
		line_w[i] = GameConfig.AVENUE_W if i == g else GameConfig.STREET_W
	line_c[g] = 0.0
	for i in range(g + 1, n):
		line_c[i] = line_c[i - 1] + line_w[i - 1] * 0.5 + PLAT_HALF * 2.0 + line_w[i] * 0.5
	for i in range(g - 1, -1, -1):
		line_c[i] = -line_c[n - 1 - i]
	city_half = line_c[n - 1] + line_w[n - 1] * 0.5
	# start: right-hand lane of the main avenue just south of the roundabout, heading north (-Z)
	# start: right-hand lane of the east avenue, east of the roundabout, heading east - a long clear straight
	spawn_point = Vector3(line_w[g] * 0.5 + 42.0, 0.4, line_w[g] * 0.25)
	spawn_yaw = -PI * 0.5


func _register_main_roads() -> void:
	var n := line_c.size()
	var g := GameConfig.GRID_HALF
	var far := city_half + GameConfig.HIGHWAY_LEN + 8.0          # dead end inside the turn-around plaza
	for i in n:
		var a := line_c[0]
		var b := line_c[n - 1]
		if i == g:
			a = -far
			b = far
		road_segs.append({"h": true, "c": line_c[i], "a": a, "b": b})
		road_segs.append({"h": false, "c": line_c[i], "a": a, "b": b})
	var blocks: Array[Vector3] = []
	for bj in n - 1:
		for bi in n - 1:
			blocks.append(Vector3((line_c[bi] + line_c[bi + 1]) * 0.5, 0.0, (line_c[bj] + line_c[bj + 1]) * 0.5))
	var outs: Array = []
	for dv: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		outs.append({"pos": dv * city_half, "dir": dv})
	districts.append({"name": "Cairo", "ar": "القاهرة", "blocks": blocks, "half": PLAT_HALF, "outs": outs})


func _static_box(parent: Node, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	parent.add_child(cs)


# ---- ground & roads --------------------------------------------------------------------------------
func _make_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("grip", 0.62)       # sand / dirt
	add_child(body)
	_static_box(body, Vector3(0, -1.06, 0), Vector3(9000, 2, 9000))
	var pm := PlaneMesh.new()
	pm.size = Vector2(9000, 9000)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat_ground
	mi.position.y = -0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# asphalt slab (collision at y = 0) under the whole city + the road stubs
	var road_body := StaticBody3D.new()
	road_body.name = "RoadSlab"
	road_body.set_meta("grip", 1.0)
	add_child(road_body)
	var ext := city_half
	_static_box(road_body, Vector3(0, -1.0, 0), Vector3(ext * 2, 2, ext * 2))
	var stub := GameConfig.ROAD_STUB
	for i in line_c.size():
		var w := line_w[i]
		var sl: float = GameConfig.HIGHWAY_LEN if i == GameConfig.GRID_HALF else stub
		_static_box(road_body, Vector3(ext + sl * 0.5, -1.0, line_c[i]), Vector3(sl, 2, w))
		_static_box(road_body, Vector3(-ext - sl * 0.5, -1.0, line_c[i]), Vector3(sl, 2, w))
		_static_box(road_body, Vector3(line_c[i], -1.0, ext + sl * 0.5), Vector3(w, 2, sl))
		_static_box(road_body, Vector3(line_c[i], -1.0, -ext - sl * 0.5), Vector3(w, 2, sl))


func _road_quad(mb: MeshBuilder, x0: float, x1: float, z0: float, z1: float, along_x: bool, avenue: bool, junction: bool, zebra: bool) -> void:
	var y := 0.0
	var col := Color(1.0 if zebra else 0.0, 1.0 if avenue else 0.0, 1.0 if junction else 0.0, 1.0)
	var lx := x1 - x0
	var lz := z1 - z0
	var length := lx if along_x else lz
	var width := lz if along_x else lx
	var u2 := Vector2(length, width)
	var a := Vector3(x0, y, z0)
	var b := Vector3(x0, y, z1)
	var c := Vector3(x1, y, z1)
	var d := Vector3(x1, y, z0)
	if along_x:
		mb.quad(a, b, c, d, col, Vector3.UP, Vector2(0, -width * 0.5), Vector2(0, width * 0.5), Vector2(length, width * 0.5), Vector2(length, -width * 0.5), u2)
	else:
		mb.quad(a, b, c, d, col, Vector3.UP, Vector2(0, -width * 0.5), Vector2(length, -width * 0.5), Vector2(length, width * 0.5), Vector2(0, width * 0.5), u2)


## One avenue stub between a0 and a1 (signed distances along its axis); the stretch that lies inside a satellite city is
## left out, because the city draws its own six-lane streets and junctions there.
func _avenue_stub(mb: MeshBuilder, along_x: bool, c0: float, c1: float, a0: float, a1: float) -> void:
	var lo := minf(a0, a1)
	var hi := maxf(a0, a1)
	var sgn := 1.0 if (a0 + a1) > 0.0 else -1.0
	var ta := city_half + GameConfig.TOWN_T0
	var tb := ta + GameConfig.TOWN_LEN
	var parts: Array = [[lo, hi]]
	if sgn > 0.0:
		parts = [[lo, minf(hi, ta)], [maxf(lo, tb), hi]]
	else:
		parts = [[lo, minf(hi, -tb)], [maxf(lo, -ta), hi]]
	for r in parts:
		if r[1] - r[0] < 0.5:
			continue
		if along_x:
			_road_quad(mb, r[0], r[1], c0, c1, true, true, false, false)
		else:
			_road_quad(mb, c0, c1, r[0], r[1], false, true, false, false)


func _make_roads() -> void:
	var mb := MeshBuilder.new()
	var n := line_c.size()
	var g := GameConfig.GRID_HALF
	var ext := city_half
	var stub := GameConfig.ROAD_STUB
	for i in n:
		for j in n:
			_road_quad(mb, line_c[i] - line_w[i] * 0.5, line_c[i] + line_w[i] * 0.5, line_c[j] - line_w[j] * 0.5, line_c[j] + line_w[j] * 0.5, true, false, true, false)
	for j in n:                                   # roads running along X at z = line_c[j]
		var zc := line_c[j]
		var hw := line_w[j] * 0.5
		for i in n - 1:
			_road_quad(mb, line_c[i] + line_w[i] * 0.5, line_c[i + 1] - line_w[i + 1] * 0.5, zc - hw, zc + hw, true, j == g, false, true)
		var sl: float = GameConfig.HIGHWAY_LEN if j == g else stub
		if j == g:
			_avenue_stub(mb, true, zc - hw, zc + hw, line_c[n - 1] + line_w[n - 1] * 0.5, ext + sl)
			_avenue_stub(mb, true, zc - hw, zc + hw, -ext - sl, line_c[0] - line_w[0] * 0.5)
		else:
			_road_quad(mb, line_c[n - 1] + line_w[n - 1] * 0.5, ext + sl, zc - hw, zc + hw, true, false, false, false)
			_road_quad(mb, -ext - sl, line_c[0] - line_w[0] * 0.5, zc - hw, zc + hw, true, false, false, false)
	for i in n:                                   # roads running along Z at x = line_c[i]
		var xc := line_c[i]
		var hw := line_w[i] * 0.5
		for j in n - 1:
			_road_quad(mb, xc - hw, xc + hw, line_c[j] + line_w[j] * 0.5, line_c[j + 1] - line_w[j + 1] * 0.5, false, i == g, false, true)
		var sl: float = GameConfig.HIGHWAY_LEN if i == g else stub
		if i == g:
			_avenue_stub(mb, false, xc - hw, xc + hw, line_c[n - 1] + line_w[n - 1] * 0.5, ext + sl)
			_avenue_stub(mb, false, xc - hw, xc + hw, -ext - sl, line_c[0] - line_w[0] * 0.5)
		else:
			_road_quad(mb, xc - hw, xc + hw, line_c[n - 1] + line_w[n - 1] * 0.5, ext + sl, false, false, false, false)
			_road_quad(mb, xc - hw, xc + hw, -ext - sl, line_c[0] - line_w[0] * 0.5, false, false, false, false)
	var mesh := ArrayMesh.new()
	mb.append_to(mesh, mat_road)
	var mi := MeshInstance3D.new()
	mi.name = "Roads"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---- helpers for oriented facade geometry -----------------------------------------------------------
class Face:
	extends RefCounted
	var p0: Vector3
	var dir: Vector3
	var nrm: Vector3
	var length: float
	func at(u: float, h: float, o: float) -> Vector3:
		return p0 + dir * u + Vector3.UP * h + nrm * o


func _fbox(mb: MeshBuilder, f: Face, u0: float, u1: float, h0: float, h1: float, o0: float, o1: float, col: Color, faces: int = 63 - 8) -> void:
	var pa := f.at(u0, h0, o0)
	var pb := f.at(u1, h1, o1)
	mb.box(Vector3(minf(pa.x, pb.x), minf(pa.y, pb.y), minf(pa.z, pb.z)), Vector3(maxf(pa.x, pb.x), maxf(pa.y, pb.y), maxf(pa.z, pb.z)), col, faces)


func _pave_box(mb: MeshBuilder, mn: Vector3, mx: Vector3) -> void:
	var top := Color(1, 1, 1, 1)
	var side := Color(1, 1, 1, 0)
	var y := mx.y
	mb.quad(Vector3(mn.x, y, mn.z), Vector3(mn.x, y, mx.z), Vector3(mx.x, y, mx.z), Vector3(mx.x, y, mn.z), top, Vector3.UP)
	var sides := [
		[Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, y, mx.z), Vector3(mx.x, y, mn.z), Vector3.RIGHT],
		[Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, y, mx.z), Vector3(mn.x, y, mn.z), Vector3.LEFT],
		[Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, y, mx.z), Vector3(mn.x, y, mx.z), Vector3.BACK],
		[Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, y, mn.z), Vector3(mn.x, y, mn.z), Vector3.FORWARD],
	]
	for s in sides:
		var l: float = (s[1] - s[0]).length()
		mb.quad(s[0], s[1], s[2], s[3], side, s[4], Vector2(0, 0), Vector2(l, 0), Vector2(l, 1), Vector2(0, 1))


# ---- blocks ----------------------------------------------------------------------------------------
func _make_block(bi: int, bj: int) -> void:
	var cx := (line_c[bi] + line_c[bi + 1]) * 0.5
	var cz := (line_c[bj] + line_c[bj + 1]) * 0.5
	var mb_f := MeshBuilder.new()      # facades (shader)
	var mb_d := MeshBuilder.new()      # roofs / parapets / tanks (visible from far away)
	var mb_n := MeshBuilder.new()      # balconies / awnings / AC units (only drawn within NEAR_DETAIL_RANGE, no shadows)
	var mb_p := MeshBuilder.new()      # pavement
	var mb_pr := MeshBuilder.new()     # lamp poles, trees, palms (merged per block so they are culled per block)
	var mb_lh := MeshBuilder.new()     # lamp heads (emissive at night)
	var body := StaticBody3D.new()
	body.name = "Block_%d_%d" % [bi, bj]
	body.set_meta("grip", 0.95)
	body.position = Vector3(cx, 0, cz)
	add_child(body)
	_make_platform(mb_p, body, cx, cz)

	if Vector2i(bi, bj) == _mosque_block:
		_make_mosque(mb_d, body, cx, cz)
	else:
		_make_lots(mb_f, mb_d, mb_n, body, cx, cz)
	_block_props(cx, cz, mb_pr, mb_lh)

	var mesh := ArrayMesh.new()
	mb_f.append_to(mesh, mat_facade)
	mb_d.append_to(mesh, mat_detail)
	mb_p.append_to(mesh, mat_pave)
	mb_pr.append_to(mesh, mat_prop)
	mb_lh.append_to(mesh, mat_lamp)
	var mi := MeshInstance3D.new()
	mi.name = "BlockMesh_%d_%d" % [bi, bj]
	mi.mesh = mesh
	mi.visibility_range_end = 620.0
	add_child(mi)
	if not mb_n.is_empty():
		var near_mesh := ArrayMesh.new()
		mb_n.append_to(near_mesh, mat_detail)
		var ni := MeshInstance3D.new()
		ni.name = "BlockNear_%d_%d" % [bi, bj]
		ni.mesh = near_mesh
		ni.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ni.visibility_range_end = GameConfig.NEAR_DETAIL_RANGE
		add_child(ni)


func _make_platform(mb: MeshBuilder, body: StaticBody3D, cx: float, cz: float) -> void:
	var h := GameConfig.CURB_H
	var bev := GameConfig.CURB_BEVEL
	var o := PLAT_HALF
	var i := PLAT_HALF - bev
	var top := Color(1, 1, 1, 1)
	var side := Color(1, 1, 1, 0)
	mb.quad(Vector3(cx - i, h, cz - i), Vector3(cx - i, h, cz + i), Vector3(cx + i, h, cz + i), Vector3(cx + i, h, cz - i), top, Vector3.UP)
	var l := o * 2.0
	# four bevel trapezoids (outer edge on the road at y=0, inner edge on the sidewalk at curb height)
	mb.quad(Vector3(cx - o, 0, cz + o), Vector3(cx + o, 0, cz + o), Vector3(cx + i, h, cz + i), Vector3(cx - i, h, cz + i), side, Vector3(0, 0.5, 1), Vector2(cx - o, 0), Vector2(cx + o, 0), Vector2(cx + i, 1), Vector2(cx - i, 1))
	mb.quad(Vector3(cx - o, 0, cz - o), Vector3(cx + o, 0, cz - o), Vector3(cx + i, h, cz - i), Vector3(cx - i, h, cz - i), side, Vector3(0, 0.5, -1), Vector2(cx - o, 0), Vector2(cx + o, 0), Vector2(cx + i, 1), Vector2(cx - i, 1))
	mb.quad(Vector3(cx + o, 0, cz - o), Vector3(cx + o, 0, cz + o), Vector3(cx + i, h, cz + i), Vector3(cx + i, h, cz - i), side, Vector3(1, 0.5, 0), Vector2(cz - o, 0), Vector2(cz + o, 0), Vector2(cz + i, 1), Vector2(cz - i, 1))
	mb.quad(Vector3(cx - o, 0, cz - o), Vector3(cx - o, 0, cz + o), Vector3(cx - i, h, cz + i), Vector3(cx - i, h, cz - i), side, Vector3(-1, 0.5, 0), Vector2(cz - o, 0), Vector2(cz + o, 0), Vector2(cz + i, 1), Vector2(cz - i, 1))
	var pts := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pts.append(Vector3(sx * o, 0.0, sz * o))
			pts.append(Vector3(sx * i, h, sz * i))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	body.add_child(cs)
	l = 0.0


func _split_widths(length: float) -> Array[float]:
	var out: Array[float] = []
	var rem := length
	while rem > 0.01:
		var w := rng.randf_range(9.0, 15.0)
		if rem - w < 9.0:
			w = rem
		out.append(w)
		rem -= w
	return out


func _make_lots(mb_f: MeshBuilder, mb_d: MeshBuilder, mb_n: MeshBuilder, body: StaticBody3D, cx: float, cz: float) -> void:
	var d_zp := rng.randf_range(15.0, 19.0)
	var d_zm := rng.randf_range(15.0, 19.0)
	var d_xp := rng.randf_range(15.0, 19.0)
	var d_xm := rng.randf_range(15.0, 19.0)
	var tall_block := rng.randf() < 0.3
	# +Z and -Z rows span the full width
	var x := cx - HALF
	for w in _split_widths(HALF * 2.0):
		_add_lot(mb_f, mb_d, mb_n, body, cx, cz, x, x + w, cz + HALF - d_zp, cz + HALF, tall_block)
		x += w
	x = cx - HALF
	for w in _split_widths(HALF * 2.0):
		_add_lot(mb_f, mb_d, mb_n, body, cx, cz, x, x + w, cz - HALF, cz - HALF + d_zm, tall_block)
		x += w
	# +X and -X columns fill what is left
	var z0 := cz - HALF + d_zm
	var z1 := cz + HALF - d_zp
	var z := z0
	for w in _split_widths(z1 - z0):
		_add_lot(mb_f, mb_d, mb_n, body, cx, cz, cx + HALF - d_xp, cx + HALF, z, z + w, tall_block)
		z += w
	z = z0
	for w in _split_widths(z1 - z0):
		_add_lot(mb_f, mb_d, mb_n, body, cx, cz, cx - HALF, cx - HALF + d_xm, z, z + w, tall_block)
		z += w
	# block interior: one lower mass so the courtyard is never see-through from the hills
	var ix0 := cx - HALF + d_xm
	var ix1 := cx + HALF - d_xp
	var h := GameConfig.CURB_H + 9.0
	mb_d.box(Vector3(ix0, GameConfig.CURB_H, z0), Vector3(ix1, h, z1), lin(Color("b5aa95")), 63 - 8)


func _floors_for(tall_block: bool) -> int:
	var r := rng.randf()
	if r < 0.05 + (0.08 if tall_block else 0.0):
		return rng.randi_range(10, 13)
	return rng.randi_range(3, 6) + (rng.randi_range(0, 3) if tall_block else 0)


func _add_lot(mb_f: MeshBuilder, mb_d: MeshBuilder, mb_n: MeshBuilder, body: StaticBody3D, cx: float, cz: float, x0: float, x1: float, z0: float, z1: float, tall_block: bool) -> void:
	var y0 := GameConfig.CURB_H
	var floors := _floors_for(tall_block)
	var brick := rng.randf() < 0.13
	var shops := (not brick) and rng.randf() < 0.65
	var height := GROUND_H + (floors - 1) * FLOOR_H
	var y1 := y0 + height
	var paint := lin(PAINTS[rng.randi() % PAINTS.size()])
	var seed_v := rng.randf()
	var flags_street := (1 if shops else 0) | (2 if brick else 0)

	var faces: Array[Face] = []
	var street: Array[bool] = []
	var defs := [
		[Vector3(x1, y0, z0), Vector3(0, 0, 1), Vector3(1, 0, 0), z1 - z0, absf(x1 - (cx + HALF)) < 0.01],
		[Vector3(x0, y0, z1), Vector3(0, 0, -1), Vector3(-1, 0, 0), z1 - z0, absf(x0 - (cx - HALF)) < 0.01],
		[Vector3(x0, y0, z1), Vector3(1, 0, 0), Vector3(0, 0, 1), x1 - x0, absf(z1 - (cz + HALF)) < 0.01],
		[Vector3(x1, y0, z0), Vector3(-1, 0, 0), Vector3(0, 0, -1), x1 - x0, absf(z0 - (cz - HALF)) < 0.01],
	]
	for d in defs:
		var f := Face.new()
		f.p0 = d[0]
		f.dir = d[1]
		f.nrm = d[2]
		f.length = d[3]
		faces.append(f)
		street.append(d[4])
		var is_street: bool = d[4]
		var flags := flags_street if is_street else 8
		var l := f.length
		var col := Color(paint.r, paint.g, paint.b, 1.0)
		mb_f.quad(f.at(0, 0, 0), f.at(l, 0, 0), f.at(l, height, 0), f.at(0, height, 0), col, f.nrm,
				Vector2(0, 0), Vector2(l, 0), Vector2(l, height), Vector2(0, height), Vector2(seed_v, flags / 16.0))
	# roof
	var roof_col := Color(paint.r, paint.g, paint.b, 1.0)
	mb_f.quad(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), roof_col, Vector3.UP,
			Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(seed_v, 4.0 / 16.0))

	# street-facing extras
	for k in 4:
		if street[k]:
			_facade_extras(mb_n, faces[k], floors, seed_v, shops, brick, paint)
	_roof_extras(mb_d, x0, x1, z0, z1, y1, paint, brick)

	# collider (centre is relative to the block body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, height, z1 - z0)
	cs.shape = bs
	cs.position = Vector3((x0 + x1) * 0.5 - cx, y0 + height * 0.5, (z0 + z1) * 0.5 - cz)
	body.add_child(cs)


func _facade_extras(mb: MeshBuilder, f: Face, floors: int, seed_v: float, shops: bool, brick: bool, paint: Color) -> void:
	var off := seed_v * 11.7
	var l := f.length
	var slab_col := lin(Color("b8b2a6"))
	var rail_col := lin(Color("8e8a80"))
	# balconies (upper floors, every other bay, some buildings only)
	if floors >= 3 and rng.randf() < 0.55:
		var step := 2
		var b0 := int(ceil((off + 1.2) / BAY_W)) - 1
		var b_end := int(floor((off + l - 1.2) / BAY_W))
		var flr_from := 1 if rng.randf() < 0.5 else 2
		for b in range(b0, b_end + 1):
			if (b % step) != 0:
				continue
			var uc := (b + 0.5) * BAY_W - off
			if uc < 1.3 or uc > l - 1.3:
				continue
			for fl in range(flr_from, floors, 2 if rng.randf() < 0.7 else 1):
				var hy := GROUND_H + (fl - 1) * FLOOR_H
				_fbox(mb, f, uc - 0.95, uc + 0.95, hy - 0.05, hy + 0.12, 0.0, 1.15, slab_col, 1 | 2 | 4 | 8 | 16 | 32)
				_fbox(mb, f, uc - 0.95, uc + 0.95, hy + 0.12, hy + 1.0, 1.03, 1.15, rail_col, 1 | 2 | 4 | 16 | 32)
	# air conditioner boxes under some windows
	if not brick:
		var b0 := int(ceil((off + 1.0) / BAY_W)) - 1
		var b_end := int(floor((off + l - 1.0) / BAY_W))
		for b in range(b0, b_end + 1):
			var uc := (b + 0.5) * BAY_W - off
			if uc < 0.9 or uc > l - 0.9:
				continue
			for fl in range(1, floors):
				if rng.randf() < 0.09:
					var hy := GROUND_H + (fl - 1) * FLOOR_H + 0.35
					_fbox(mb, f, uc + 0.65, uc + 1.35, hy, hy + 0.5, 0.0, 0.4, lin(Color("e8e6df")))
	# shop awnings
	if shops:
		var s0 := int(ceil((off + 1.0) / SHOP_W)) - 1
		var s_end := int(floor((off + l - 1.0) / SHOP_W))
		for s in range(s0, s_end + 1):
			var uc := (s + 0.5) * SHOP_W - off
			if uc < 2.0 or uc > l - 2.0 or rng.randf() < 0.45:
				continue
			var c1: Color = lin(AWNING_COLS[rng.randi() % AWNING_COLS.size()])
			var c2 := lin(Color("f1efe6"))
			var n := 6
			var w := 3.6
			for k in n:
				var ua := uc - w * 0.5 + w * k / n
				var ub := uc - w * 0.5 + w * (k + 1) / n
				var col := c1 if k % 2 == 0 else c2
				var up_ref := (f.nrm * 0.6 + Vector3.UP).normalized()
				mb.quad(f.at(ua, 3.3, 0.05), f.at(ub, 3.3, 0.05), f.at(ub, 2.75, 1.15), f.at(ua, 2.75, 1.15), col, up_ref)
				mb.quad(f.at(ua, 3.3, 0.05), f.at(ub, 3.3, 0.05), f.at(ub, 2.75, 1.15), f.at(ua, 2.75, 1.15), col * 0.55, -up_ref)
			_fbox(mb, f, uc - w * 0.5, uc + w * 0.5, 2.62, 2.78, 1.05, 1.15, c1 * 0.9, 63 - 8)


func _roof_extras(mb: MeshBuilder, x0: float, x1: float, z0: float, z1: float, y: float, paint: Color, brick: bool) -> void:
	if brick:
		# raw concrete columns with rebar sticking up (very common sight)
		for px in [x0 + 0.6, x1 - 0.6]:
			for pz in [z0 + 0.6, z1 - 0.6]:
				mb.box(Vector3(px - 0.15, y, pz - 0.15), Vector3(px + 0.15, y + 1.0, pz + 0.15), lin(Color("8d8a85")))
				mb.box(Vector3(px - 0.03, y + 1.0, pz - 0.03), Vector3(px + 0.03, y + 2.1, pz + 0.03), lin(Color("6b4a35")))
		return
	var t := 0.22
	var hgt := 0.9
	var pc := paint * 0.96
	pc.a = 1.0
	mb.box(Vector3(x0, y, z0), Vector3(x1, y + hgt, z0 + t), pc)
	mb.box(Vector3(x0, y, z1 - t), Vector3(x1, y + hgt, z1), pc)
	mb.box(Vector3(x0, y, z0 + t), Vector3(x0 + t, y + hgt, z1 - t), pc)
	mb.box(Vector3(x1 - t, y, z0 + t), Vector3(x1, y + hgt, z1 - t), pc)
	var cxm := (x0 + x1) * 0.5
	var czm := (z0 + z1) * 0.5
	if rng.randf() < 0.6:       # stair cabin
		var sx := rng.randf_range(x0 + 2.0, x1 - 4.5)
		var sz := rng.randf_range(z0 + 2.0, z1 - 4.5)
		mb.box(Vector3(sx, y, sz), Vector3(sx + 2.6, y + 2.5, sz + 2.6), lin(Color("c9bfa9")))
		mb.box(Vector3(sx - 0.1, y + 2.5, sz - 0.1), Vector3(sx + 2.7, y + 2.65, sz + 2.7), lin(Color("8c887e")))
	for i in rng.randi_range(0, 3):        # water tanks
		var tx := rng.randf_range(x0 + 1.5, x1 - 1.5)
		var tz := rng.randf_range(z0 + 1.5, z1 - 1.5)
		var tc: Color = [lin(Color("e9e9e4")), lin(Color("1d1d1f")), lin(Color("3b6fb6"))][rng.randi() % 3]
		mb.box(Vector3(tx - 0.5, y, tz - 0.5), Vector3(tx + 0.5, y + 0.5, tz + 0.5), lin(Color("7b7a76")))
		mb.cylinder(Vector3(tx, y + 0.5, tz), 0.72, 0.72, 1.3, 8, tc)
	if rng.randf() < 0.35:
		var ax := rng.randf_range(x0 + 1.0, x1 - 1.0)
		var az := rng.randf_range(z0 + 1.0, z1 - 1.0)
		mb.box(Vector3(ax - 0.03, y, az - 0.03), Vector3(ax + 0.03, y + 4.5, az + 0.03), lin(Color("555555")))
		for k in 3:
			mb.box(Vector3(ax - 0.5 + k * 0.0, y + 2.5 + k * 0.7, az - 0.01), Vector3(ax + 0.5, y + 2.53 + k * 0.7, az + 0.01), lin(Color("666666")))
	cxm = czm


# ---- mosque landmark ------------------------------------------------------------------------------------
func _make_mosque(mb: MeshBuilder, body: StaticBody3D, cx: float, cz: float) -> void:
	var y0 := GameConfig.CURB_H
	var cream := lin(Color("efe5cf"))
	var teal := lin(Color("2a8f86"))
	var gold := lin(Color("d9b45a"))
	var dark := lin(Color("23383a"))
	var hx := 17.0
	var hz := 15.0
	var hh := 11.0
	mb.box(Vector3(cx - hx, y0, cz - hz), Vector3(cx + hx, y0 + hh, cz + hz), cream)
	mb.box(Vector3(cx - hx - 0.3, y0 + hh - 1.4, cz - hz - 0.3), Vector3(cx + hx + 0.3, y0 + hh, cz + hz + 0.3), teal)
	mb.box(Vector3(cx - hx - 0.2, y0, cz - hz - 0.2), Vector3(cx + hx + 0.2, y0 + 1.1, cz + hz + 0.2), lin(Color("cfc3a8")))
	# arched windows (dark insets) on all four walls
	for k in range(-3, 4):
		var u := k * 4.4
		if absf(u) < hx - 1.5:
			for sz in [-1.0, 1.0]:
				mb.box(Vector3(cx + u - 0.7, y0 + 3.0, cz + sz * (hz + 0.02) - 0.04), Vector3(cx + u + 0.7, y0 + 7.4, cz + sz * (hz + 0.02) + 0.04), dark)
				mb.box(Vector3(cx + u - 0.45, y0 + 7.4, cz + sz * (hz + 0.02) - 0.04), Vector3(cx + u + 0.45, y0 + 8.0, cz + sz * (hz + 0.02) + 0.04), dark)
	for k in range(-2, 3):
		var u := k * 5.6
		if absf(u) < hz - 1.5:
			for sx in [-1.0, 1.0]:
				mb.box(Vector3(cx + sx * (hx + 0.02) - 0.04, y0 + 3.0, cz + u - 0.7), Vector3(cx + sx * (hx + 0.02) + 0.04, y0 + 7.4, cz + u + 0.7), dark)
	mb.cylinder(Vector3(cx, y0 + hh, cz), 7.2, 7.2, 1.6, 16, cream)
	mb.sphere(Vector3(cx, y0 + hh + 1.6, cz), Vector3(7.4, 6.8, 7.4), 6, 16, teal, true)
	mb.cylinder(Vector3(cx, y0 + hh + 8.3, cz), 0.25, 0.1, 2.6, 6, gold)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.sphere(Vector3(cx + sx * (hx - 3.0), y0 + hh, cz + sz * (hz - 3.0)), Vector3(2.6, 2.4, 2.6), 4, 10, teal, true)
	# minaret on the front-right corner
	var mx := cx + hx + 2.4
	var mz := cz + hz - 1.5
	mb.box(Vector3(mx - 2.0, y0, mz - 2.0), Vector3(mx + 2.0, y0 + 14.0, mz + 2.0), cream)
	mb.cylinder(Vector3(mx, y0 + 14.0, mz), 1.7, 1.5, 1.0, 8, gold)
	mb.cylinder(Vector3(mx, y0 + 15.0, mz), 1.35, 1.2, 10.0, 8, cream)
	mb.cylinder(Vector3(mx, y0 + 25.0, mz), 2.0, 2.0, 0.45, 8, teal)
	mb.cylinder(Vector3(mx, y0 + 25.45, mz), 1.0, 0.9, 4.0, 8, cream)
	mb.cylinder(Vector3(mx, y0 + 29.45, mz), 1.25, 0.05, 4.2, 8, teal)
	mb.box(Vector3(mx - 0.05, y0 + 33.6, mz - 0.4), Vector3(mx + 0.05, y0 + 34.6, mz + 0.4), gold)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(hx * 2.0, hh, hz * 2.0)
	cs.shape = bs
	cs.position = Vector3(0, y0 + hh * 0.5, 0)
	body.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(4.0, 14.0, 4.0)
	cs2.shape = bs2
	cs2.position = Vector3(mx - cx, y0 + 7.0, mz - cz)
	body.add_child(cs2)


# ---- props ---------------------------------------------------------------------------------------------------
func _block_props(cx: float, cz: float, mb_pr: MeshBuilder, mb_lh: MeshBuilder) -> void:
	var y := GameConfig.CURB_H
	var edge := PLAT_HALF - 0.9
	var sides := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1)],
	]
	for s in sides:
		var out: Vector3 = s[0]
		var along: Vector3 = s[1]
		var base := Vector3(cx, y, cz) + out * edge
		var yaw := atan2(-out.z, out.x)
		for t in [-22.0, 22.0]:
			var p: Vector3 = base + along * t
			var lxf := Transform3D(Basis(Vector3.UP, yaw), p)
			mb_pr.append_transformed(_tpl_lamp_pole, lxf)
			mb_lh.append_transformed(_tpl_lamp_head, lxf)
			_pole_collider(p, 0.2, 3.5)
		# bus shelter (every few blocks) and road signs at the corners - all facing the road
		if rng.randf() < 0.22:
			var sp: Vector3 = base + along * rng.randf_range(-6.0, 6.0) + out * 0.35
			mb_pr.append_transformed(_tpl_shelter, Transform3D(Basis(Vector3.UP, yaw), sp))
			_pole_collider(sp, 1.0, 2.6)
		for sgn in [-1.0, 1.0]:
			if rng.randf() < 0.45:
				var gp: Vector3 = base + along * sgn * 29.0 + out * 0.5
				var fx := Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), gp)
				mb_pr.append_transformed(_tpl_sign, fx, Color.WHITE)
				_pole_collider(gp, 0.12, 2.6)
		for t in [-9.0, 11.0]:
			if rng.randf() < 0.75:
				var p: Vector3 = base + along * t - out * 0.9
				var sc := rng.randf_range(0.85, 1.2)
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p)
				if rng.randf() < 0.28:
					mb_pr.append_transformed(_tpl_palm, xf)
				else:
					mb_pr.append_transformed(_tpl_tree, xf, Color.from_hsv(rng.randf_range(0.22, 0.32), rng.randf_range(0.3, 0.55), rng.randf_range(0.85, 1.05)))
				_pole_collider(p, 0.3, 3.0)


func _pole_collider(p: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = p + Vector3(0, h * 0.5, 0)
	_props_body.add_child(cs)


func _make_avenue_medians() -> void:
	var n := line_c.size()
	var y := GameConfig.CURB_H
	var hw := 1.2
	var body := StaticBody3D.new()
	body.name = "Medians"
	body.set_meta("grip", 0.95)
	add_child(body)
	for i in n - 1:
		var a0 := line_c[i] + line_w[i] * 0.5
		var a1 := line_c[i + 1] - line_w[i + 1] * 0.5
		var l := a1 - a0
		for axis in 2:                     # 0 = avenue along X (z = 0), 1 = avenue along Z (x = 0)
			var mb := MeshBuilder.new()
			var mp := MeshBuilder.new()
			if axis == 0:
				_pave_box(mb, Vector3(a0 + 3.0, 0, -hw), Vector3(a1 - 3.0, y, hw))
				_static_box(body, Vector3((a0 + a1) * 0.5, y * 0.5, 0), Vector3(l - 6.0, y, hw * 2.0))
			else:
				_pave_box(mb, Vector3(-hw, 0, a0 + 3.0), Vector3(hw, y, a1 - 3.0))
				_static_box(body, Vector3(0, y * 0.5, (a0 + a1) * 0.5), Vector3(hw * 2.0, y, l - 6.0))
			var t := a0 + 7.5
			while t < a1 - 6.0:
				var p := Vector3(t, y, 0) if axis == 0 else Vector3(0, y, t)
				mp.append_transformed(_tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
				_pole_collider(p, 0.25, 4.0)
				t += 9.0
			var mesh := ArrayMesh.new()
			mb.append_to(mesh, mat_pave)
			mp.append_to(mesh, mat_prop)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			add_child(mi)


## The four avenue stubs leave the city as proper desert highways: steel guardrails with posts, street lamps,
## date palms on both verges and reflector posts - so the roads look like real roads and not like painted strips.
func _make_highway_edges() -> void:
	var ext := city_half
	var stub := GameConfig.HIGHWAY_LEN
	var hw := GameConfig.AVENUE_W * 0.5           # avenue half width
	var mb_pr := MeshBuilder.new()
	var mb_lh := MeshBuilder.new()
	var steel := lin(Color("aeb4ba"))
	var post := lin(Color("6b7075"))
	var white := lin(Color("e8e8e0"))
	var body := StaticBody3D.new()
	body.name = "HighwayRails"
	body.set_meta("grip", 0.8)
	add_child(body)
	for dir_i in 4:
		var d := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][dir_i] as Vector3
		var side := Vector3(-d.z, 0, d.x)
		var start := ext + 2.0
		for sg in [-1.0, 1.0]:
			var off: float = sg * (hw + 1.1)
			# continuous W-beam rail (two stacked ribs) + collider
			var ta := ext + GameConfig.TOWN_T0 - 6.0                  # no rails inside the satellite city (its streets cross the highway)
			var tb := ext + GameConfig.TOWN_T0 + GameConfig.TOWN_LEN + 6.0
			for seg in [[start, ta], [tb, ext + stub]]:
				var a: Vector3 = d * float(seg[0]) + side * off
				var b: Vector3 = d * float(seg[1]) + side * off
				var mn := Vector3(minf(a.x, b.x) - 0.06, 0.5, minf(a.z, b.z) - 0.06)
				var mx := Vector3(maxf(a.x, b.x) + 0.06, 0.88, maxf(a.z, b.z) + 0.06)
				mb_pr.box(mn, mx, steel)
				mb_pr.box(mn + Vector3(0, 0.12, 0), mx - Vector3(0, 0.12, 0), steel * 0.85)
				_static_box(body, (mn + mx) * 0.5, mx - mn + Vector3(0, 0.3, 0))
			var t := start
			while t < ext + stub - 2.0:
				if t > ta and t < tb:
					t += 12.0
					continue
				var pp: Vector3 = d * t + side * (off + sg * 0.12)
				mb_pr.cylinder(pp, 0.06, 0.06, 0.95, 5, post)
				if int(t) % 20 == 0:
					mb_pr.box(pp + Vector3(-0.08, 0.55, -0.08), pp + Vector3(0.08, 0.7, 0.08), white)     # reflector
				t += 4.0 if t < ext + 260.0 else 12.0
			# date palms on the verge, alternating spacing so it does not look stamped
			t = start + 6.0 + (4.0 if sg > 0 else 0.0)
			while t < ext + minf(stub - 6.0, 420.0):
				var pp2: Vector3 = d * t + side * (off + sg * rng.randf_range(2.2, 4.0))
				var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.25)), Vector3(pp2.x, 0.0, pp2.z))
				mb_pr.append_transformed(_tpl_palm, xf)
				t += 17.0 + rng.randf() * 7.0
			# street lamps (arm over the carriageway)
			t = start + 10.0 + (22.0 if sg > 0 else 0.0)
			while t < ext + minf(stub - 10.0, 420.0):
				var lp: Vector3 = d * t + side * (off + sg * 0.9)
				var arm: Vector3 = -side * sg
				var lxf := Transform3D(Basis(Vector3.UP, atan2(-arm.z, arm.x)), Vector3(lp.x, 0.0, lp.z))
				mb_pr.append_transformed(_tpl_lamp_pole, lxf)
				mb_lh.append_transformed(_tpl_lamp_head, lxf)
				t += 44.0
	var mesh := ArrayMesh.new()
	mb_pr.append_to(mesh, mat_prop)
	mb_lh.append_to(mesh, mat_lamp)
	var mi := MeshInstance3D.new()
	mi.name = "HighwayEdges"
	mi.mesh = mesh
	mi.visibility_range_end = 1100.0
	add_child(mi)


func _make_roundabout() -> void:
	var y := GameConfig.CURB_H
	var r := 8.5
	var mb := MeshBuilder.new()
	var sides := 28
	# painted curb ring + paved top
	var c := Vector3(0, y, 0)
	var top_start := mb.verts.size()
	mb.verts.append(c); mb.norms.append(Vector3.UP); mb.cols.append(Color(1, 1, 1, 1)); mb.uvs.append(Vector2.ZERO); mb.uv2s.append(Vector2.ZERO)
	for i in sides:
		var a := TAU * i / sides
		mb.verts.append(Vector3(cos(a) * r, y, sin(a) * r)); mb.norms.append(Vector3.UP); mb.cols.append(Color(1, 1, 1, 1)); mb.uvs.append(Vector2.ZERO); mb.uv2s.append(Vector2.ZERO)
	for i in sides:
		var j := (i + 1) % sides
		mb.idx.append(top_start); mb.idx.append(top_start + 1 + i); mb.idx.append(top_start + 1 + j)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var l := (p1 - p0).length()
		mb.quad(p0, p1, p1 + Vector3.UP * y, p0 + Vector3.UP * y, Color(1, 1, 1, 0), (p0 + p1).normalized(),
				Vector2(i * l, 0), Vector2((i + 1) * l, 0), Vector2((i + 1) * l, 1), Vector2(i * l, 1))
	var mesh := ArrayMesh.new()
	mb.append_to(mesh, mat_pave)
	# monument: stepped base + tapering obelisk (stylised, sandstone coloured)
	var md := MeshBuilder.new()
	var stone := lin(Color("d8c49a"))
	var stone2 := lin(Color("c4ad7d"))
	md.box(Vector3(-2.4, y, -2.4), Vector3(2.4, y + 0.5, 2.4), stone2)
	md.box(Vector3(-1.9, y + 0.5, -1.9), Vector3(1.9, y + 1.0, 1.9), stone)
	var base_h := y + 1.0
	var ob_h := 10.5
	var b0 := 0.85
	var b1 := 0.45
	var pts_b := [Vector3(-b0, base_h, -b0), Vector3(b0, base_h, -b0), Vector3(b0, base_h, b0), Vector3(-b0, base_h, b0)]
	var pts_t := [Vector3(-b1, base_h + ob_h, -b1), Vector3(b1, base_h + ob_h, -b1), Vector3(b1, base_h + ob_h, b1), Vector3(-b1, base_h + ob_h, b1)]
	for k in 4:
		var k2 := (k + 1) % 4
		var mid: Vector3 = ((pts_b[k] + pts_b[k2]) * 0.5)
		md.quad(pts_b[k], pts_b[k2], pts_t[k2], pts_t[k], stone, Vector3(mid.x, 0, mid.z))
	var tip := Vector3(0, base_h + ob_h + 1.1, 0)
	for k in 4:
		var k2 := (k + 1) % 4
		var mid: Vector3 = ((pts_t[k] + pts_t[k2]) * 0.5)
		md.quad(pts_t[k], pts_t[k2], tip, tip, lin(Color("e0b84c")), Vector3(mid.x, 0.5, mid.z))
	var mp := MeshBuilder.new()
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		mp.append_transformed(_tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * 3.6, y, sin(a) * 3.6)))
	md.append_to(mesh, mat_detail)
	mp.append_to(mesh, mat_prop)
	var mi := MeshInstance3D.new()
	mi.name = "Roundabout"
	mi.mesh = mesh
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "RoundaboutBody"
	body.set_meta("grip", 0.95)
	add_child(body)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = 2.0
	cs.shape = cyl
	cs.position = Vector3(0, y - 1.0 + 0.5 + 0.5, 0)       # top at curb height + a little so it reads as a solid island
	body.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, 12.0, 1.8)
	cs2.shape = bx
	cs2.position = Vector3(0, y + 6.0, 0)
	body.add_child(cs2)


# ---- prop templates (stamped into the per-block meshes) -------------------------------------------------------
func _make_prop_templates() -> void:
	_tpl_lamp_pole = MeshBuilder.new()
	_tpl_lamp_head = MeshBuilder.new()
	var grey := lin(Color("5d6366"))
	_tpl_lamp_pole.cylinder(Vector3.ZERO, 0.11, 0.06, 7.2, 6, grey)
	_tpl_lamp_pole.box(Vector3(0, 6.95, -0.04), Vector3(1.7, 7.1, 0.04), grey)
	_tpl_lamp_pole.box(Vector3(1.15, 6.95, -0.26), Vector3(2.25, 7.05, 0.26), grey)
	_tpl_lamp_head.box(Vector3(1.2, 6.83, -0.22), Vector3(2.2, 6.95, 0.22), Color(1, 1, 1))

	# bus shelter: back wall, roof, two posts, bench, route sign (opens towards local +X = towards the road)
	_tpl_shelter = MeshBuilder.new()
	var sh := _tpl_shelter
	var steel := lin(Color("4a5258"))
	var glass := lin(Color("8fb4c4"))
	sh.box(Vector3(-0.8, 2.5, -1.7), Vector3(1.0, 2.62, 1.7), lin(Color("2d5f8b")))
	sh.box(Vector3(-0.82, 0.1, -1.6), Vector3(-0.76, 2.5, 1.6), glass)
	for zz in [-1.6, 1.6]:
		sh.box(Vector3(-0.85, 0.0, zz - 0.04), Vector3(-0.75, 2.5, zz + 0.04), steel)
		sh.box(Vector3(0.85, 0.0, zz - 0.04), Vector3(0.95, 2.5, zz + 0.04), steel)
	sh.box(Vector3(-0.7, 0.45, -1.4), Vector3(-0.25, 0.52, 1.4), lin(Color("7a5a3a")))
	sh.box(Vector3(-0.7, 0.0, -1.3), Vector3(-0.62, 0.45, -1.2), steel)
	sh.box(Vector3(-0.7, 0.0, 1.2), Vector3(-0.62, 0.45, 1.3), steel)
	sh.box(Vector3(-0.78, 1.3, -1.1), Vector3(-0.72, 2.2, -0.3), lin(Color("f2f2f2")))      # timetable board
	sh.cylinder(Vector3(1.1, 0, 2.0), 0.04, 0.04, 2.8, 5, steel)
	sh.box(Vector3(1.04, 2.2, 1.7), Vector3(1.16, 2.8, 2.3), lin(Color("1565c0")))            # route sign
	sh.box(Vector3(1.16, 2.35, 1.82), Vector3(1.18, 2.65, 2.18), lin(Color("f5f5f5")))
	# speed-limit sign (faces +X)
	_tpl_sign = MeshBuilder.new()
	_tpl_sign.cylinder(Vector3.ZERO, 0.045, 0.045, 2.6, 5, lin(Color("6b7075")))
	_tpl_sign.box(Vector3(0.05, 1.9, -0.36), Vector3(0.09, 2.62, 0.36), lin(Color("c62828")))
	_tpl_sign.box(Vector3(0.09, 1.99, -0.27), Vector3(0.11, 2.53, 0.27), lin(Color("f7f7f7")))
	_tpl_sign.box(Vector3(0.11, 2.12, -0.14), Vector3(0.13, 2.40, -0.07), lin(Color("202020")))
	_tpl_sign.box(Vector3(0.11, 2.12, 0.04), Vector3(0.13, 2.40, 0.11), lin(Color("202020")))
	_tpl_sign.box(Vector3(0.11, 2.12, -0.14), Vector3(0.13, 2.17, 0.11), lin(Color("202020")))
	_tpl_sign.box(Vector3(0.11, 2.35, -0.14), Vector3(0.13, 2.40, 0.11), lin(Color("202020")))

	_tpl_tree = MeshBuilder.new()
	_tpl_tree.cylinder(Vector3.ZERO, 0.2, 0.13, 2.6, 6, lin(Color("5b4030")))
	var g1 := lin(Color("5a9a3c"))
	var g2 := lin(Color("7db84a"))
	_tpl_tree.sphere(Vector3(0, 3.7, 0), Vector3(1.7, 1.4, 1.7), 4, 7, g1)
	_tpl_tree.sphere(Vector3(0.7, 3.2, 0.3), Vector3(1.2, 1.0, 1.2), 3, 6, g2)
	_tpl_tree.sphere(Vector3(-0.6, 3.1, -0.4), Vector3(1.1, 0.95, 1.1), 3, 6, g2)

	_tpl_palm = MeshBuilder.new()
	var mb := _tpl_palm
	var trunk := lin(Color("8a6d4b"))
	var leaf := lin(Color("3d7d2a"))
	var leaf2 := lin(Color("5d9a38"))
	var th := 6.6
	mb.cylinder(Vector3.ZERO, 0.26, 0.15, th, 7, trunk)
	for i in 6:
		mb.box(Vector3(-0.23, 0.9 + i * 1.0, -0.23), Vector3(0.23, 0.95 + i * 1.0, 0.23), trunk * 0.85, 4 | 1 | 2 | 16 | 32)
	var top := Vector3(0, th, 0)
	var nf := 9
	for i in nf:
		var a := TAU * i / nf + 0.2 * (i % 2)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var c := leaf if i % 2 == 0 else leaf2
		var p1 := top + d * 1.5 + Vector3(0, 0.75, 0)
		var p2 := top + d * 3.0 + Vector3(0, -0.15, 0)
		var p3 := top + d * 3.9 + Vector3(0, -1.2, 0)
		var wd := 0.5
		# the prop material is double sided, so one quad per segment is enough
		mb.quad(top - side * 0.08, top + side * 0.08, p1 + side * wd, p1 - side * wd, c, Vector3.UP)
		mb.quad(p1 - side * wd, p1 + side * wd, p2 + side * wd * 0.7, p2 - side * wd * 0.7, c, Vector3.UP)
		mb.quad(p2 - side * wd * 0.7, p2 + side * wd * 0.7, p3, p3 + side * 0.01, c, Vector3.UP)
	mb.sphere(top + Vector3(0, 0.1, 0), Vector3(0.38, 0.3, 0.38), 3, 6, trunk * 0.7)


# ---- distant hills -------------------------------------------------------------------------------------------
func _make_hills() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 96
	var rings := 5
	var r_in := 2350.0
	var r_out := 3900.0
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.0035
	var pts: Array = []
	for ri in range(rings + 1):
		var row: Array = []
		var t := float(ri) / rings
		var rad := lerpf(r_in, r_out, t)
		for s in segs:
			var a := TAU * s / segs
			var nz := noise.get_noise_2d(cos(a) * 300.0, sin(a) * 300.0) * 0.5 + 0.5
			var ridge := 35.0 + 110.0 * nz
			var hgt := ridge * sin(t * PI * 0.9 + 0.15) if t < 0.9 else 0.0
			row.append(Vector3(cos(a) * rad, hgt - 0.5, sin(a) * rad))
		pts.append(row)
	for ri in rings:
		for s in segs:
			var s2 := (s + 1) % segs
			var a: Vector3 = pts[ri][s]
			var b: Vector3 = pts[ri][s2]
			var c: Vector3 = pts[ri + 1][s2]
			var d: Vector3 = pts[ri + 1][s]
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_ground)
	var mi := MeshInstance3D.new()
	mi.name = "Hills"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
