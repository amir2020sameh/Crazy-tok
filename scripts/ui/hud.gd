class_name Hud
extends Control
## Minimal on-screen display: speed, gear (D / R) and an optional fps counter.

var vehicle: ArcadeVehicle
var reverse_on := false
var gear_label := "1"           # "R", "1".. "5"  (set by main)
var auto_gear := false
var rpm := 0.0
var over_rev := false
var show_fps := true
var clock_text := ""
var radio_text := ""
var radio_t := 0.0
# Stage 4 (set by Gameplay)
var money := 0.0
var fuel_frac := 1.0
var fuel_text := ""
var refuelling := false
var arrow_on := false
var arrow_angle := 0.0
var arrow_dist := 0.0
var arrow_color := Color(1, 0.85, 0.2)
var mission_title := ""
var mission_sub := ""
var mission_late := false
var pax := 0                             # people on board / seats (set by Gameplay; pax_cap 0 = hidden)
var pax_cap := 0
var rating := 0.0                        # ride-hailing star rating (0 = hidden)
var role_text := ""
var _toasts: Array = []                  # [text, colour, time left]
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


func toast(text: String, col: Color) -> void:
	_toasts.append([text, col, 3.6])
	if _toasts.size() > 3:
		_toasts.pop_front()


func _process(dt: float) -> void:
	radio_t = maxf(radio_t - dt, 0.0)
	for t in _toasts:
		t[2] -= dt
	while not _toasts.is_empty() and _toasts[0][2] <= 0.0:
		_toasts.pop_front()
	queue_redraw()


func show_radio(txt: String) -> void:
	radio_text = txt
	radio_t = 3.0


func _draw() -> void:
	if clock_text != "":
		draw_string_outline(_font, Vector2(18, 66), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 5, Color(0, 0, 0, 0.7))
		draw_string(_font, Vector2(18, 66), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.95, 0.8))
	if radio_t > 0.0 and radio_text != "":
		var a := clampf(radio_t, 0.0, 1.0)
		var txt := "♪  " + radio_text
		var ts := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 34)
		var pos := Vector2(size.x * 0.5 - ts.x * 0.5, 70.0)
		draw_rect(Rect2(pos + Vector2(-18, -36), ts + Vector2(36, 18)), Color(0, 0, 0, 0.45 * a), true)
		draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.9, 0.6, a))
	_draw_game()
	if vehicle == null:
		return
	var kmh := int(round(vehicle.speed_kmh))
	var c := Vector2(size.x * 0.5, size.y - 70.0)
	var txt := str(kmh)
	var fs := 64
	var ts := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string_outline(_font, c + Vector2(-ts.x * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.7))
	draw_string(_font, c + Vector2(-ts.x * 0.5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))
	draw_string(_font, c + Vector2(-30, 26), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.85))
	var gear := "R" if reverse_on else gear_label
	var gcol := Color(0.5, 0.75, 1.0) if reverse_on else Color(1.0, 0.8, 0.2)
	draw_string_outline(_font, c + Vector2(70, 0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 7, Color(0, 0, 0, 0.7))
	draw_string(_font, c + Vector2(70, 0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, gcol)
	var mode := "AUTO" if auto_gear else "MANUAL"
	draw_string_outline(_font, c + Vector2(70, 24), mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0, 0, 0, 0.7))
	draw_string(_font, c + Vector2(70, 24), mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.85))
	# rev bar: green -> yellow -> red at the limiter, with a blinking "shift" hint
	var rb := Rect2(c.x - 110.0, c.y + 40.0, 220.0, 9.0)
	draw_rect(rb.grow(2), Color(0, 0, 0, 0.55), true)
	var rc := Color(0.35, 0.85, 0.4).lerp(Color(1.0, 0.8, 0.15), clampf((rpm - 0.55) * 3.0, 0.0, 1.0)).lerp(Color(0.95, 0.2, 0.15), clampf((rpm - 0.88) * 8.0, 0.0, 1.0))
	draw_rect(Rect2(rb.position, Vector2(rb.size.x * clampf(rpm, 0.0, 1.0), rb.size.y)), rc, true)
	if over_rev and int(Time.get_ticks_msec() / 220) % 2 == 0:
		_outlined("SHIFT UP  +", Vector2(c.x - 62, c.y + 78), 22, Color(1.0, 0.6, 0.15))
	if show_fps:
		draw_string_outline(_font, Vector2(18, 34), "%d fps" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.7))
		draw_string(_font, Vector2(18, 34), "%d fps" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 1.0, 0.7))


