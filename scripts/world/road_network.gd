class_name RoadNetwork
extends RefCounted
## Lane graph of ALL driveable roads (main city, highways, satellite cities, branch highways).  It is built from the road
## centre lines the world generators register in CityGenerator.road_segs, so it always matches the real roads.
## Nodes sit on the crossings of the X coordinates of all vertical roads and the Z coordinates of all horizontal roads;
## a node is a real junction when it has three or four roads, a pass-through point when it only has two.
## Every road is 24 m (6 lanes); traffic uses the middle lane of its right-hand side (Egypt drives on the RIGHT).
## Directions: 0 = +X (east), 1 = +Z (south), 2 = -X (west), 3 = -Z (north).

const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const DI := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const W := 24.0
const LANE := 6.72                # centre of the driving lane from the road centre line
const TURN_SAMPLES := 8

var xs: Array[float] = []
var zs: Array[float] = []
var nx := 0
var nz := 0
var edges: Array = []             # every driveable edge: [prev node, node, dir, from point, to point]
var signal_nodes: Array[Vector2i] = []
var _nbr: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]   # per direction: neighbour node index (or -1)
var _sig := {}
var _round := Vector2i(-1, -1)


static func _q(v: float) -> float:
	return snappedf(v, 0.01)


func setup(segs: Array) -> void:
	var xset := {}
	var zset := {}
	for s in segs:
		var c := _q(float(s["c"]))
		var a := _q(float(s["a"]))
		var b := _q(float(s["b"]))
		if bool(s["h"]):
			zset[c] = true
			xset[a] = true
			xset[b] = true
		else:
			xset[c] = true
			zset[a] = true
			zset[b] = true
	var kx: Array = xset.keys()
	var kz: Array = zset.keys()
	kx.sort()
	kz.sort()
	for v in kx:
		xs.append(float(v))
	for v in kz:
		zs.append(float(v))
	nx = xs.size()
	nz = zs.size()
	var xi := {}
	var zi := {}
	for i in nx:
		xi[xs[i]] = i
	for j in nz:
		zi[zs[j]] = j
	# a node is real where two roads cross or a road ends - NOT at every coordinate some other road happens to use
	var hcov := PackedByteArray()
	var vcov := PackedByteArray()
	var real := PackedByteArray()
	hcov.resize(nx * nz)
	vcov.resize(nx * nz)
	real.resize(nx * nz)
	for s in segs:
		var c := _q(float(s["c"]))
		var a := _q(float(s["a"]))
		var b := _q(float(s["b"]))
		if bool(s["h"]):
			var j: int = zi[c]
			for i in range(int(xi[a]), int(xi[b]) + 1):
				hcov[j * nx + i] = 1
			real[j * nx + int(xi[a])] = 1
			real[j * nx + int(xi[b])] = 1
		else:
			var i2: int = xi[c]
			for j2 in range(int(zi[a]), int(zi[b]) + 1):
				vcov[j2 * nx + i2] = 1
			real[int(zi[a]) * nx + i2] = 1
			real[int(zi[b]) * nx + i2] = 1
	for k in nx * nz:
		if hcov[k] == 1 and vcov[k] == 1:
			real[k] = 1
	var n0 := PackedInt32Array()
	var n1 := PackedInt32Array()
	var n2 := PackedInt32Array()
	var n3 := PackedInt32Array()
	n0.resize(nx * nz)
	n1.resize(nx * nz)
	n2.resize(nx * nz)
	n3.resize(nx * nz)
	n0.fill(-1)
	n1.fill(-1)
	n2.fill(-1)
	n3.fill(-1)
	# link consecutive real nodes along every road segment
	for s in segs:
		var c := _q(float(s["c"]))
		var a := _q(float(s["a"]))
		var b := _q(float(s["b"]))
		var last := -1
		if bool(s["h"]):
			var j: int = zi[c]
			for i in range(int(xi[a]), int(xi[b]) + 1):
				if real[j * nx + i] == 0:
					continue
				var k := j * nx + i
				if last >= 0:
					n0[last] = k
					n2[k] = last
				last = k
		else:
			var i2: int = xi[c]
			for j2 in range(int(zi[a]), int(zi[b]) + 1):
				if real[j2 * nx + i2] == 0:
					continue
				var k2 := j2 * nx + i2
				if last >= 0:
					n1[last] = k2
					n3[k2] = last
				last = k2
	_nbr = [n0, n1, n2, n3]
	if xi.has(0.0) and zi.has(0.0):
		_round = Vector2i(int(xi[0.0]), int(zi[0.0]))
	for j in nz:
		for i in nx:
			var p := Vector2i(i, j)
			for d in 4:
				if edge_ok(p, d):
					var q := neighbor(p, d)
					edges.append([p, q, d, exit_point(p, d), entry_point(q, d)])
			if not is_roundabout(p) and edge_ok(p, 0) and edge_ok(p, 1) and edge_ok(p, 2) and edge_ok(p, 3):
				_sig[j * nx + i] = true
				signal_nodes.append(p)


