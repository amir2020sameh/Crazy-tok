class_name Landmarks
extends RefCounted
## Egyptian heritage + four satellite cities, all reached by driving along the avenue "highways" out of the main city:
##   EAST  (+X)  Giza        - the three Great Pyramids + queens' pyramids, the Great Sphinx, small desert town
##   NORTH (-Z)  Luxor       - avenue of ram-headed sphinxes, obelisks, Karnak style pylon gate + columned hall, town
##   WEST  (-X)  Alexandria  - corniche town, Pharos lighthouse standing in the Mediterranean (water + sea wall)
##   SOUTH (+Z)  Aswan       - colourful Nubian houses, the Nile with a bridge + feluccas, Philae temple island,
##                             Abu Simbel facade at the end of the road
## Every road ends in a turn-around plaza.  Everything is merged into a few meshes (vertex colours, shared materials),
## with visibility ranges, and no shadow casting, to stay cheap on phones.

var city: CityGenerator
var rng := RandomNumberGenerator.new()
var body: StaticBody3D
var ext := 0.0
var len := 0.0
var HW := 12.0
var org := Vector3.ZERO                    # origin of the frame currently being built (0 for the main highways)
var road_body: StaticBody3D
var mb_pave := MeshBuilder.new()
var cur_blocks: Array[Vector3] = []
var mb_big := MeshBuilder.new()      # pyramids / sphinx / temples (always visible - huge)
var mb_town := MeshBuilder.new()     # town buildings (range limited)
var mb_lh := MeshBuilder.new()       # lantern (emissive)
var mb_road := MeshBuilder.new()
var mb_water := MeshBuilder.new()
var mat_water: StandardMaterial3D
var _unit_cube: MeshBuilder
var _font: FontFile

const SAND := Color("dcbf86")
const SAND_D := Color("c9a468")
const SAND_L := Color("e8d3a2")
const STONE := Color("cdb88e")
const GOLD := Color("d9b45a")
const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]   # Giza, Luxor, Alexandria, Aswan


static func build(c: CityGenerator) -> void:
	var l := Landmarks.new()
	l.city = c
	l.run()


static func _l(c: Color) -> Color:
	return CityGenerator.lin(c)


func run() -> void:
	rng.seed = 2024
	ext = city.city_half
	len = GameConfig.HIGHWAY_LEN
	HW = GameConfig.AVENUE_W * 0.5
	body = StaticBody3D.new()
	body.name = "LandmarkColliders"
	body.set_meta("grip", 0.9)
	city.add_child(body)
	_unit_cube = MeshBuilder.new()
	_unit_cube.box(Vector3(-0.5, 0, -0.5), Vector3(0.5, 1, 0.5), Color.WHITE)
	mat_water = StandardMaterial3D.new()
	mat_water.vertex_color_use_as_albedo = true
	mat_water.roughness = 0.18
	mat_water.metallic_specular = 0.9
	_font = FontFile.new()
	_font.load_dynamic_font("res://assets/ui/fonts/DejaVuSans-Bold.ttf")
	road_body = StaticBody3D.new()
	road_body.name = "LandmarkRoads"
	road_body.set_meta("grip", 1.0)
	city.add_child(road_body)
	_giza(DIRS[0])
	_luxor(DIRS[1])
	_alexandria(DIRS[2])
	_aswan(DIRS[3])
	for i in 4:
		_plaza(DIRS[i], ext + len)
	# four more cities in the corners, each on a branch highway leaving the last cross street of a satellite city
	var tcb := ext + GameConfig.TOWN_T0 + 12.0 + 3.0 * 110.0
	_branch(DIRS[1], 1.0, tcb, "portsaid")      # Luxor town  -> east  -> north-east corner
	_branch(DIRS[0], 1.0, tcb, "sharm")         # Giza town   -> south -> south-east corner
	_branch(DIRS[3], 1.0, tcb, "siwa")          # Aswan town  -> west  -> south-west corner
	_branch(DIRS[2], 1.0, tcb, "matrouh")       # Alexandria  -> north -> north-west corner
	_commit()


func _commit() -> void:
	_mesh_node("EgyptLandmarks", mb_big, city.mat_prop, 0.0)
	_mesh_node("EgyptPave", mb_pave, city.mat_pave, 0.0)
	_mesh_node("EgyptLantern", mb_lh, city.mat_lamp, 0.0)
	_mesh_node("EgyptPlazas", mb_road, city.mat_road, 0.0)
	_mesh_node("EgyptWater", mb_water, mat_water, 0.0)


func _mesh_node(nm: String, mb: MeshBuilder, mat: Material, vis_end: float) -> void:
	if mb.is_empty():
		return
	var mesh := ArrayMesh.new()
	mb.append_to(mesh, mat)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
	city.add_child(mi)


# ---- frame helpers: every feature is described in (t = along the highway, s = sideways, y = up) --------------------
func _yaw(d: Vector3) -> float:
	return atan2(-d.z, d.x)


func _P(d: Vector3, t: float, s: float, y: float = 0.0) -> Vector3:
	return org + Basis(Vector3.UP, _yaw(d)) * Vector3(t, y, s)


## Local point of a sub-object placed at (t0, s0) rotated by ang
func _LP(d: Vector3, t0: float, s0: float, ang: float, lx: float, lz: float, y: float = 0.0) -> Vector3:
	var r := Basis(Vector3.UP, ang) * Vector3(lx, 0, lz)
	return _P(d, t0 + r.x, s0 + r.z, y)


