extends SceneTree
## Screenshots of every menu tab from the real main scene (needs a display, see tests/shot_vehicles.gd).
var main: Node
var f := 0
var tabs := ["vehicle", "paint", "acc", "fuel", "music", "settings"]
var i := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/menu")
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if f < 20:
		return false
	var phase := (f - 20) % 8
	if phase == 0:
		var args := OS.get_cmdline_user_args()
		if i == 1 and not args.is_empty():
			SaveData.data["vehicle"] = args[0]
			main.menu._refresh_vehicle_view()
		main.menu._select_tab(tabs[i])
	if phase == 7:
		root.get_viewport().get_texture().get_image().save_png("/tmp/menu/%d_%s.png" % [i, tabs[i]])
		i += 1
		if i >= tabs.size():
			print("done")
			return true
	return false
