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
	_giza(DIRS[0])
	_luxor(DIRS[1])
	_alexandria(DIRS[2])
	_aswan(DIRS[3])
	for i in 4:
		_plaza(DIRS[i], i)
	_commit()


func _commit() -> void:
	_mesh_node("EgyptLandmarks", mb_big, city.mat_prop, 0.0)
	_mesh_node("EgyptTowns", mb_town, city.mat_prop, 1300.0)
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
	return Basis(Vector3.UP, _yaw(d)) * Vector3(t, y, s)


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
	# the Great Pyramids (right of the road, far enough that the highway never touches them)
	_pyramid(d, T - 20.0, 360.0, 138.0, 87.0)             # Khufu
	_pyramid(d, T + 160.0, 395.0, 126.0, 82.0)            # Khafre
	_pyramid(d, T + 305.0, 425.0, 66.0, 42.0)             # Menkaure
	for i in 3:
		_pyramid(d, T - 70.0 + i * 38.0, 270.0, 26.0, 16.0)   # queens' pyramids
	_sphinx(d, T - 40.0, 105.0, PI * 0.5, 1.15)           # looks at the road
	# town just before the end of the highway
	_town(d, ext + 700.0, ext + 930.0, 0)
	_gantry(d, ext + 690.0, "GIZA", "الجيزة")
	_minaret(d, ext + 800.0, 70.0)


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
	_town(d, ext + 700.0, ext + 930.0, 1)
	_gantry(d, ext + 690.0, "LUXOR", "الأقصر")
	_minaret(d, ext + 810.0, -70.0)


# ---- Alexandria ----------------------------------------------------------------------------------------------
func _alexandria(d: Vector3) -> void:
	_town(d, ext + 640.0, ext + 930.0, 2)
	_gantry(d, ext + 630.0, "ALEXANDRIA", "الإسكندرية")
	_minaret(d, ext + 760.0, 70.0)
	# sea beyond the end of the highway + a wall of invisible collision so cars cannot swim
	var wall_t := ext + len + 78.0
	var sea_end := 3200.0 - ext
	_water(d, wall_t, sea_end, -1600.0, 1600.0, Color("1d6f93"))
	_col(_P(d, (wall_t + sea_end) * 0.5, 0.0, 1.5), Vector3(sea_end - wall_t, 3.0, 3200.0), _yaw(d))
	_ob(mb_big, d, wall_t - 1.0, 0.0, 0.0, Vector3(2.4, 1.3, 2800.0), 0.0, STONE)                     # sea wall / corniche parapet
	# Pharos lighthouse on a rock platform
	var tt := wall_t + 150.0
	_ob(mb_big, d, tt, 0.0, 0.0, Vector3(70.0, 3.0, 70.0), 0.0, STONE.darkened(0.2))
	_ob(mb_big, d, tt, 0.0, 3.0, Vector3(46.0, 24.0, 46.0), 0.0, SAND)                                 # fortress / base
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(mb_big, d, tt + sx * 24.0, sz * 24.0, 3.0, Vector3(9.0, 32.0, 9.0), 0.0, SAND_D)
	_frustum(mb_big, d, tt, 0.0, 0.0, 0, 0, 30.0, 30.0, 22.0, 22.0, 48.0, SAND_L, 4, false, false)  # square shaft
	var base_y := 27.0
	var pc := _P(d, tt, 0.0, base_y)
	mb_big.cylinder(pc + Vector3(0, 48.0, 0), 14.0, 12.0, 30.0, 8, _l(SAND))                          # octagon
	mb_big.cylinder(pc + Vector3(0, 78.0, 0), 8.0, 8.0, 20.0, 12, _l(SAND_L))                         # round shaft
	mb_big.box(pc + Vector3(-10, 98, -10), pc + Vector3(10, 99.5, 10), _l(SAND_D))                    # gallery
	mb_lh.cylinder(pc + Vector3(0, 99.5, 0), 4.5, 4.5, 6.0, 8, Color(1, 0.9, 0.55))                   # lantern (glows at night)
	mb_big.cylinder(pc + Vector3(0, 105.5, 0), 5.6, 0.3, 5.0, 8, _l(GOLD))
	_col(_P(d, tt, 0.0, 40.0), Vector3(70, 80, 70), _yaw(d))