func _col(center: Vector3, size: Vector3, yaw: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	cs.rotation.y = yaw
	body.add_child(cs)


func _ob(mb: MeshBuilder, d: Vector3, t: float, s: float, y: float, size: Vector3, ang: float, col: Color, collide: bool = false) -> void:
	var p := _P(d, t, s, y)
	var yw := _yaw(d) + ang
	mb.append_transformed(_unit_cube, Transform3D(Basis(Vector3.UP, yw) * Basis.from_scale(size), p), _l(col))
	if collide:
		_col(p + Vector3(0, size.y * 0.5, 0), size, yw)


## part of a composite object (local frame: x forward, z sideways)
func _part(mb: MeshBuilder, d: Vector3, t0: float, s0: float, ang: float, lx: float, y: float, lz: float, size: Vector3, col: Color, collide: bool = true) -> void:
	var p := _LP(d, t0, s0, ang, lx, lz, y)
	var yw := _yaw(d) + ang
	mb.append_transformed(_unit_cube, Transform3D(Basis(Vector3.UP, yw) * Basis.from_scale(size), p), _l(col))
	if collide:
		_col(p + Vector3(0, size.y * 0.5, 0), size, yw)


## tapered box / pyramid (w1 = d1 = 0 gives a pyramid). banded for a block-course look.
func _frustum(mb: MeshBuilder, d: Vector3, t0: float, s0: float, ang: float, lx: float, lz: float, w0: float, d0: float, w1: float, d1: float, h: float, col: Color, bands: int = 1, collide: bool = true, cap: bool = true) -> void:
	var o := _LP(d, t0, s0, ang, lx, lz)
	var yw := _yaw(d) + ang
	var rot := Basis(Vector3.UP, yw)
	var cen := Vector3.ZERO
	var signs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k in bands:
		var f0 := float(k) / bands
		var f1 := float(k + 1) / bands
		var y0 := h * f0
		var y1 := h * f1
		var a0 := Vector2(lerpf(w0, w1, f0), lerpf(d0, d1, f0)) * 0.5
		var a1 := Vector2(lerpf(w0, w1, f1), lerpf(d0, d1, f1)) * 0.5
		var tint := _l(col) * (0.93 + 0.14 * float((k * 7 + 3) % 5) / 4.0)
		tint.a = 1.0
		for i in 4:
			var j := (i + 1) % 4
			var sa: Vector2 = signs[i]
			var sb: Vector2 = signs[j]
			var p0 := o + rot * Vector3(sa.x * a0.x, y0, sa.y * a0.y)
			var p1 := o + rot * Vector3(sb.x * a0.x, y0, sb.y * a0.y)
			var p2 := o + rot * Vector3(sb.x * a1.x, y1, sb.y * a1.y)
			var p3 := o + rot * Vector3(sa.x * a1.x, y1, sa.y * a1.y)
			var mid := (sa + sb) * 0.5
			var out := rot * Vector3(mid.x, 0.35, mid.y)
			mb.quad(p0, p1, p2, p3, tint, out)
	if cap and (w1 > 0.3 or d1 > 0.3):
		var q: Array[Vector3] = []
		for i in 4:
			var sa: Vector2 = signs[i]
			q.append(o + rot * Vector3(sa.x * w1 * 0.5, h, sa.y * d1 * 0.5))
		mb.quad(q[0], q[1], q[2], q[3], _l(col) * 1.05, Vector3.UP)
	if collide:
		var pts := PackedVector3Array()
		for i in 4:
			var sa: Vector2 = signs[i]
			pts.append(o + rot * Vector3(sa.x * w0 * 0.5, 0.0, sa.y * d0 * 0.5))
			pts.append(o + rot * Vector3(sa.x * w1 * 0.5, h, sa.y * d1 * 0.5))
		var cs := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = pts
		cs.shape = cv
		body.add_child(cs)


# ---- Giza ----------------------------------------------------------------------------------------------------
func _pyramid(d: Vector3, t: float, s: float, base: float, h: float, ang: float = 0.0) -> void:
	_frustum(mb_big, d, t, s, ang, 0, 0, base, base, 0.0, 0.0, h, SAND, 10, true, false)
	# darker lower casing course + a pale capstone
	_frustum(mb_big, d, t, s, ang, 0, 0, base * 1.004, base * 1.004, base * 0.93, base * 0.93, h * 0.07, SAND_D, 1, false, false)


func _sphinx(d: Vector3, t0: float, s0: float, ang: float, k: float) -> void:
	var p := [
		# [lx, y, lz, sx, sy, sz, colour]
		[0.0, 0.0, 0.0, 62.0, 1.6, 22.0, STONE.darkened(0.12)],        # plinth
		[-9.0, 1.6, 0.0, 30.0, 9.0, 12.0, SAND],                       # body
		[-17.0, 6.0, 0.0, 12.0, 6.0, 11.0, SAND_L],                    # haunch
		[16.0, 1.6, 3.8, 24.0, 4.8, 3.8, SAND],                        # fore paws
		[16.0, 1.6, -3.8, 24.0, 4.8, 3.8, SAND],
		[4.0, 1.6, 0.0, 6.5, 14.5, 8.0, SAND],                         # chest + neck
		[5.0, 15.0, 0.0, 5.5, 7.5, 6.0, SAND_L],                       # head
		[8.2, 17.0, 0.0, 1.6, 2.6, 1.8, SAND_D],                       # nose / face
		[3.0, 13.0, 0.0, 3.0, 11.0, 11.5, SAND_D],                     # nemes drape
		[5.6, 14.0, 4.2, 4.2, 9.0, 1.6, SAND_D],                       # nemes lappets
		[5.6, 14.0, -4.2, 4.2, 9.0, 1.6, SAND_D],
	]
	for e in p:
		_part(mb_big, d, t0, s0, ang, e[0] * k, e[1] * k, e[2] * k, Vector3(e[3], e[4], e[5]) * k, e[6])


func _giza(d: Vector3) -> void:
	var T := ext + 520.0
	_pyramid(d, T - 20.0, 360.0, 138.0, 87.0)             # Khufu
	_pyramid(d, T + 160.0, 395.0, 126.0, 82.0)            # Khafre
	_pyramid(d, T + 305.0, 425.0, 66.0, 42.0)             # Menkaure
	for i in 3:
		_pyramid(d, T - 70.0 + i * 38.0, 270.0, 26.0, 16.0)   # queens' pyramids
	_sphinx(d, T - 40.0, 105.0, PI * 0.5, 1.15)           # looks at the road
	_city_grid(d, ext + GameConfig.TOWN_T0, 0, "Giza", "GIZA", "الجيزة")

# ---- Luxor ---------------------------------------------------------------------------------------------------
func _ram(d: Vector3, t: float, s: float, ang: float) -> void:
	_part(mb_big, d, t, s, ang, 0.0, 0.0, 0.0, Vector3(4.2, 0.5, 1.8), STONE, false)
	_part(mb_big, d, t, s, ang, -0.3, 0.5, 0.0, Vector3(3.2, 1.4, 1.2), SAND, true)
	_part(mb_big, d, t, s, ang, 1.7, 0.5, 0.0, Vector3(1.0, 2.0, 0.9), SAND_L, false)
	_part(mb_big, d, t, s, ang, 2.0, 1.9, 0.0, Vector3(1.0, 0.9, 0.9), SAND_D, false)


func _temple(d: Vector3, t0: float, s0: float, ang: float, k: float) -> void:
	# local frame: x forward from the pylon plane, z sideways.  gate opening 24 k wide.
	var gate := (2.0 * HW + 8.0) * k
	for sg: float in [-1.0, 1.0]:
		var zc: float = sg * (gate * 0.5 + 15.0 * k)
		_frustum(mb_big, d, t0, s0, ang, 0.0, zc, 10.0 * k, 30.0 * k, 8.0 * k, 25.0 * k, 36.0 * k, SAND, 5)
		_part(mb_big, d, t0, s0, ang, 0.0, 36.0 * k, zc, Vector3(11.0, 1.4, 31.0) * k, SAND_D, false)       # cornice
	_part(mb_big, d, t0, s0, ang, 0.0, 30.0 * k, 0.0, Vector3(9.0 * k, 6.0 * k, gate + 4.0 * k), SAND_L, false)     # lintel over the gate
	# hall: two rows of giant columns, outer aisle roofed, outer walls
	var n := 6
	for i in n:
		var x := (16.0 + i * 13.0) * k
		for sg: float in [-1.0, 1.0]:
			var p := _LP(d, t0, s0, ang, x, sg * (gate * 0.5 + 2.0 * k))
			_column_at(p, 2.2 * k, 22.0 * k)
			var p2 := _LP(d, t0, s0, ang, x, sg * (gate * 0.5 + 17.0 * k))
			_column_at(p2, 1.8 * k, 16.0 * k)
	var hall_len := (16.0 + (n - 1) * 13.0 + 8.0) * k
	for sg: float in [-1.0, 1.0]:
		_part(mb_big, d, t0, s0, ang, hall_len * 0.5 + 4.0 * k, 16.0 * k, sg * (gate * 0.5 + 17.0 * k), Vector3(hall_len, 2.0 * k, 26.0 * k), SAND_L, false)       # roof of the aisle
		_part(mb_big, d, t0, s0, ang, hall_len * 0.5 + 4.0 * k, 0.0, sg * (gate * 0.5 + 31.0 * k), Vector3(hall_len, 18.0 * k, 2.0 * k), SAND_D, true)               # outer wall
		_part(mb_big, d, t0, s0, ang, hall_len * 0.5 + 4.0 * k, 22.0 * k, sg * (gate * 0.5 + 2.0 * k), Vector3(hall_len, 1.8 * k, 4.4 * k), SAND_L, false)          # architrave
	# obelisks in front of the pylon
	for sg: float in [-1.0, 1.0]:
		var q := _LP(d, t0, s0, ang, -16.0 * k, sg * (gate * 0.5 + 10.0 * k))
		_obelisk_at(q, 30.0 * k)


func _column_at(p: Vector3, r: float, h: float) -> void:
	var c := _l(SAND)
	mb_big.cylinder(p, r * 1.3, r * 1.3, 0.7, 10, c * 0.85)
	mb_big.cylinder(p + Vector3(0, 0.7, 0), r, r * 0.9, h - 3.4, 10, c)
	mb_big.cylinder(p + Vector3(0, h - 2.7, 0), r * 0.9, r * 1.5, 2.2, 10, c * 1.05)
	mb_big.box(p + Vector3(-r * 1.5, h - 0.5, -r * 1.5), p + Vector3(r * 1.5, h, r * 1.5), c * 0.9)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r * 1.05
	cy.height = h
	cs.shape = cy
	cs.position = p + Vector3(0, h * 0.5, 0)
	body.add_child(cs)


func _obelisk_at(p: Vector3, h: float) -> void:
	var c := _l(SAND_L)
	mb_big.box(p + Vector3(-h * 0.09, 0, -h * 0.09), p + Vector3(h * 0.09, h * 0.05, h * 0.09), c * 0.85)
	mb_big.cylinder(p + Vector3(0, h * 0.05, 0), h * 0.055, h * 0.036, h * 0.82, 4, c)
	mb_big.cylinder(p + Vector3(0, h * 0.87, 0), h * 0.036, 0.05, h * 0.1, 4, _l(GOLD))
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = h * 0.06
	cy.height = h
	cs.shape = cy
	cs.position = p + Vector3(0, h * 0.5, 0)
	body.add_child(cs)


func _luxor(d: Vector3) -> void:
	var tp := ext + 440.0                       # pylon plane
	var t := ext + 40.0
	while t < tp - 30.0:                        # avenue of ram-headed sphinxes
		for sg: float in [-1.0, 1.0]:
			_ram(d, t, sg * (HW + 7.5), PI * 0.5 * sg)
		t += 15.0
	_temple(d, tp, 0.0, 0.0, 1.0)
	_city_grid(d, ext + GameConfig.TOWN_T0, 1, "Luxor", "LUXOR", "الأقصر")

# ---- Alexandria ----------------------------------------------------------------------------------------------
func _alexandria(d: Vector3) -> void:
	_city_grid(d, ext + GameConfig.TOWN_T0, 2, "Alexandria", "ALEXANDRIA", "الإسكندرية")
	var wall_t := ext + len + 78.0
	_sea(d, wall_t, 1500.0 - wall_t + ext, 300.0, Color("1d6f93"))
	var tt := wall_t + 150.0
	_ob(mb_big, d, tt, 0.0, 0.0, Vector3(70.0, 3.0, 70.0), 0.0, STONE.darkened(0.2))
	_ob(mb_big, d, tt, 0.0, 3.0, Vector3(46.0, 24.0, 46.0), 0.0, SAND)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(mb_big, d, tt + sx * 24.0, sz * 24.0, 3.0, Vector3(9.0, 32.0, 9.0), 0.0, SAND_D)
	_frustum(mb_big, d, tt, 0.0, 0.0, 0, 0, 30.0, 30.0, 22.0, 22.0, 48.0, SAND_L, 4, false, false)
	var pc := _P(d, tt, 0.0, 27.0)
	mb_big.cylinder(pc + Vector3(0, 48.0, 0), 14.0, 12.0, 30.0, 8, _l(SAND))
	mb_big.cylinder(pc + Vector3(0, 78.0, 0), 8.0, 8.0, 20.0, 12, _l(SAND_L))
	mb_big.box(pc + Vector3(-10, 98, -10), pc + Vector3(10, 99.5, 10), _l(SAND_D))
	mb_lh.cylinder(pc + Vector3(0, 99.5, 0), 4.5, 4.5, 6.0, 8, Color(1, 0.9, 0.55))
	mb_big.cylinder(pc + Vector3(0, 105.5, 0), 5.6, 0.3, 5.0, 8, _l(GOLD))
	_col(_P(d, tt, 0.0, 40.0), Vector3(70, 80, 70), _yaw(d))

# ---- Aswan -----------------------------------------------------------------------------------------------------
func _aswan(d: Vector3) -> void:
	var rt := ext + 500.0
	var rw := 90.0
	_water(d, rt, rt + rw, -400.0, -(HW + 2.0), Color("2a7fa8"))
	_water(d, rt, rt + rw, HW + 2.0, 400.0, Color("2a7fa8"))
	for sg: float in [-1.0, 1.0]:
		_ob(mb_big, d, rt + rw * 0.5, sg * (HW + 1.9), 0.0, Vector3(rw, 1.4, 0.8), 0.0, STONE, true)
		for k in 6:
			_ob(mb_big, d, rt + 4.0 + k * (rw - 8.0) / 5.0, sg * (HW + 1.9), 0.0, Vector3(1.6, 3.2, 1.6), 0.0, STONE.lightened(0.1))
	for k in 5:
		var tt := rt + 12.0 + rng.randf() * (rw - 24.0)
		var ss := (30.0 + rng.randf() * 200.0) * (1.0 if k % 2 == 0 else -1.0)
		_felucca(d, tt, ss, rng.randf() * 0.6 - 0.3)
	_ob(mb_big, d, rt + rw * 0.5, 110.0, 0.0, Vector3(60.0, 2.4, 70.0), 0.0, STONE.darkened(0.15), true)
	_temple(d, rt + rw * 0.5 - 14.0, 85.0, -PI * 0.5, 0.45)
	_city_grid(d, ext + GameConfig.TOWN_T0, 3, "Aswan", "ASWAN", "أسوان")
	var ct := ext + len + 120.0
	_frustum(mb_big, d, ct, 0.0, 0.0, 0, 0, 44.0, 110.0, 30.0, 84.0, 52.0, SAND_D, 4)
	_ob(mb_big, d, ct - 22.3, 0.0, 0.0, Vector3(0.6, 15.0, 7.0), 0.0, Color("2a2018"))
	for i in 4:
		_colossus(d, ct - 28.0, (i - 1.5) * 24.0, PI, 1.0)

func _colossus(d: Vector3, t: float, s: float, ang: float, k: float) -> void:
	_part(mb_big, d, t, s, ang, 0.0, 0.0, 0.0, Vector3(6.0, 3.0, 8.0) * k, STONE, true)
	_part(mb_big, d, t, s, ang, 0.0, 3.0, 0.0, Vector3(5.5, 8.0, 8.0) * k, SAND, false)
	_part(mb_big, d, t, s, ang, -0.5, 11.0, 0.0, Vector3(4.0, 9.0, 8.5) * k, SAND, false)
	_part(mb_big, d, t, s, ang, -0.5, 20.0, 0.0, Vector3(3.6, 5.0, 4.4) * k, SAND_L, false)
	_part(mb_big, d, t, s, ang, -0.5, 25.0, 0.0, Vector3(3.0, 2.6, 3.4) * k, SAND_D, false)


func _felucca(d: Vector3, t: float, s: float, ang: float) -> void:
	_part(mb_big, d, t, s, ang, 0.0, 0.1, 0.0, Vector3(7.0, 0.9, 1.9), Color("8a5a32"), false)
	_part(mb_big, d, t, s, ang, 0.5, 0.9, 0.0, Vector3(0.18, 7.0, 0.18), Color("5a3a22"), false)
	var a := _LP(d, t, s, ang, 0.0, 0.0, 1.0)
	var b := _LP(d, t, s, ang, 3.4, 0.0, 1.0)
	var c := _LP(d, t, s, ang, 0.5, 0.0, 7.6)
	mb_big.quad(a, b, c, c + Vector3(0, 0.01, 0), _l(Color("f4efe4")), Vector3(0, 0, 1))


# ---- towns -------------------------------------------------------------------------------------------------------
func _minaret(d: Vector3, t: float, s: float) -> void:
	var p := _P(d, t, s)
	var c := _l(Color("efe5cf"))
	mb_town.cylinder(p, 3.0, 3.0, 3.0, 8, c * 0.9)
	mb_town.cylinder(p + Vector3(0, 3, 0), 1.9, 1.5, 28.0, 8, c)
	mb_town.cylinder(p + Vector3(0, 31, 0), 2.6, 2.6, 0.7, 8, _l(GOLD))
	mb_town.cylinder(p + Vector3(0, 31.7, 0), 1.4, 1.2, 7.0, 8, c)
	mb_town.cylinder(p + Vector3(0, 38.7, 0), 1.5, 0.05, 4.0, 8, _l(Color("2a8f86")))
	_col(p + Vector3(0, 20, 0), Vector3(6, 40, 6), 0.0)


# ---- signs, water, plazas ----------------------------------------------------------------------------------------
func _gantry(d: Vector3, t: float, en: String, ar: String) -> void:
	var dark := Color("55595e")
	for sg: float in [-1.0, 1.0]:
		_ob(mb_big, d, t, sg * (HW + 3.6), 0.0, Vector3(0.5, 8.0, 0.5), 0.0, dark, true)
	_ob(mb_big, d, t, 0.0, 6.2, Vector3(0.4, 2.8, 2.0 * HW + 8.0), 0.0, Color("1b6b3a"))
	_ob(mb_big, d, t - 0.21, 0.0, 6.4, Vector3(0.05, 0.12, 2.0 * HW + 7.0), 0.0, Color("f0f0f0"))
	var lbl := Label3D.new()
	lbl.text = en + "\n" + ar
	lbl.font = _font
	lbl.font_size = 90
	lbl.pixel_size = 0.018
	lbl.outline_size = 0
	lbl.modulate = Color(1, 1, 1)
	lbl.shaded = false
	lbl.double_sided = false
	lbl.position = _P(d, t - 0.25, 0.0, 7.6)
	lbl.rotation.y = atan2(-d.x, -d.z)
	city.add_child(lbl)


func _water(d: Vector3, t0: float, t1: float, s0: float, s1: float, col: Color) -> void:
	var y := 0.12
	var a := _P(d, t0, s0, y)
	var b := _P(d, t0, s1, y)
	var c := _P(d, t1, s1, y)
	var e := _P(d, t1, s0, y)
	mb_water.quad(a, b, c, e, _l(col), Vector3.UP)


func _plaza(d: Vector3, t0: float) -> void:
	var t1 := t0 + 70.0
	_rq(d, t0, t1, -(HW + 30.0), HW + 30.0, true, false)
	var c := _P(d, t0 + 35.0, 0.0)
	mb_big.cylinder(c, 8.0, 8.0, 0.35, 18, _l(Color("a09a8c")))
	mb_big.cylinder(c + Vector3(0, 0.35, 0), 7.2, 7.2, 0.05, 18, _l(Color("5b8a4a")))
	_obelisk_at(c + Vector3(0, 0.4, 0), 14.0)
	_station(d, t0)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 7.5
	cy.height = 1.0
	cs.shape = cy
	cs.position = c + Vector3(0, 0.5, 0)
	body.add_child(cs)



func _seg_t(d: Vector3, t0: float, t1: float, s: float) -> void:
	var a := _P(d, t0, s)
	var b := _P(d, t1, s)
	if absf(d.x) > 0.5:
		city.road_segs.append({"h": true, "c": a.z, "a": minf(a.x, b.x), "b": maxf(a.x, b.x)})
	else:
		city.road_segs.append({"h": false, "c": a.x, "a": minf(a.z, b.z), "b": maxf(a.z, b.z)})


func _seg_s(d: Vector3, t: float, s0: float, s1: float) -> void:
	var a := _P(d, t, s0)
	var b := _P(d, t, s1)
	if absf(d.x) > 0.5:
		city.road_segs.append({"h": false, "c": a.x, "a": minf(a.z, b.z), "b": maxf(a.z, b.z)})
	else:
		city.road_segs.append({"h": true, "c": a.z, "a": minf(a.x, b.x), "b": maxf(a.x, b.x)})


## Small gas station on the turn-around plaza (right-hand side as you arrive) - refuels like the ones in the main city.
func _station(d: Vector3, t0: float) -> void:
	var ta := t0 + 13.0
	var tb := t0 + 25.0
	var red := Color("c0392b")
	_ob(mb_big, d, (ta + tb) * 0.5, 7.5, 4.6, Vector3(tb - ta + 2.0, 0.5, 11.0), 0.0, Color("f2f2f0"))
	_ob(mb_big, d, (ta + tb) * 0.5, 7.5, 5.1, Vector3(tb - ta + 2.0, 0.25, 11.2), 0.0, red)
	for tt: float in [ta, tb]:
		_ob(mb_big, d, tt, 12.2, 0.0, Vector3(0.5, 4.6, 0.5), 0.0, Color("c8c8c8"))
	_ob(mb_big, d, (ta + tb) * 0.5, 10.6, GameConfig.CURB_H, Vector3(tb - ta, 0.25, 2.0), 0.0, Color("8a8a8a"), true)
	for k in 2:
		_ob(mb_big, d, ta + 3.0 + k * 6.0, 10.6, GameConfig.CURB_H + 0.25, Vector3(0.9, 1.5, 0.6), 0.0, red)
	var a := _P(d, ta - 1.0, 2.6)
	var b := _P(d, tb + 1.0, 10.0)
	var tw := _P(d, ta + 3.0, 6.7, 0.45)
	city.extra_stations.append({
		"pos": _P(d, (ta + tb) * 0.5, 6.7, 0.45),
		"zone": Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z))),
		"tow_pos": tw, "tow_yaw": atan2(-d.x, -d.z) + PI})


