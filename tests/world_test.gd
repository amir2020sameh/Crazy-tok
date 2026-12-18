extends SceneTree
## Headless: teleports the player to every city and checks that traffic + pedestrians show up there, then forces
## an intercity passenger and checks fare / destination.   godot --headless --fixed-fps 60 --script res://tests/world_test.gd
var main: Node
var frames := 0
var t_ready := -1
var started := false
const SPOTS := [["Cairo", Vector3(300, 0.6, 6), -PI/2], ["Giza town", Vector3(1170, 0.6, 6), -PI/2], ["Giza-Highway", Vector3(800, 0.6, 6), -PI/2],
	["Sharm", Vector3(1334, 0.6, 700), PI], ["PortSaid", Vector3(700, 0.6, -1334), -PI/2], ["Siwa", Vector3(-700, 0.6, 1334), PI/2],
	["Matrouh", Vector3(-1334, 0.6, -700), 0.0], ["Luxor town", Vector3(6, 0.6, -1170), 0.0]]
func _initialize() -> void:
	seed(3)
	SaveData.load_all()
	SaveData.data["vehicle"] = "sedan"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_dt: float) -> bool:
	frames += 1
	if frames == 5 and not started:
		started = true
		main._on_play()
	if not main.ready_to_drive:
		if frames > 4000:
			print("FAIL never ready")
			return true
		return false
	if t_ready < 0:
		t_ready = frames
		print("districts: ", main.city.districts.size(), "  road nodes: ", main.traffic.net.nx, "x", main.traffic.net.nz, "  edges: ", main.traffic.net.edges.size(), "  signals: ", main.traffic.net.signal_nodes.size(), "  stations: ", main.gameplay.stations.size())
	var f := frames - t_ready
	var k := f / 600
	if k < SPOTS.size():
		var sp = SPOTS[k]
		var v: ArcadeVehicle = main.vehicle
		if f % 600 == 1:
			v.global_position = sp[1]
			v.global_rotation = Vector3(0, sp[2], 0)
		v.linear_velocity = Vector3.ZERO
		if f % 600 == 300 and sp[0] == "Giza-Highway":
			var pp2: Vector3 = v.global_position
			var n_c := 0
			for e in main.traffic.net.edges:
				var ff: Vector3 = e[3]
				var tt: Vector3 = e[4]
				var qx := clampf(pp2.x, minf(ff.x, tt.x), maxf(ff.x, tt.x))
				var qz := clampf(pp2.z, minf(ff.z, tt.z), maxf(ff.z, tt.z))
				if Vector2(qx - pp2.x, qz - pp2.z).length() < 165.0:
					n_c += 1
					print("cand edge ", ff, " -> ", tt, " dir ", e[2])
			print("cands: ", n_c, " player ", pp2)
			var okc := 0
			for a in main.traffic.agents:
				if main.traffic._spawn(a, false):
					okc += 1
			print("respawn successes: ", okc)
		if f % 600 == 590:
			var pp := v.global_position
			var n_t := 0
			var n_m := 0
			for a in main.traffic.agents:
				if a.active and Vector2(a.global_position.x - pp.x, a.global_position.z - pp.z).length() < 230.0:
					n_t += 1
					if a.speed > 0.5:
						n_m += 1
			var n_p := 0
			for p in main.peds.peds:
				if p.pos.y > -10.0 and Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length() < 200.0:
					n_p += 1
			if sp[0] == "Giza-Highway":
				var lst := []
				for a in main.traffic.agents:
					lst.append(Vector2i(int(a.global_position.x), int(a.global_position.z)))
				print("agents at: ", lst)
			print("%-13s traffic near: %2d (moving %2d)   peds near: %3d   station: %s" % [sp[0], n_t, n_m, n_p, str(main.gameplay.nearest_station(pp).get("pos"))])
		return false
	# passengers
	var g: Gameplay = main.gameplay
	for i in 6:
		g.pickup_pos = Vector3(300, 0.5, 6)
		g.pickup_district = 0
		g._pickup(main.vehicle)
		print("trip: ", g.dest_name, " inter=", g.intercity, " dist=", int(g.trip_dist), " fare~", int(g.fare_estimate()), " time=", int(g.allowed), "s  dest=", g.dest_pos)
	return true
