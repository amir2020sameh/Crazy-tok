class_name SaveData
extends RefCounted
## Everything the start menu lets the player choose and the game remembers between sessions.
## One JSON file (user://save.json).  Missing keys are filled from defaults(), so adding a setting later never
## breaks an old save.  Per-vehicle data is keyed by the vehicle model id (VehicleDefs.MODELS[i]["id"]).

const PATH := "user://save.json"
const VERSION := 1

static var data: Dictionary = {}
static var _loaded := false


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"running": false,         # true while a session is open; still true at next launch => the last session crashed
		"crash_count": 0,
		"safe_level": 0,          # 0 normal, 1 reduced (low res, no shadows, few cars), 2 minimal
		"money": GameConfig.START_MONEY,
		"vehicle": "ape",
		"driver": 0,
		"paint": {},          # model id -> {"body": "#rrggbb", "accent": "#rrggbb" or "", "finish": "gloss"|"matte"|"metallic"}
		"acc": {},            # model id -> {accessory id: option id}
		"fuel": {},           # model id -> litres in the tank
		"music": {"track": 0, "radio_on": true},
		"settings": {
			"master": 0.9, "music": 0.7, "sfx": 0.9,
			"quality": 1,             # 0 low, 1 medium, 2 high  (3D render scale)
			"shadows": true,
			"traffic": 1,             # 0 light, 1 normal, 2 busy
			"peds": 1,                # 0 few, 1 normal, 2 crowded
			"fps": true,
			"cam_dist": 1,            # 0 close, 1 normal, 2 far
			"cam_sens": 1.0,
			"steer_sens": 1.0,
			"auto_gear": false,       # false = manual gearbox (choose 1st..5th), true = automatic
			"start_time": 1,          # 0 morning, 1 noon, 2 evening, 3 night
			"day_cycle": true,
			"infinite_fuel": false,
		},
	}


static func load_all() -> void:
	data = defaults()
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_merge(data, parsed)
	_loaded = true


static func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in src:
		if dst.has(k) and dst[k] is Dictionary and src[k] is Dictionary and k != "paint" and k != "acc" and k != "fuel":
			_merge(dst[k], src[k])
		else:
			dst[k] = src[k]


static func save() -> void:
	if not _loaded:
		load_all()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


static func reset_progress() -> void:
	var keep: Dictionary = data.get("settings", {})
	data = defaults()
	data["settings"] = keep
	save()


static func safe_level() -> int:
	if not _loaded:
		load_all()
	return clampi(int(data.get("safe_level", 0)), 0, 2)


static func setting(key: String) -> Variant:
	if not _loaded:
		load_all()
	return data["settings"].get(key, defaults()["settings"][key])


static func set_setting(key: String, value: Variant) -> void:
	if not _loaded:
		load_all()
	data["settings"][key] = value


# ---- per vehicle -------------------------------------------------------------------------------------------
static func paint_for(id: String) -> Dictionary:
	var p: Dictionary = data["paint"].get(id, {})
	return {"body": p.get("body", PaintDefs.DEFAULT_BODY), "accent": p.get("accent", ""), "finish": p.get("finish", "gloss")}


static func set_paint(id: String, key: String, value: String) -> void:
	if not data["paint"].has(id):
		data["paint"][id] = {}
	data["paint"][id][key] = value


static func acc_for(id: String) -> Dictionary:
	return data["acc"].get(id, {})


static func set_acc(id: String, acc_id: String, opt: String) -> void:
	if not data["acc"].has(id):
		data["acc"][id] = {}
	data["acc"][id][acc_id] = opt


## The dictionary VehicleVisual.apply_look() understands.
static func look_for(id: String) -> Dictionary:
	var p := paint_for(id)
	var accent: Variant = null
	if String(p["accent"]) != "":
		accent = Color(String(p["accent"]))
	return {"body": Color(String(p["body"])), "accent": accent, "finish": p["finish"], "acc": acc_for(id)}


static func fuel_for(id: String, tank: float) -> float:
	if data["fuel"].has(id):
		return clampf(float(data["fuel"][id]), 0.0, tank)
	return tank * 0.4                      # a new vehicle comes with 40 % in the tank - fill up in the menu


static func set_fuel(id: String, litres: float) -> void:
	data["fuel"][id] = litres