# ---- roads, city grids, branch highways ----------------------------------------------------------------------------
## Asphalt rectangle in frame coordinates (t0..t1 along, s0..s1 across); road_body gets the collision slab.
func _rq(d: Vector3, t0: float, t1: float, s0: float, s1: float, junction: bool, zebra: bool, runs_along_t: bool = true) -> void:
	var p0 := _P(d, t0, s0)
	var p1 := _P(d, t1, s1)
	var x0 := minf(p0.x, p1.x)
	var x1 := maxf(p0.x, p1.x)
	var z0 := minf(p0.z, p1.z)
	var z1 := maxf(p0.z, p1.z)
	var along_x := (absf(d.x) > 0.5) == runs_along_t
	city._road_quad(mb_road, x0, x1, z0, z1, along_x, false, junction, zebra)
	city._static_box(road_body, Vector3((x0 + x1) * 0.5, -1.0, (z0 + z1) * 0.5), Vector3(x1 - x0, 2.0, z1 - z0))


## Raised sidewalk platform (bevelled so wheels roll up the kerb) for one block.
func _platform(d: Vector3, t0: float, t1: float, s0: float, s1: float) -> void:
	var p0 := _P(d, t0, s0)
	var p1 := _P(d, t1, s1)
	var mn := Vector3(minf(p0.x, p1.x), 0.0, minf(p0.z, p1.z))
	var mx := Vector3(maxf(p0.x, p1.x), GameConfig.CURB_H, maxf(p0.z, p1.z))
	city._pave_box(mb_pave, mn, mx)
	var bev := GameConfig.CURB_BEVEL
	var pts := PackedVector3Array()
	for sx: float in [0.0, 1.0]:
		for sz: float in [0.0, 1.0]:
			var ox: float = mn.x if sx == 0.0 else mx.x
			var oz: float = mn.z if sz == 0.0 else mx.z
			pts.append(Vector3(ox, 0.0, oz))
			pts.append(Vector3(ox + (bev if sx == 0.0 else -bev), mx.y, oz + (bev if sz == 0.0 else -bev)))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	body.add_child(cs)


