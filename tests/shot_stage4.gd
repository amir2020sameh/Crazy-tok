extends SceneTree
## xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot_stage4.gd
var main: Node
var frames := 0
var t_ready := -1

func _initialize() -> void:
	seed(4)
	DirAccess.make_dir_recursive_absolute("/tmp/shots4")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _save(nm: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots4/%s.png" % nm)
	print("saved ", nm)

func _process(_dt: float) -> bool:
	frames += 1
	if main.gameplay == null or not main.ready_to_drive:
		return false
	if t_ready < 0:
		t_ready = frames
		main.radio.set_station(-1)
	var f := frames - t_ready
	var g: Gameplay = main.gameplay
	var v: ArcadeVehicle = main.vehicle
	var cam: ChaseCamera = main.cam
	if f == 40:
		# look at the gas station from the road
		cam.target = null
		cam.global_position = Vector3(18, 3.4, 3.0)
		cam.look_at(Vector3(45, 2.5, 6.5), Vector3.UP)
	if f == 60:
		_save("01_gas_station")
	if f == 61:
		var bc := g._nearest_block(g.pickup_pos)
		var out := (g.pickup_pos - bc)
		out.y = 0.0
		out = out.normalized()
		cam.global_position = g.pickup_pos + out * 12.0 + Vector3(0, 3.0, 0)
		cam.look_at(g.pickup_pos + Vector3(0, 6.0, 0), Vector3.UP)
	if f == 80:
		_save("02_passenger_beacon")
	if f == 81:
		var out2 := (g.pickup_pos - g._nearest_block(g.pickup_pos)).normalized()
		cam.global_position = g.pickup_pos + out2 * 4.5 + Vector3(1.5, 1.6, 0)
		cam.look_at(g.pickup_pos + Vector3(0, 1.0, 0), Vector3.UP)
	if f == 95:
		_save("03_passenger_closeup")
	if f == 96:
		g.fuel = 1.0
		g._pickup(v)
		cam.target = v
		cam.snap()
	if f == 130:
		_save("04_hud_onboard_lowfuel")
		quit()
		return true
	return false