func _outlined(txt: String, pos: Vector2, fs: int, col: Color) -> void:
	draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, col.a * 0.7))
	draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _centered(txt: String, y: float, fs: int, col: Color) -> void:
	var ts := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	_outlined(txt, Vector2(size.x * 0.5 - ts.x * 0.5, y), fs, col)


## Fuel gauge, wallet, mission banner, direction arrow and toast messages.
func _draw_game() -> void:
	# fuel bar (top-left, under the clock)
	var bar := Rect2(18, 84, 170, 16)
	draw_rect(bar.grow(3), Color(0, 0, 0, 0.55), true)
	var fcol := Color(0.3, 0.85, 0.35).lerp(Color(0.95, 0.2, 0.15), clampf(1.0 - fuel_frac * 3.3, 0.0, 1.0))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fuel_frac, bar.size.y)), fcol, true)
	if fuel_frac < 0.15 and int(Time.get_ticks_msec() / 300) % 2 == 0:
		draw_rect(bar.grow(3), Color(1, 0.2, 0.1, 0.9), false, 2.0)
	_outlined("FUEL  " + fuel_text, Vector2(18, 128), 20, Color(1, 1, 1, 0.95))
	_outlined("%d EGP" % int(round(money)), Vector2(18, 158), 28, Color(1.0, 0.92, 0.5))
	if role_text != "":
		_outlined(role_text, Vector2(18, 190), 19, Color(0.75, 0.9, 1.0, 0.95))
	if pax_cap > 0:
		var seats_txt := "PASSENGERS  %d / %d" % [pax, pax_cap]
		_outlined(seats_txt, Vector2(18, 216), 20, Color(1, 1, 1, 0.95))
		var pb := Rect2(18, 244, 170, 12)
		draw_rect(pb.grow(3), Color(0, 0, 0, 0.55), true)
		draw_rect(Rect2(pb.position, Vector2(pb.size.x * clampf(float(pax) / float(pax_cap), 0.0, 1.0), pb.size.y)), Color(0.35, 0.8, 1.0), true)
	if rating > 0.0:
		_outlined("★ %.2f" % rating, Vector2(18, 268), 22, Color(1.0, 0.85, 0.3))
	if refuelling:
		_centered("Refuelling...", size.y * 0.38, 38, Color(0.6, 0.9, 1.0))
	# mission banner + arrow (top centre, below the radio banner)
	if mission_title != "":
		_centered(mission_title, 128, 30, Color(1, 1, 1))
		_centered(mission_sub, 158, 26, Color(1.0, 0.45, 0.35) if mission_late else Color(1.0, 0.92, 0.6))
	if arrow_on:
		var c := Vector2(size.x * 0.5, 215.0)
		draw_circle(c, 34, Color(0, 0, 0, 0.35))
		var rot := arrow_angle
		var pts := PackedVector2Array([Vector2(0, -26), Vector2(17, 16), Vector2(0, 7), Vector2(-17, 16)])
		for i in pts.size():
			pts[i] = c + pts[i].rotated(rot)
		draw_colored_polygon(pts, arrow_color)
		var dtxt := ("%.1f km" % (arrow_dist / 1000.0)) if arrow_dist >= 1000.0 else ("%d m" % int(arrow_dist))
		_centered(dtxt, 270, 22, Color(1, 1, 1, 0.95))
	# toasts
	var y := size.y * 0.47
	for t in _toasts:
		var a := clampf(t[2], 0.0, 1.0)
		var col: Color = t[1]
		col.a = a
		_centered(t[0], y, 34, col)
		y += 44.0