func _bld(d: Vector3, tc: float, sc: float, wt: float, ws: float, out_axis: int, out_sign: float, style: int, pal: Array) -> void:
	var floors := rng.randi_range(2, 5) if style != 3 else rng.randi_range(1, 2)
	if style == 2:
		floors += 1
	var h := floors * 3.1 + 0.6
	var col: Color = pal[rng.randi() % pal.size()]
	var y0 := GameConfig.CURB_H
	_ob(mb_town, d, tc, sc, y0, Vector3(wt, h, ws), 0.0, col, true)
	_ob(mb_town, d, tc, sc, y0 + h, Vector3(wt + 0.6, 0.5, ws + 0.6), 0.0, col.darkened(0.15))
	if style == 3:
		var pc := _P(d, tc, sc, y0 + h)
		mb_town.sphere(pc + Vector3(0, 0.2, 0), Vector3(wt * 0.34, 3.0, ws * 0.34), 3, 8, _l(col.lightened(0.25)), true)
		return
	var glass := Color("2f4a5e")
	for f in floors:
		var wy := y0 + 1.0 + f * 3.1 + 0.9
		if out_axis == 1:     # outward = along s
			_ob(mb_town, d, tc, sc + out_sign * (ws * 0.5 + 0.04), wy, Vector3(wt * 0.72, 1.5, 0.1), 0.0, glass)
		else:
			_ob(mb_town, d, tc + out_sign * (wt * 0.5 + 0.04), sc, wy, Vector3(0.1, 1.5, ws * 0.72), 0.0, glass)
	if rng.randf() < 0.6:
		var aw: Color = [Color("c62828"), Color("1565c0"), Color("2e7d32"), Color("f9a825")][rng.randi() % 4]
		if out_axis == 1:
			_ob(mb_town, d, tc, sc + out_sign * (ws * 0.5 + 0.5), y0 + 3.0, Vector3(wt * 0.8, 0.15, 1.0), 0.0, aw)
		else:
			_ob(mb_town, d, tc + out_sign * (wt * 0.5 + 0.5), sc, y0 + 3.0, Vector3(1.0, 0.15, ws * 0.8), 0.0, aw)


