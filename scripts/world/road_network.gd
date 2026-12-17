class_name RoadNetwork
extends RefCounted
## Lane graph of the city grid, derived from CityGenerator.line_c / line_w (so it always matches the real roads).
## Nodes are the junctions (i, j) at (line_c[i], line_c[j]).  Egypt drives on the RIGHT, so every road has
## one lane per direction, centred 0.28 x road-width from the road centre line.
## Directions: 0 = +X (east), 1 = +Z (south), 2 = -X (west), 3 = -Z (north).

const DIRS := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const DI := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const LANE_FRAC := 0.28


## offset of a driving lane centre from the road centre line: the middle of 3 lanes on avenues, inner lane on streets
static func _lo(w: float) -> float:
	return w * LANE_FRAC if w > 20.0 else w * 0.14
const TURN_SAMPLES := 8

var line_c: Array[float] = []
var line_w: Array[float] = []
var n := 0
var g := 0                      # index of the central (avenue x avenue) junction = roundabout


func setup(c: Array[float], w: Array[float]) -> void:
	line_c = c
	line_w = w
	n = c.size()
	g = n / 2


func in_grid(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < n and p.y < n


func node_pos(p: Vector2i) -> Vector3:
	return Vector3(line_c[p.x], 0.0, line_c[p.y])


func is_roundabout(p: Vector2i) -> bool:
	return p.x == g and p.y == g


## Junctions that get traffic lights: inner ones only (not the T-junctions on the border, not the roundabout).
func is_signalised(p: Vector2i) -> bool:
	return GameConfig.TRAFFIC_LIGHTS and p.x > 0 and p.y > 0 and p.x < n - 1 and p.y < n - 1 and not is_roundabout(p)


func right_of(d: int) -> Vector3:
	return (DIRS[d] as Vector3).cross(Vector3.UP)


## Where a vehicle driving in direction d LEAVES junction p (on the junction square's edge, in its lane).
func exit_point(p: Vector2i, d: int) -> Vector3:
	var c := node_pos(p)
	var f: Vector3 = DIRS[d]
	var r := right_of(d)
	if d % 2 == 0:
		return Vector3(c.x + f.x * line_w[p.x] * 0.5, 0.0, c.z + r.z * _lo(line_w[p.y]))
	return Vector3(c.x + r.x * _lo(line_w[p.x]), 0.0, c.z + f.z * line_w[p.y] * 0.5)


## Where a vehicle driving in direction d ENTERS junction p.
func entry_point(p: Vector2i, d: int) -> Vector3:
	var c := node_pos(p)
	var f: Vector3 = DIRS[d]
	var r := right_of(d)
	if d % 2 == 0:
		return Vector3(c.x - f.x * line_w[p.x] * 0.5, 0.0, c.z + r.z * _lo(line_w[p.y]))
	return Vector3(c.x + r.x * _lo(line_w[p.x]), 0.0, c.z - f.z * line_w[p.y] * 0.5)


## Allowed manoeuvres at junction p for a vehicle arriving with direction d.
## Returns exit directions.  turn_ok = false for long vehicles (buses) that cannot take tight street corners.
func exits(p: Vector2i, d: int, turn_ok: bool = true) -> Array[int]:
	var out: Array[int] = []
	var cand: Array[int] = [d, (d + 1) % 4, (d + 3) % 4]
	for e in cand:
		if not in_grid(p + (DI[e] as Vector2i)):
			continue
		if is_roundabout(p) and e != (d + 1) % 4:
			continue                                       # roundabout: everybody peels off to the right
		if e != d and not turn_ok and not is_roundabout(p):
			continue
		out.append(e)
	if out.is_empty():                                      # corners: always allow any legal move
		for e in cand:
			if in_grid(p + (DI[e] as Vector2i)):
				out.append(e)
	return out


## Polyline: [from_pt, junction entry, (curve), junction exit].
func build_path(from_pt: Vector3, p: Vector2i, d: int, e: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var p0 := entry_point(p, d)
	var p2 := exit_point(p, e)
	pts.append(from_pt)
	pts.append(p0)
	if e != d:
		var p1 := Vector3(p2.x, 0.0, p0.z) if d % 2 == 0 else Vector3(p0.x, 0.0, p2.z)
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
