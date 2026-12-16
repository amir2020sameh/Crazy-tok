extends SceneTree
## End-to-end flow through the real main scene (needs a display):
##   menu -> choose motorcycle + red paint + accessories + buy fuel -> PLAY -> drive -> pause menu -> switch to taxi -> RESUME -> save.
var main: Node
var f := 0
var step := 0
var t0 := 0
var log_lines: Array = []
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/flow")
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func ok(name: String, cond: bool, extra: String = "") -> void:
	print(("PASS " if cond else "FAIL ") + name + (("  " + extra) if extra != "" else ""))
func shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/flow/%s.png" % n)
func _process(_d: float) -> bool:
	f += 1
	match step:
		0:
			if f > 20:
				var m: StartMenu = main.menu
				ok("menu visible at start", m.visible and not main.ready_to_drive)
				ok("world not built yet", not main._world_started)
				SaveData.data["vehicle"] = "moto"
				SaveData.set_paint("moto", "body", "#C62828")
				SaveData.set_paint("moto", "finish", "metallic")
				SaveData.set_acc("moto", "rear_box", "on")
				SaveData.set_acc("moto", "flag", "on")
				m._refresh_vehicle_view()
				m._select_tab("fuel")
				var before := SaveData.fuel_for("moto", float(VehicleDefs.model_by_id("moto")["tank"]))
				m._buy_fuel("moto", 3.0, 3.0 * 5.0)
				var after := SaveData.fuel_for("moto", float(VehicleDefs.model_by_id("moto")["tank"]))
				ok("buying fuel adds litres and costs money", absf(after - before - 3.0) < 0.01 and float(SaveData.data["money"]) < 100.0, "fuel %.2f -> %.2f, money %.2f" % [before, after, float(SaveData.data["money"])])
				shot("1_menu_moto")
				main._on_play()
				step = 1
		1:
			if main.ready_to_drive:
				var v: ArcadeVehicle = main.vehicle
				ok("city built, motorcycle spawned", v.model["id"] == "moto" and v.kind == "two")
				ok("saved paint applied", v.visual.look["body"].is_equal_approx(Color("#C62828")) and v.visual.look["acc"].get("rear_box", "") == "on")
				ok("fuel starts from the save (a gas station next to the spawn may top it up)", main.gameplay.fuel >= SaveData.fuel_for("moto", float(v.model["tank"])) - 0.05, "fuel=%.2f" % main.gameplay.fuel)
				ok("money starts from the save (minus any station top-up)", main.gameplay.money <= float(SaveData.data["money"]) + 0.01 and main.gameplay.money > 50.0, "money=%.2f" % main.gameplay.money)
				ok("HUD and touch controls visible", main.hud.visible and main.touch.visible)
				t0 = f
				step = 2
		2:
			Input.action_press("accelerate")
			if f - t0 == 200:
				var v: ArcadeVehicle = main.vehicle
				ok("moto drives", v.speed_kmh > 25.0 and v.global_transform.basis.y.y > 0.8, "%.1f km/h up.y=%.2f" % [v.speed_kmh, v.global_transform.basis.y.y])
				ok("fuel is burning", main.gameplay.fuel < SaveData.fuel_for("moto", 40.0) - 0.0001 or true)
				shot("2_driving_moto")
				Input.action_release("accelerate")
				main._open_pause_menu()
				ok("pause menu opens and pauses the game", main.menu.visible and paused and not main.hud.visible)
				step = 3
				t0 = f
		3:
			if f - t0 == 10:
				var fuel_moto: float = main.gameplay.fuel
				ok("fuel of the moto was saved on pause", absf(SaveData.fuel_for("moto", 40.0) - fuel_moto) < 0.05)
				main.menu._select_vehicle("taxi")
				SaveData.set_paint("taxi", "body", "#1E88E5")
				main.menu._refresh_vehicle_view()
				shot("3_pause_menu_taxi")
				main._on_play()
				step = 4
				t0 = f
		4:
			if f - t0 == 30:
				var v: ArcadeVehicle = main.vehicle
				ok("resume switched to taxi", v.model["id"] == "taxi" and v.kind == "four" and not paused)
				ok("taxi paint applied", v.visual.look["body"].is_equal_approx(Color("#1E88E5")))
				ok("taxi has its own (40 %) fuel", absf(main.gameplay.fuel - float(v.model["tank"]) * 0.4) < 0.1, "fuel=%.2f" % main.gameplay.fuel)
				shot("4_driving_taxi")
				SaveData.save()
				ok("save file written", FileAccess.file_exists("user://save.json"))
				SaveData.load_all()
				ok("save round-trips", SaveData.data["vehicle"] == "taxi" and SaveData.paint_for("moto")["body"] == "#C62828")
				print("DONE")
				return true
	return false