## Fill one block rectangle with perimeter buildings around a palm courtyard.
func _block(d: Vector3, ta: float, tb: float, sa: float, sb: float, style: int, pal: Array) -> void:
	_platform(d, ta, tb, sa, sb)
	cur_blocks.append(_P(d, (ta + tb) * 0.5, (sa + sb) * 0.5))
	var inset := 4.0
	var depth := 16.0
	for e in 2:                                   # strips along t at both s edges
		var sc := sa + inset + depth * 0.5 if e == 0 else sb - inset - depth * 0.5
		var t := ta + inset
		while t < tb - inset - 6.0:
			var w := minf(rng.randf_range(13.0, 21.0), tb - inset - t)
			_bld(d, t + w * 0.5, sc, w, depth, 1, -1.0 if e == 0 else 1.0, style, pal)
			t += w + rng.randf_range(0.5, 2.0)
	for e in 2:                                   # strips along s at both t edges (between the two strips above)
		var tc := ta + inset + depth * 0.5 if e == 0 else tb - inset - depth * 0.5
		var s := sa + inset + depth + 1.0
		while s < sb - inset - depth - 7.0:
			var w := minf(rng.randf_range(13.0, 21.0), sb - inset - depth - 1.0 - s)
			_bld(d, tc, s + w * 0.5, depth, w, 0, -1.0 if e == 0 else 1.0, style, pal)
			s += w + rng.randf_range(0.5, 2.0)
	for i in 3:                                   # courtyard palms
		var p := _P(d, lerpf(ta + 24.0, tb - 24.0, rng.randf()), lerpf(sa + 24.0, sb - 24.0, rng.randf()), GameConfig.CURB_H)
		mb_town.append_transformed(city._tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))


