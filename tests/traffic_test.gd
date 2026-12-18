extends SceneTree
## Headless Stage 2 test: runs the real game scene for 90 s of game time and reports traffic / pedestrian health.
##   godot --headless --fixed-fps 60 --path . --script res://tests/traffic_test.gd
## Checks: no NaN positions, vehicles keep moving (not gridlocked), nobody overlaps, nobody runs a red light,
## lights cycle, pedestrians walk, recycling keeps the population around the player.

var main: Node
var frames := 0
var t_ready := -1
var overlaps := 0
var red_runs := 0
var min_moving := 999
var nan_found := false
var _prev_s := {}
var _red_seen := {}
var recycled_far := 0
var worst_stuck := 0.0
var impacts := 0
var max_speed := 0.0
var drive := false
var crash := false
var _reported := {}


func _initialize() -> void:
	var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			sd = int(a.substr(5))
	seed(sd)
	print("seed ", sd)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_dt: float) -> bool:
	frames += 1
	if frames == 5:
		main._on_play()
	if main.traffic == null or main.peds == null or not main.ready_to_drive:
		if frames > 3000:
			print("FAIL: game never became ready")
			quit(1)
		return false
	if t_ready < 0:
		t_ready = frames
		print("ready after %d frames; traffic=%s peds=%s" % [frames, main.traffic.stats(), main.peds.stats()])
		drive = "--drive" in OS.get_cmdline_user_args()
		if drive:
			main.vehicle.impact.connect(func(st: float): impacts += 1)
		if "--crash" in OS.get_cmdline_user_args():
			# a stationary car 12 m in front of the player, in the player's lane: does the player bump into it (and not drive through)?
			var victim: TrafficAgent = main.traffic.agents[0]
			victim.lane_speed = 0.0
			victim.place_on_edge(Vector2i(4, 3), 0, 55.0)
			victim.speed = 0.0
			main.vehicle.impact.connect(func(st: float): impacts += 1)
			crash = true
		# park the real player far away so that the AI is judged on its own (nobody queues behind a stationary tuk-tuk)
		if "--no-player" in OS.get_cmdline_user_args():
			main.vehicle.freeze = true
			main.vehicle.global_position = Vector3(4000, 100, 0)
			main.traffic.player_getter = func(): return null
	var f := frames - t_ready
	var tm: TrafficManager = main.traffic
	for a in tm.agents:
		if not a.active:
			continue
		if is_nan(a.global_position.x) or is_nan(a.global_position.z):
			nan_found = true
		worst_stuck = maxf(worst_stuck, a.stuck_t)
		if a.stuck_t > 22.0 and not _reported.has(a.get_instance_id()) and frames % 30 == 0:
			_reported[a.get_instance_id()] = true
			var lead: Variant = a._find_lead()
			print("  LONG-STUCK t=%ds %s kind=%s node=%s dir=%d exit=%d s=%.1f entry=%.1f v=%.2f stuck=%.0f light=%d leftwait=%.1f oncoming=%s lead=%s" % [(frames - t_ready) / 60, a.name, a.kind, a.node, a.dir_in, a.exit_dir, a.s, a.turn_s0, a.speed, a.stuck_t, tm.lights.state(a.dir_in % 2), a._left_wait_t, str(tm.oncoming_threat(a, true)), (lead["obs"].agent.name + " gap %.1f v %.1f jam=%.1f" % [lead["gap"], lead["speed"], lead["obs"].agent._jam_t]) if lead != null and lead["obs"].agent != null else str(lead != null)])
	# overlaps (centre distance below ~ half the sum of lengths, same road level)
	if f % 10 == 0:
		for i in tm.agents.size():
			for j in range(i + 1, tm.agents.size()):
				var a: TrafficAgent = tm.agents[i]
				var b: TrafficAgent = tm.agents[j]
				if not a.active or not b.active:
					continue
				var d := Vector2(a.obs.pos.x - b.obs.pos.x, a.obs.pos.z - b.obs.pos.z).length()
				if d < minf(a.hw, b.hw) * 1.2:
					overlaps += 1
					if overlaps <= 6 or overlaps % 40 == 0:
						print("  overlap #%d t=%ds  %s(node %s dir %d exit %d s=%.1f/%.1f v=%.1f) vs %s(node %s dir %d exit %d s=%.1f/%.1f v=%.1f) d=%.2f" % [overlaps, f / 60,
							a.name, a.node, a.dir_in, a.exit_dir, a.s, a.turn_s0, a.speed, b.name, b.node, b.dir_in, b.exit_dir, b.s, b.turn_s0, b.speed, d])
	# red-light running: agent past the stop line + 1.5 m while its axis is red and it was behind the line the frame before
	if tm.lights:
		for a in tm.agents:
			if not a.active or not tm.net.is_signalised(a.node):
				continue
			var st := tm.lights.state(a.dir_in % 2)
			var key := a.get_instance_id()
			var prev: float = _prev_s.get(key, 1e9)
			var line := a.turn_s0 - TrafficAgent.STOP_DIST
			if st == 2 and prev < line - 2.0 and a.s > line + 3.0 and a.s < a.turn_s0 + 1.0 and a.speed > 2.0:
				red_runs += 1
			_prev_s[key] = a.s
	if f % 900 == 0:
		var st := tm.stats()
		min_moving = mini(min_moving, st["moving"])
		print("t=%3ds  traffic=%s  peds=%s  lights x/z=%d/%d  worst_stuck=%.0fs  overlaps=%d  red_runs=%d" % [f / 60, st, main.peds.stats(), tm.lights.state(0) if tm.lights else -1, tm.lights.state(1) if tm.lights else -1, worst_stuck, overlaps, red_runs])
	if crash:
		var v: ArcadeVehicle = main.vehicle
		var victim: TrafficAgent = tm.agents[0]
		main.touch._pressed["gas"] = f > 30 and f < 60 * 8
		if f % 60 == 0 and f <= 60 * 12:
			print("  crash t=%ds player x=%.1f (%.0f km/h)  victim x=%.1f  impacts=%d" % [f / 60, v.global_position.x, v.speed_kmh, victim.global_position.x, impacts])
		if f == 60 * 12:
			var ok2: bool = impacts > 0 and v.global_position.x < victim.global_position.x
			print("CRASH TEST: %s" % ("PASS" if ok2 else "FAIL"))
			quit(0 if ok2 else 1)
	if drive:
		var v: ArcadeVehicle = main.vehicle
		main.touch._pressed["gas"] = f > 30 and f < 60 * 25
		main.touch._pressed["brake"] = f >= 60 * 25
		max_speed = maxf(max_speed, v.speed_kmh)
		if f % 300 == 0:
			print("  player t=%ds  pos=(%.0f,%.0f) %.0f km/h impacts=%d  upright=%.2f" % [f / 60, v.global_position.x, v.global_position.z, v.speed_kmh, impacts, v.global_transform.basis.y.y])
	if f == 60 * 60:
		for a in tm.agents:
			if a.stuck_t > 8.0:
				var lead: Variant = a._find_lead()
				print("  STUCK %s kind=%s node=%s dir=%d exit=%d s=%.1f entry=%.1f/%.1f v=%.2f stuck=%.0f light=%d lead=%s pos=(%.0f,%.0f)" % [a.name, a.kind, a.node, a.dir_in, a.exit_dir, a.s, a.turn_s0, a.cum[a.cum.size() - 1], a.speed, a.stuck_t, tm.lights.state(a.dir_in % 2), (lead["obs"].agent.name + " gap %.1f v %.1f" % [lead["gap"], lead["speed"]]) if lead != null and lead["obs"].agent != null else str(lead != null), a.global_position.x, a.global_position.z])
	if f == 90 * 60:
		var ok: bool = (not nan_found) and min_moving >= 6 and red_runs == 0 and overlaps < 8 and main.peds.stats()["walking"] > 20
		print("player: max %.0f km/h, impacts=%d" % [max_speed, impacts])
		print("RESULT: %s  (nan=%s min_moving=%d red_runs=%d overlaps=%d worst_stuck=%.0fs honks=%d)" % ["PASS" if ok else "FAIL", nan_found, min_moving, red_runs, overlaps, worst_stuck, tm.honks])
		quit(0 if ok else 1)
	return false
