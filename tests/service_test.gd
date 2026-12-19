extends SceneTree
## Passenger services: bus line (40 seats), microbus, ride-hailing request, tuk-tuk groups.
var main: Node
var g: Gameplay
var f := 0
var step := 0
var sf := 0
var log_ok := true
var hold: Vector3
var hold_on := false
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/svc")
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func ok(name: String, cond: bool, extra: String = "") -> void:
	if not cond:
		log_ok = false
	print(("PASS " if cond else "FAIL ") + name + ((" " + extra) if extra != "" else ""))
func shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/svc/%s.png" % n)
func put(p: Vector3) -> void:
	hold = p
	hold_on = true
func _process(_d: float) -> bool:
	f += 1
	sf += 1
	if hold_on and main.ready_to_drive:
		var v: ArcadeVehicle = main.vehicle
		v.global_position = hold + Vector3(0, 0.7, 0)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
	match step:
		0:
			if f > 20:
				SaveData.data["vehicle"] = "bus"
				main._on_play()
				step = 1
		1:
			if main.ready_to_drive:
				g = main.gameplay
				g.fuel = g.tank
				ok("bus role", g.role == "bus" and g.cap == 40, "role=%s cap=%d" % [g.role, g.cap])
				ok("terminals", g.transit.terminals.size() >= 9, "terminals=%d stops=%d" % [g.transit.terminals.size(), g.transit.stops.size()])
				var t: Dictionary = g.transit.terminals[g.transit.nearest_terminal(main.vehicle.global_position)]
				put((t["pos"] as Vector3) + (t["n"] as Vector3) * 3.0)
				step = 2
				sf = 0
		2:
			if g.t_state == Gameplay.T_SELECT:
				ok("line card opens at the terminal", g.card.is_open())
				shot("1_lines")
				print("   money before: ", int(g.money))
				g._on_card("loop")
				step = 3
				sf = 0
			elif sf > 400:
				ok("line card opens at the terminal", false, "t_state=%d" % g.t_state)
				step = 99
		3:
			if sf == 20:
				shot("2_boarding")
			if g.t_state == Gameplay.T_ROUTE or sf > 500:
				ok("bus boarded passengers", g.t_onboard > 0, "onboard=%d / %d revenue=%d" % [g.t_onboard, g.cap, int(g.t_revenue)])
				ok("route started", g.t_state == Gameplay.T_ROUTE)
				step = 4
				sf = 0
		4:
			# drive the stops: teleport onto each target in turn
			if g.t_state == Gameplay.T_ROUTE:
				var tg: Dictionary = g._t_target()
				put((tg["pos"] as Vector3) + (tg["n"] as Vector3) * 3.0)
				if sf == 30:
					shot("3_route")
			else:
				ok("line finished", g.t_state == Gameplay.T_IDLE, last())
				print("   money after: ", int(g.money))
				step = 5
				sf = 0
			if sf > 2500:
				ok("line finished", false, "t_state=%d target=%d/%d" % [g.t_state, g.t_target_i, g.t_targets.size()])
				step = 99
		5:
			# microbus
			g.role = "micro"
			g.cap = 14
			g._reset_service()
			var t2: Dictionary = g.transit.terminals[g.transit.nearest_terminal(main.vehicle.global_position)]
			put((t2["pos"] as Vector3) + (t2["n"] as Vector3) * 3.0)
			step = 6
			sf = 0
		6:
			if g.t_state == Gameplay.T_SELECT:
				var picked := false
				print("   microbus card items open")
				g._on_card("inter:%d" % (1 if g.transit.terminals[g.t_term]["district"] != 1 else 2))
				step = 7
				sf = 0
			elif sf > 400:
				ok("microbus card", false)
				step = 99
		7:
			if g.t_state == Gameplay.T_ROUTE:
				ok("microbus full or partial", g.t_onboard > 0 and g.t_onboard <= 14, "onboard=%d / 14 price=%.1f line=%s" % [g.t_onboard, g.t_price, g.t_line["name"]])
				var tg2: Dictionary = g._t_target()
				put((tg2["pos"] as Vector3) + (tg2["n"] as Vector3) * 3.0)
				step = 8
				sf = 0
			elif sf > 500:
				ok("microbus boarded", false)
				step = 99
		8:
			if g.t_state == Gameplay.T_ROUTE:
				var tg3: Dictionary = g._t_target()
				put((tg3["pos"] as Vector3) + (tg3["n"] as Vector3) * 3.0)
			else:
				ok("intercity line finished", g.t_state == Gameplay.T_IDLE, last())
				step = 9
				sf = 0
			if sf > 800:
				ok("intercity line finished", false)
				step = 99
		9:
			# ride-hailing
			hold_on = false
			g.role = "hail"
			g.cap = 4
			g._reset_service()
			g._cd = 0.0
			main.vehicle.global_position = Vector3(40, 0.7, 6)
			step = 10
			sf = 0
		10:
			if g.state == Gameplay.REQUESTED:
				ok("hail request card", g.card.is_open())
				shot("4_request")
				print("   rider ", g.rider_name, " party ", g.party, " offer ", g._req["offer"], " fair ", int(g._req["fair"]), " dest ", g.dest_name, " inter ", g.intercity)
				g._on_card("accept")
				step = 11
				sf = 0
			elif sf > 200:
				ok("hail request card", false, "state=%d" % g.state)
				step = 99
		11:
			ok("hail accepted -> waiting", g.state == Gameplay.WAIT_PICKUP and g.quoted_fare > 0.0, "fare=%d" % int(g.quoted_fare))
			put(g.pickup_pos + Vector3(2, 0, 2))
			step = 12
			sf = 0
		12:
			if g.state == Gameplay.ONBOARD:
				put(g.dest_pos + Vector3(2, 0, 2))
				step = 13
				sf = 0
			elif sf > 200:
				ok("hail pickup", false)
				step = 99
		13:
			if g.state == Gameplay.COOLDOWN:
				ok("hail finished + rated", g.rides_rated == 1, last() + " rating=%.2f" % g.driver_rating)
				step = 14
				sf = 0
			elif sf > 400:
				ok("hail dropoff", false)
				step = 99
		14:
			# tuk-tuk groups + out-of-town trips
			hold_on = false
			g.role = "tuk"
			g.cap = 3
			var seen := {}
			var outs := 0
			var inter := 0
			for k in 200:
				g.party = ServiceDefs.party("tuk", 3)
				seen[g.party] = true
				g.pickup_pos = Vector3(60, 0.2, 30)
				g.pickup_district = 0
				g._choose_destination()
				if g.outside_trip:
					outs += 1
				if g.intercity:
					inter += 1
			ok("tuk groups 1..3", seen.has(2) and seen.has(3) and not seen.has(4), str(seen.keys()))
			ok("tuk never intercity", inter == 0, "outside=%d/200" % outs)
			ok("tuk some out-of-town trips", outs > 10 and outs < 80)
			g.role = "taxi"
			g.cap = 4
			var seen2 := {}
			inter = 0
			for k in 200:
				seen2[ServiceDefs.party("taxi", 4)] = true
				g.pickup_pos = Vector3(60, 0.2, 30)
				g.pickup_district = 0
				g._choose_destination()
				if g.intercity:
					inter += 1
			ok("taxi groups up to 4", seen2.has(3) and seen2.has(4), str(seen2.keys()))
			ok("taxi has intercity trips", inter > 30, "inter=%d/200" % inter)
			print("ALL OK" if log_ok else "SOME FAILED")
			quit()
			return true
		99:
			print("ABORTED")
			quit()
			return true
	return false
func last() -> String:
	return g.last_result