## A paved six-lane city on both sides of the highway axis (s = 0): three block columns x two sides, cross streets,
## parallel streets at s = +-110, zebra crossings and junctions.  Everything is vertex-coloured and merged.
func _city_grid(d: Vector3, t0: float, style: int, nm: String, en: String, ar: String) -> void:
	mb_town = MeshBuilder.new()
	cur_blocks = []
	var pal: Array
	match style:
		0: pal = [Color("d9b98a"), Color("e8d3a2"), Color("c9a07a"), Color("ddc9a0"), Color("b99a74")]
		1: pal = [Color("d7a77c"), Color("e3c9a0"), Color("c98f62"), Color("e8d8b0"), Color("b88260")]
		2: pal = [Color("f1ede2"), Color("e6dfcc"), Color("d8e2e6"), Color("f4e8d0"), Color("cfd8d8")]
		_: pal = [Color("e8742c"), Color("2a9d8f"), Color("e9c46a"), Color("d94f70"), Color("4a90c2"), Color("f4a261")]
	var tcs: Array[float] = []
	for k in 4:
		tcs.append(t0 + 12.0 + k * 110.0)
	var ss: Array[float] = [-110.0, 0.0, 110.0]
	for sp in ss:                                 # streets along t (parallel to the highway), between junctions
		for k in 3:
			_rq(d, tcs[k] + 12.0, tcs[k + 1] - 12.0, sp - 12.0, sp + 12.0, false, true, true)
		for k in 4:
			_rq(d, tcs[k] - 12.0, tcs[k] + 12.0, sp - 12.0, sp + 12.0, true, false)
	for k in 4:                                   # cross streets between the parallel streets
		for j in 2:
			_rq(d, tcs[k] - 12.0, tcs[k] + 12.0, ss[j] + 12.0, ss[j + 1] - 12.0, false, true, false)
	for k in 3:                                   # blocks: 3 columns x 2 rows
		for j in 2:
			_block(d, tcs[k] + 12.0, tcs[k + 1] - 12.0, ss[j] + 12.0, ss[j + 1] - 12.0, style, pal)
	# driveable centre lines (traffic + passengers): the two side streets and the four cross streets
	for sp: float in [-110.0, 110.0]:
		_seg_t(d, tcs[0], tcs[3], sp)
	for k in 4:
		_seg_s(d, tcs[k], -110.0, 110.0)
	city.districts.append({"name": nm, "ar": ar, "blocks": cur_blocks.duplicate(), "half": 43.0, "outs": [{"pos": _P(d, t0 - 14.0, 0.0), "dir": -d}]})
	_minaret(d, tcs[1] + 40.0, 57.0)
	_gantry(d, t0 - 14.0, en, ar)
	_mesh_node("City_" + nm, mb_town, city.mat_prop, 900.0)
	mb_town = MeshBuilder.new()


