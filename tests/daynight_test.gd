extends SceneTree
## Headless Stage 3 test: day/night cycle, automatic headlights, traffic lamps, clock, radio.
##   godot --headless --fixed-fps 60 --path . --script res://tests/daynight_test.gd
var main: Node
var frames := 0
var t_ready := -1
var hour0 := 0.0
var fails := 0

func _initialize() -> void:
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1

func _process(_dt: float) -> bool:
	frames += 1
	if main.radio == null or not main.ready_to_drive:
		if frames > 3000:
			print("FAIL: never ready"); quit(1)
		return false
	if t_ready < 0:
		t_ready = frames
		hour0 = main.atmo.hour
		print("ready; start hour %.2f (%s)" % [hour0, main.atmo.clock_text()])
	var f := frames - t_ready
	var a: Atmosphere = main.atmo
	if f == 5:
		print("-- time of day sweep")
		var prev_n := -1.0
		for h in [0.0, 3.0, 5.0, 5.8, 6.3, 7.0, 9.0, 12.0, 15.0, 17.3, 18.0, 18.6, 19.5, 22.0]:
			a.set_time(h)
			var vis: bool = main.vehicle.visual._headlights[0].visible
			print("  %5.1f h  elev=%6.1f  night=%.2f  sun_energy=%.2f  headlights=%s  clock=%s" % [h, a.sun_elevation(), a.night, a.sun.light_energy, vis, a.clock_text()])
		a.set_time(12.0)
		check(a.night < 0.01 and not main.vehicle.visual._headlights[0].visible, "noon: full daylight, headlights off")
		a.set_time(0.0)
		check(a.night > 0.99 and main.vehicle.visual._headlights[0].visible, "midnight: full night, headlights on")
		a.set_time(18.0)
		check(a.night > 0.1 and a.night < 0.9, "sunset: gradual (night=%.2f)" % a.night)
		check(a.sun.basis.z.is_finite(), "sun direction is finite")
		a.set_time(hour0)
		print("-- radio")
		check(main.radio.index == 0 and main.radio._player.playing, "radio starts on station 1 and plays")
		var seen := []
		for i in 8:
			main.radio.next_station()
			seen.append(main.radio.index)
		print("  station sequence: ", seen)
		check(seen == [1, 2, 3, 4, 5, 6, -1, 0], "radio cycles 7 stations -> off -> first station")
		check(main.radio._player.stream != null and (main.radio._player.stream as AudioStreamOggVorbis).loop, "tracks loop")
	if f == 6 + 60 * 60:
		var dh: float = fposmod(a.hour - hour0, 24.0)
		check(absf(dh - 3.0) < 0.15, "cycle runs: 60 s -> %.2f h (expected 3.00)" % dh)
		var glow_ok := true
		print("  traffic night level after dusk? night=%.2f" % a.night)
		print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
		quit(0 if fails == 0 else 1)
	return false