func neighbor(p: Vector2i, e: int) -> Vector2i:
	if p.x < 0 or p.y < 0 or p.x >= nx or p.y >= nz:
		return Vector2i(-1, -1)
	var k: int = (_nbr[e] as PackedInt32Array)[p.y * nx + p.x]
	if k < 0:
		return Vector2i(-1, -1)
	return Vector2i(k % nx, k / nx)


func edge_ok(p: Vector2i, e: int) -> bool:
	return neighbor(p, e).x >= 0


func in_grid(p: Vector2i) -> bool:
	for e in 4:
		if edge_ok(p, e):
			return true
	return false


func node_pos(p: Vector2i) -> Vector3:
	return Vector3(xs[p.x], 0.0, zs[p.y])


func is_roundabout(p: Vector2i) -> bool:
	return p == _round


## Junctions with four roads get traffic lights (not the roundabout).
func is_signalised(p: Vector2i) -> bool:
	return GameConfig.TRAFFIC_LIGHTS and _sig.has(p.y * nx + p.x)


func right_of(d: int) -> Vector3:
	return (DIRS[d] as Vector3).cross(Vector3.UP)


## Where a vehicle driving in direction d LEAVES junction p (on the junction square's edge, in its lane).
func exit_point(p: Vector2i, d: int) -> Vector3:
	var c := node_pos(p)
	return c + (DIRS[d] as Vector3) * (W * 0.5) + right_of(d) * LANE


## Where a vehicle driving in direction d ENTERS junction p.
func entry_point(p: Vector2i, d: int) -> Vector3:
	var c := node_pos(p)
	return c - (DIRS[d] as Vector3) * (W * 0.5) + right_of(d) * LANE


## Allowed manoeuvres at junction p for a vehicle arriving with direction d.
## turn_ok = false for long vehicles (buses) that cannot take tight corners.  Dead ends (the plazas) allow a U-turn.
func exits(p: Vector2i, d: int, turn_ok: bool = true) -> Array[int]:
	var out: Array[int] = []
	var cand: Array[int] = [d, (d + 1) % 4, (d + 3) % 4]
	for e in cand:
		if not edge_ok(p, e):
			continue
		if is_roundabout(p) and e != (d + 1) % 4:
			continue                                       # roundabout: everybody peels off to the right
		if e != d and not turn_ok and not is_roundabout(p):
			continue
		out.append(e)
	if out.is_empty():
		for e in cand:
			if edge_ok(p, e):
				out.append(e)
	if out.is_empty() and edge_ok(p, (d + 2) % 4):
		out.append((d + 2) % 4)                             # dead end: turn around
	return out


## Polyline: [from_pt, junction entry, (curve), junction exit].
func build_path(from_pt: Vector3, p: Vector2i, d: int, e: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var p0 := entry_point(p, d)
	var p2 := exit_point(p, e)
	pts.append(from_pt)
	pts.append(p0)
	if e != d:
		var p1: Vector3
		if e == (d + 2) % 4:                                # U-turn: bulge forward, then come back
			p1 = (p0 + p2) * 0.5 + (DIRS[d] as Vector3) * 14.0
		elif d % 2 == 0:
			p1 = Vector3(p2.x, 0.0, p0.z)
		else:
			p1 = Vector3(p0.x, 0.0, p2.z)
		for k in range(1, TURN_SAMPLES + 1):
			var t := float(k) / float(TURN_SAMPLES + 1)
			pts.append(p0 * (1 - t) * (1 - t) + p1 * 2.0 * (1 - t) * t + p2 * t * t)
	pts.append(p2)
	return pts


## Light phase: 0 = traffic along X may go, 1 = traffic along Z may go, 2 = all red.
const CYCLE := 26.0
static func light_state(axis: int, t: float) -> int:
	# returns 0 green, 1 yellow, 2 red for traffic travelling along `axis` (0 = X, 1 = Z)
	var u := fposmod(t + (0.0 if axis == 0 else CYCLE * 0.5), CYCLE)
	if u < 9.5:
		return 0
	if u < 11.5:
		return 1
	return 2