# ---- branch highways + corner cities --------------------------------------------------------------------------------
func _rails(d: Vector3, t0: float, t1: float) -> void:
	var steel := _l(Color("aeb4ba"))
	var post := _l(Color("6b7075"))
	for sg: float in [-1.0, 1.0]:
		var off: float = sg * (HW + 1.1)
		var a := _P(d, t0, off, 0.5)
		var b := _P(d, t1, off, 0.88)
		var mn := Vector3(minf(a.x, b.x) - 0.06, 0.5, minf(a.z, b.z) - 0.06)
		var mx := Vector3(maxf(a.x, b.x) + 0.06, 0.88, maxf(a.z, b.z) + 0.06)
		mb_big.box(mn, mx, steel)
		_col((mn + mx) * 0.5, mx - mn + Vector3(0, 0.3, 0), 0.0)
		var t := t0
		while t < t1:
			mb_big.cylinder(_P(d, t, off + sg * 0.12), 0.06, 0.06, 0.95, 5, post)
			t += 12.0
		t = t0 + 20.0 + (20.0 if sg > 0.0 else 0.0)
		while t < t1 - 10.0:
			var pp := _P(d, t, off + sg * rng.randf_range(2.2, 4.0))
			mb_big.append_transformed(city._tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(pp.x, 0.0, pp.z)))
			t += 38.0 + rng.randf() * 14.0


