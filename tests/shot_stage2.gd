extends SceneTree
## Screenshots of the Stage 2 living city.   xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot_stage2.gd
var main: Node
var frames := 0
var t_ready := -1

func _initialize() -> void:
	seed(5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots2")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _save(nm: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots2/%s.png" % nm)
	var rs := RenderingServer
	print("saved %s  draw_calls=%d prims=%d" % [nm, rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _process(_dt: float) -> bool:
	frames += 1
	if main.peds == null or not main.ready_to_drive:
		return false
	if t_ready < 0:
		t_ready = frames
	var f := frames - t_ready
	var cam: ChaseCamera = main.cam
	if f == 300:
		_save("01_follow")
	if f == 301:
		# street level at a signalised junction (node 4,3 area) looking along the avenue
		cam.target = null
		cam.global_position = Vector3(55, 3.0, 2.5)
		cam.look_at(Vector3(110, 2.0, 4.5), Vector3.UP)
	if f == 330:
		_save("02_avenue_traffic")
	if f == 331:
		cam.global_position = Vector3(66, 4.5, -3.5)
		cam.look_at(Vector3(83, 2.0, 3.0), Vector3.UP)
	if f == 360:
		_save("03_junction_lights")
	if f == 361:
		# find the nearest pedestrian and frame it from the sidewalk
		var pp: Vector3 = main.peds.peds[0].pos
		for p in main.peds.peds:
			if p.pos.distance_to(Vector3(83, 0, 40)) < pp.distance_to(Vector3(83, 0, 40)):
				pp = p.pos
		cam.global_position = pp + Vector3(0.0, 1.8, -5.0) + (Vector3(0,0,-1) if false else Vector3.ZERO)
		cam.look_at(pp + Vector3(0, 1.0, 0), Vector3.UP)
	if f == 372:
		_save("04_pedestrians")
	if f == 373:
		cam.global_position = Vector3(60, 45, 90)
		cam.look_at(Vector3(83, 0, 20), Vector3.UP)
	if f == 385:
		_save("05_aerial")
	if f == 386:
		main.night_on = true
		main.atmo.set_night(true)
		main.traffic.set_night(true)
		cam.global_position = Vector3(55, 3.0, 2.5)
		cam.look_at(Vector3(110, 2.0, 4.5), Vector3.UP)
	if f == 420:
		_save("06_night")
		quit()
		return true
	return false
