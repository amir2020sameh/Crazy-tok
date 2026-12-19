extends SceneTree
var main: Node
var f := 0
var step := 0
var shots: Array = []
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/svc")
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if step == 0 and f > 20:
		main._on_play()
		step = 1
	elif step == 1 and main.ready_to_drive:
		main.cam.target = null
		var tr: Array = main.gameplay.transit.terminals
		var st: Array = main.gameplay.transit.stops
		var t0: Dictionary = tr[0]
		var s0: Dictionary = st[0]
		shots = [["terminal", t0], ["stop", s0], ["terminal_far", tr[3]]]
		step = 2
		f = 0
	elif step == 2:
		var i := f / 14
		if i >= shots.size():
			quit()
			return true
		var it: Dictionary = shots[i][1]
		var p: Vector3 = it["pos"]
		var n: Vector3 = it["n"]
		if f % 14 == 1:
			var side := n.cross(Vector3.UP)
			var dist := 17.0 if shots[i][0] != "stop" else 11.0
			main.cam.global_position = p + n * dist + side * 7.0 + Vector3(0, 3.2, 0)
			main.cam.look_at(p + Vector3(0, 1.6, 0) - n * 1.2, Vector3.UP)
		if f % 14 == 12:
			root.get_viewport().get_texture().get_image().save_png("/tmp/svc/s_%s.png" % shots[i][0])
	return false
