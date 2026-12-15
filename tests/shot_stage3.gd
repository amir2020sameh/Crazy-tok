extends SceneTree
## xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot_stage3.gd
var main: Node
var frames := 0
var t_ready := -1
const TIMES := [[6.3, "dawn"], [12.0, "noon"], [17.7, "sunset"], [18.4, "dusk"], [23.0, "night"]]

func _initialize() -> void:
	seed(5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots3")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_dt: float) -> bool:
	frames += 1
	if main.radio == null or not main.ready_to_drive:
		return false
	if t_ready < 0:
		t_ready = frames
		main.atmo.cycle_on = false
		main.radio.set_station(2)
	var f := frames - t_ready
	var cam: ChaseCamera = main.cam
	if f == 2:
		main.touch._pressed["gas"] = true
	for i in TIMES.size():
		var t0 := 60 + i * 40
		if f == t0:
			main.atmo.set_time(TIMES[i][0])
		if f == t0 + 25:
			root.get_viewport().get_texture().get_image().save_png("/tmp/shots3/%d_%s.png" % [i, TIMES[i][1]])
			print("saved ", TIMES[i][1], " ", main.atmo.clock_text(), " headlights=", main.vehicle.visual._headlights[0].visible)
	if f == 60 + 5 * 40 + 30:
		quit()
		return true
	return false
