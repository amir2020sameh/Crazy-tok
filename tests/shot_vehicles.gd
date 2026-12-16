extends SceneTree
## Renders every selectable vehicle in the showroom with all accessories on and saves PNGs to /tmp/shots.
## Needs a display:  xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot_vehicles.gd -- [ids...]
var sr: Showroom
var f := 0
var ids: Array = []
var i := 0
var views := [[146.0, 10.0], [90.0, 8.0], [20.0, 14.0]]
var vi := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	SaveData.load_all()
	root.size = Vector2i(1280, 720)
	sr = Showroom.new()
	sr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(sr)
	var args := OS.get_cmdline_user_args()
	for m in VehicleDefs.stage1_models():
		if args.is_empty() or m["id"] in args:
			ids.append(m["id"])
func _process(_d: float) -> bool:
	f += 1
	if f < 3:
		return false
	var m := VehicleDefs.model_by_id(ids[i])
	var acc := {}
	for a in PaintDefs.accessories_for(m):
		acc[a["id"]] = a["opts"][1][0] if a["id"] != "rims" else "gold"
	acc["tint"] = "light"
	acc["underglow"] = "blue"
	var look := {"body": Color("#C62828"), "accent": null, "finish": "metallic", "acc": acc}
	sr.auto_spin = false
	if f % 6 == 3:
		sr.yaw = deg_to_rad(views[vi][0]); sr.pitch = deg_to_rad(views[vi][1])
		sr.set_vehicle(m, look, VehicleDefs.DRIVERS[0])
	if f % 6 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/shots/%s_%d.png" % [ids[i], vi])
		vi += 1
		if vi >= views.size():
			vi = 0
			i += 1
			if i >= ids.size():
				print("done")
				return true
	return false