func _branch(pd: Vector3, sgn: float, tc: float, key: String) -> void:
	var d2 := Vector3(-pd.z, 0, pd.x) * sgn
	var org2 := _P(pd, tc, sgn * 122.0)
	var saved := org
	org = org2
	var BR := GameConfig.BRANCH_LEN
	_rq(d2, 0.0, BR, -HW, HW, false, false)
	_seg_t(d2, -12.0, BR + GameConfig.TOWN_LEN + 36.0 + 8.0, 0.0)
	_rails(d2, 4.0, BR - 8.0)
	var names := {
		"portsaid": ["PORT SAID", "بورسعيد", 2], "sharm": ["SHARM EL SHEIKH", "شرم الشيخ", 3],
		"siwa": ["SIWA", "سيوة", 1], "matrouh": ["MARSA MATROUH", "مرسى مطروح", 2]}
	var nfo: Array = names[key]
	_city_grid(d2, BR, int(nfo[2]), key, String(nfo[0]), String(nfo[1]))
	var pt := BR + GameConfig.TOWN_LEN + 36.0
	_plaza(d2, pt)
	var te := pt + 78.0
	match key:
		"portsaid":
			_sea(d2, te, 430.0, 260.0, Color("2a7fa8"))
			_striped_lighthouse(d2, te + 80.0, 0.0)
			_ship(d2, te + 250.0, -90.0)
		"sharm":
			_sea(d2, te, 430.0, 260.0, Color("19a0b8"))
			for i in 7:
				_felucca(d2, te + 40.0 + rng.randf() * 300.0, (rng.randf() - 0.5) * 380.0, rng.randf() * 1.2 - 0.6)
			_parasols(d2, te - 6.0, 40)
		"matrouh":
			_sea(d2, te, 430.0, 260.0, Color("22b2c4"))
			_parasols(d2, te - 6.0, 40)
		"siwa":
			_shali(d2, pt + 130.0, 0.0)
			_water(d2, pt + 60.0, pt + 200.0, 70.0, 220.0, Color("2f9a9a"))       # oasis lake
			for i in 12:
				var pp := _P(d2, pt + 50.0 + rng.randf() * 170.0, 60.0 + rng.randf() * 170.0)
				mb_big.append_transformed(city._tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(pp.x, 0.0, pp.z)))
	org = saved


func _sea(d: Vector3, t0: float, depth: float, half_w: float, col: Color) -> void:
	_water(d, t0, t0 + depth, -half_w, half_w, col)
	_col(_P(d, t0 + depth * 0.5, 0.0, 1.5), Vector3(depth, 3.0, half_w * 2.0), _yaw(d))
	_ob(mb_big, d, t0 - 1.0, 0.0, 0.0, Vector3(2.4, 1.3, half_w * 2.0), 0.0, STONE)           # sea wall / corniche parapet


func _parasols(d: Vector3, t: float, n: int) -> void:
	var cols := [Color("e63946"), Color("f1c40f"), Color("2a9d8f"), Color("ffffff"), Color("3b82c4")]
	for i in n:
		var s := -240.0 + i * 12.0 + rng.randf() * 4.0
		var p := _P(d, t - rng.randf() * 10.0, s)
		mb_big.cylinder(p, 0.05, 0.05, 2.3, 4, _l(Color("e8e4d8")))
		mb_big.cylinder(p + Vector3(0, 2.2, 0), 1.7, 0.05, 0.6, 8, _l(cols[i % cols.size()]))


func _striped_lighthouse(d: Vector3, t: float, s: float) -> void:
	_ob(mb_big, d, t, s, 0.0, Vector3(40.0, 2.5, 40.0), 0.0, STONE.darkened(0.2), true)
	var p := _P(d, t, s, 2.5)
	for k in 6:
		var c := Color("f4f1ea") if k % 2 == 0 else Color("c8352f")
		mb_big.cylinder(p + Vector3(0, k * 8.0, 0), 7.0 - k * 0.7, 6.3 - k * 0.7, 8.0, 12, _l(c))
	mb_big.box(p + Vector3(-5.5, 48.0, -5.5), p + Vector3(5.5, 49.2, 5.5), _l(Color("333333")))
	mb_lh.cylinder(p + Vector3(0, 49.2, 0), 3.0, 3.0, 4.5, 8, Color(1, 0.9, 0.55))
	mb_big.cylinder(p + Vector3(0, 53.7, 0), 3.6, 0.2, 3.0, 8, _l(Color("c8352f")))
	_col(_P(d, t, s, 25.0), Vector3(15.0, 50.0, 15.0), _yaw(d))


func _ship(d: Vector3, t: float, s: float) -> void:
	_ob(mb_big, d, t, s, 0.12, Vector3(150.0, 7.0, 24.0), 0.0, Color("30343b"))
	_ob(mb_big, d, t + 55.0, s, 7.0, Vector3(22.0, 16.0, 20.0), 0.0, Color("f2f2f2"))
	var cols := [Color("c0392b"), Color("2980b9"), Color("27ae60"), Color("e67e22"), Color("8e44ad")]
	for i in 7:
		for j in 2:
			_ob(mb_big, d, t - 55.0 + i * 12.0, s + (j - 0.5) * 9.0, 7.0, Vector3(11.0, 5.0, 8.0), 0.0, cols[(i * 2 + j) % cols.size()])


func _shali(d: Vector3, t: float, s: float) -> void:
	# mud-brick Shali fortress: stacked, tapering tiers
	var mud := Color("b08a62")
	_frustum(mb_big, d, t, s, 0.0, 0, 0, 90.0, 70.0, 60.0, 46.0, 18.0, mud, 3)
	_frustum(mb_big, d, t, s, 0.0, 6.0, 0.0, 50.0, 40.0, 34.0, 26.0, 20.0, mud.lightened(0.05), 3, false, false)
	for i in 3:
		_frustum(mb_big, d, t, s, 0.0, -8.0 + i * 8.0, (i - 1) * 10.0, 16.0 - i * 2.0, 14.0, 8.0, 7.0, 26.0 + i * 6.0, mud.darkened(0.06), 2, false, false)
