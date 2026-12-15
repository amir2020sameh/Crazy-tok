extends SceneTree
## Headless Stage 4 test: fuel burn, refuelling, passenger pickup / drop-off (fare, tip, late), tow when empty.
##   godot --headless --fixed-fps 60 --path . --script res://tests/gameplay_test.gd
var main: Node
var frames := 0
var t0 := -1
var fails := 0
var step := 0
var step_f := 0
var tmp := {}

func _initialize() -> void:
	seed(4)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func tp(v: ArcadeVehicle, p: Vector3, yaw: float) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO

func next(n: int = 1) -> void:
	step += n
	step_f = 0

func _physics_process(_dt: float) -> bool:
	frames += 1
	if main.gameplay == null or not main.ready_to_drive:
		if frames > 3000:
			print("FAIL never ready"); quit(1)
		return false
	var g: Gameplay = main.gameplay
	var v: ArcadeVehicle = main.vehicle
	step_f += 1
	match step:
		0:
			if step_f == 5:
				print("-- start: fuel %.1f/%.0f L  money %.0f  price %.2f/L  stations %d" % [g.fuel, g.tank, g.money, g.price_per_l, g.stations.size()])
				check(g.stations.size() == 2 and absf(g.fuel - g.tank) < 0.05 and g.money == GameConfig.START_MONEY, "fresh game: full tank, start money, 2 stations")
				tmp["pos0"] = v.global_position
				tmp["fuel0"] = g.fuel
				main.touch._pressed["gas"] = true
				next()
		1:
			if step_f == 60 * 20:
				main.touch._pressed["gas"] = false
				var dist: float = v.global_position.distance_to(tmp["pos0"])
				var used: float = tmp["fuel0"] - g.fuel
				print("-- drove %.0f m, burnt %.3f L  (%.2f L/km, %.1f EGP per km)" % [dist, used, used / dist * 1000.0, used / dist * 1000.0 * g.price_per_l])
				check(used > 0.05 and used / dist * 1000.0 > 0.5 and used / dist * 1000.0 < 2.0, "fuel burns about 1 L/km")
				main.touch._pressed["brake"] = true
				next()
		2:
			if step_f == 90:
				main.touch._pressed["brake"] = false
				g.fuel = 1.0
				var st: Dictionary = g.stations[0]
				var p: Vector3 = st["pos"]
				tp(v, Vector3(p.x, 0.5, p.z), -PI * 0.5)
				tmp["money0"] = g.money
				next()
		3:
			if step_f == 60 * 3:
				var paid: float = tmp["money0"] - g.money
				print("-- refuel: fuel %.2f / %.0f L, paid %.1f EGP" % [g.fuel, g.tank, paid])
				check(g.fuel > g.tank - 0.1, "tank refilled at the station")
				check(absf(paid - (g.fuel - 1.0) * g.price_per_l) < 1.0, "paid price_per_l x litres (%.1f EGP)" % paid)
				next()
		4:
			# passenger: the game should have spawned one by now
			if step_f == 30:
				check(g.state == Gameplay.WAIT_PICKUP, "a passenger is waiting")
				print("   pickup at (%.0f, %.0f)" % [g.pickup_pos.x, g.pickup_pos.z])
				tp(v, g.pickup_pos + Vector3(3.0, 0.7, 0.0), 0.0)
				next()
		5:
			if step_f == 90:
				check(g.state == Gameplay.ONBOARD, "passenger picked up (stopped within 8 m)")
				print("   trip %.0f m, time limit %.0fs, estimate %.0f EGP" % [g.trip_dist, g.allowed, g.fare_estimate()])
				check(g.trip_dist >= 170.0, "destination is a real trip away")
				tmp["money1"] = g.money
				tmp["fare_est"] = g.fare_estimate()
				tp(v, g.dest_pos + Vector3(3.0, 0.7, 0.0), 0.0)
				next()
		6:
			if step_f == 90:
				var gain: float = g.money - tmp["money1"]
				print("-- drop-off: earned %.0f EGP  (%s)" % [gain, g.last_result])
				check(g.state == Gameplay.COOLDOWN and g.trips_done == 1, "trip completed")
				check(gain >= tmp["fare_est"] - 1.0, "on-time fare >= estimate (tip included)")
				next()
		7:
			# second trip: LATE arrival pays less
			if step_f == 60 * 5:
				check(g.state == Gameplay.WAIT_PICKUP, "next passenger spawned after the cooldown")
				tp(v, g.pickup_pos + Vector3(3.0, 0.7, 0.0), 0.0)
				next()
		8:
			if step_f == 90:
				check(g.state == Gameplay.ONBOARD, "second passenger on board")
				g.time_left = -g.allowed * 0.5
				tmp["money2"] = g.money
				tmp["fare_est"] = g.fare_estimate()
				tp(v, g.dest_pos + Vector3(3.0, 0.7, 0.0), 0.0)
				next()
		9:
			if step_f == 90:
				var gain: float = g.money - tmp["money2"]
				print("-- late drop-off: earned %.0f EGP of %.0f  (%s)" % [gain, tmp["fare_est"], g.last_result])
				check(gain < tmp["fare_est"] and gain >= tmp["fare_est"] * 0.4 - 1.0, "late fare is reduced but not below 40 %")
				# empty tank -> tow
				g.fuel = 0.0
				tmp["money3"] = g.money
				tp(v, Vector3(-150.0, 0.5, 4.5), PI * 0.5)
				next()
		10:
			if step_f == 60 * 7:
				var st: Dictionary = g.nearest_station(v.global_position)
				var d := Vector2(v.global_position.x - st["tow_pos"].x, v.global_position.z - st["tow_pos"].z).length()
				print("-- tow: vehicle %.1f m from the station entry, fuel %.1f, money %.0f -> %.0f" % [d, g.fuel, tmp["money3"], g.money])
				check(d < 4.0 and g.fuel >= 1.9 and absf((tmp["money3"] - g.money) - GameConfig.TOW_COST) < 0.5, "towed to a station with 2 L for 30 EGP")
				print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
				quit(0 if fails == 0 else 1)
	return false