# ---- Aswan -----------------------------------------------------------------------------------------------------
func _aswan(d: Vector3) -> void:
	var rt := ext + 500.0
	var rw := 90.0
	# the Nile crosses the road under a bridge
	_water(d, rt, rt + rw, -1700.0, -(HW + 2.0), Color("2a7fa8"))
	_water(d, rt, rt + rw, HW + 2.0, 1700.0, Color("2a7fa8"))
	for sg: float in [-1.0, 1.0]:
		_ob(mb_big, d, rt + rw * 0.5, sg * (HW + 1.9), 0.0, Vector3(rw, 1.4, 0.8), 0.0, STONE, true)           # bridge parapet
		for k in 6:
			_ob(mb_big, d, rt + 4.0 + k * (rw - 8.0) / 5.0, sg * (HW + 1.9), 0.0, Vector3(1.6, 3.2, 1.6), 0.0, STONE.lightened(0.1))
	for k in 5:                                                      # feluccas
		var tt := rt + 12.0 + rng.randf() * (rw - 24.0)
		var ss := (30.0 + rng.randf() * 200.0) * (1.0 if k % 2 == 0 else -1.0)
		_felucca(d, tt, ss, rng.randf() * 0.6 - 0.3)
	# Philae style temple on an island
	_ob(mb_big, d, rt + rw * 0.5, 110.0, 0.0, Vector3(60.0, 2.4, 70.0), 0.0, STONE.darkened(0.15), true)
	_temple(d, rt + rw * 0.5 - 14.0, 85.0, -PI * 0.5, 0.45)
	_town(d, ext + 700.0, ext + 930.0, 3)
	_gantry(d, ext + 690.0, "ASWAN", "أسوان")
	# Abu Simbel facade carved into a cliff
	var ct := ext + 840.0
	_frustum(mb_big, d, ct, -150.0, 0.0, 0, 0, 90.0, 40.0, 70.0, 28.0, 46.0, SAND_D, 4)
	_ob(mb_big, d, ct, -126.0, 0.0, Vector3(7.0, 15.0, 0.6), 0.0, Color("2a2018"))
	for i in 4:
		_colossus(d, ct + (i - 1.5) * 21.0, -122.0, -PI * 0.5, 1.0)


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
func _town(d: Vector3, t0: float, t1: float, style: int) -> void:
	var pal: Array
	match style:
		0: pal = [Color("d9b98a"), Color("e8d3a2"), Color("c9a07a"), Color("ddc9a0"), Color("b99a74")]
		1: pal = [Color("d7a77c"), Color("e3c9a0"), Color("c98f62"), Color("e8d8b0"), Color("b88260")]
		2: pal = [Color("f1ede2"), Color("e6dfcc"), Color("d8e2e6"), Color("f4e8d0"), Color("cfd8d8")]
		_: pal = [Color("e8742c"), Color("2a9d8f"), Color("e9c46a"), Color("d94f70"), Color("4a90c2"), Color("f4a261")]
	var glass := Color("2f4a5e")
	for sg: float in [-1.0, 1.0]:
		for row in 2:
			var t := t0 + rng.randf() * 6.0
			while t < t1:
				var w := rng.randf_range(12.0, 22.0)
				var depth := rng.randf_range(14.0, 20.0)
				var s_in := HW + 8.0 + row * 32.0
				var floors := rng.randi_range(2, 5) if style != 3 else rng.randi_range(1, 2)
				if style == 2:
					floors += 1
				var h := floors * 3.1 + 0.6
				var col: Color = pal[rng.randi() % pal.size()]
				var sc := sg * (s_in + depth * 0.5)
				_ob(mb_town, d, t + w * 0.5, sc, 0.0, Vector3(w, h, depth), 0.0, col, true)
				_ob(mb_town, d, t + w * 0.5, sc, h, Vector3(w + 0.6, 0.5, depth + 0.6), 0.0, col.darkened(0.15))          # parapet slab
				if style == 3:
					_ob(mb_town, d, t + w * 0.5, sg * (s_in - 0.04 + 0.0) + sg * 0.0, 0.0, Vector3(2.2, 2.6, 0.2), 0.0, Color("3a2a22"))
					var pc := _P(d, t + w * 0.5, sc, h)
					mb_town.sphere(pc + Vector3(0, 0.2, 0), Vector3(w * 0.34, 3.0, depth * 0.34), 3, 8, _l(col.lightened(0.25)), true)
				else:
					var sy := sg * (s_in - 0.05)
					for f in floors:
						_ob(mb_town, d, t + w * 0.5, sy, 1.0 + f * 3.1 + 0.9, Vector3(w * 0.72, 1.5, 0.1), 0.0, glass)
					if style != 2 or rng.randf() < 0.5:
						_ob(mb_town, d, t + w * 0.5, sy - sg * 0.5, 3.0, Vector3(w * 0.8, 0.15, 1.0), 0.0, [Color("c62828"), Color("1565c0"), Color("2e7d32"), Color("f9a825")][rng.randi() % 4])
				t += w + rng.randf_range(3.0, 7.0)
	# palms along the verge in town
	var tt := t0
	while tt < t1:
		for sg: float in [-1.0, 1.0]:
			var p := _P(d, tt, sg * (HW + 4.5))
			mb_town.append_transformed(city._tpl_palm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		tt += 18.0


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


func _plaza(d: Vector3, i: int) -> void:
	var t0 := ext + len
	var t1 := t0 + 70.0
	var p0 := _P(d, t0, -(HW + 30.0))
	var p1 := _P(d, t1, HW + 30.0)
	var x0 := minf(p0.x, p1.x)
	var x1 := maxf(p0.x, p1.x)
	var z0 := minf(p0.z, p1.z)
	var z1 := maxf(p0.z, p1.z)
	city._road_quad(mb_road, x0, x1, z0, z1, true, false, true, false)
	var rb := StaticBody3D.new()
	rb.set_meta("grip", 1.0)
	city.add_child(rb)
	city._static_box(rb, Vector3((x0 + x1) * 0.5, -1.0, (z0 + z1) * 0.5), Vector3(x1 - x0, 2, z1 - z0))
	# central monument: round kerb + small obelisk / palm cluster so cars can turn around it
	var c := _P(d, t0 + 35.0, 0.0)
	mb_big.cylinder(c, 8.0, 8.0, 0.35, 18, _l(Color("a09a8c")))
	mb_big.cylinder(c + Vector3(0, 0.35, 0), 7.2, 7.2, 0.05, 18, _l(Color("5b8a4a")))
	_obelisk_at(c + Vector3(0, 0.4, 0), 14.0)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 7.5
	cy.height = 1.0
	cs.shape = cy
	cs.position = c + Vector3(0, 0.5, 0)
	body.add_child(cs)
