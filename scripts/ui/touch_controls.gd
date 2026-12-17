class_name TouchControls
extends Control
## Multi-touch driving controls, designed after the Flutter game's layout:
##   left  : steering wheel - put a finger on it and turn; it follows your finger by RELATIVE rotation
##           (up to +-126 degrees, soft response near the middle) and springs back to centre when released
##   right : GAS and BRAKE pedals, HORN, REVERSE toggle (tap: engages / disengages reverse gear)
##   top   : reset button (puts the vehicle back on its wheels)
##   rest of the screen: drag with a third finger to look around; the camera recentres afterwards
## Every control tracks its own finger, so steering + gas + horn work simultaneously.

signal camera_drag(delta: Vector2)
signal reset_pressed
signal radio_pressed
signal menu_pressed
signal shift_pressed(dir: int)   # gearbox: +1 shift up, -1 shift down
signal gear_mode_toggled
signal debug_action(name: String)   # on-screen preview buttons: vehicle / color / night / driver

const WHEEL_R := 118.0
const WHEEL_MAX := deg_to_rad(126.0)

var wheel_angle := 0.0
var reverse_on := false
var auto_on := false               # automatic gearbox (false = the driver picks 1st, 2nd, 3rd ...)
var gear_text := "1"               # shown between the shift buttons (set by main from the vehicle)
var shift_hint := false            # blinks the up-arrow when the engine is at the limiter
var _touches := {}                 # finger index -> zone name
var _wheel_prev_angle := 0.0
var _pressed := {"gas": false, "brake": false, "horn": false}
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


# ---- layout ---------------------------------------------------------------------------------------------
func _wheel_center() -> Vector2:
	return Vector2(WHEEL_R + 70.0, size.y - WHEEL_R - 55.0)

func _gas_rect() -> Rect2:
	return Rect2(size.x - 200.0, size.y - 280.0, 160.0, 240.0)

func _brake_rect() -> Rect2:
	return Rect2(size.x - 380.0, size.y - 210.0, 160.0, 170.0)

func _horn_center() -> Vector2:
	return Vector2(size.x - 300.0, size.y - 275.0)

func _rev_center() -> Vector2:
	return Vector2(size.x - 450.0, size.y - 110.0)

func _shift_up_center() -> Vector2:
	return Vector2(400.0, size.y - 262.0)

func _shift_dn_center() -> Vector2:
	return Vector2(400.0, size.y - 78.0)

func _mode_center() -> Vector2:
	return Vector2(400.0, size.y - 170.0)

func _reset_center() -> Vector2:
	return Vector2(size.x - 52.0, 52.0)

func _radio_center() -> Vector2:
	return Vector2(size.x - 52.0, 124.0)

func _menu_center() -> Vector2:
	return Vector2(size.x - 52.0, 196.0)

const DEBUG_BUTTONS := ["vehicle", "color", "night", "driver"]
const DEBUG_LABELS := ["V", "C", "N", "D"]

func _debug_center(i: int) -> Vector2:
	return Vector2(size.x - 52.0 - 62.0 * (i + 1), 52.0)


func _zone_at(p: Vector2) -> String:
	if _gas_rect().grow(8).has_point(p):
		return "gas"
	if _brake_rect().grow(8).has_point(p):
		return "brake"
	if p.distance_to(_horn_center()) < 56.0:
		return "horn"
	if p.distance_to(_rev_center()) < 56.0:
		return "reverse"
	if p.distance_to(_shift_up_center()) < 46.0:
		return "shift_up"
	if p.distance_to(_shift_dn_center()) < 46.0:
		return "shift_dn"
	if p.distance_to(_mode_center()) < 40.0:
		return "mode"
	if p.distance_to(_reset_center()) < 42.0:
		return "reset"
	if p.distance_to(_radio_center()) < 40.0:
		return "radio"
	if p.distance_to(_menu_center()) < 40.0:
		return "menu"
	if GameConfig.DEBUG_KEYS:
		for i in DEBUG_BUTTONS.size():
			if p.distance_to(_debug_center(i)) < 30.0:
				return "dbg_" + DEBUG_BUTTONS[i]
	if p.distance_to(_wheel_center()) < WHEEL_R * 1.35:
		return "wheel"
	return "look"


# ---- input ----------------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		# the menu / loading screen is up: do not react (and forget any finger that was down)
		if not _touches.is_empty():
			_touches.clear()
			_refresh_pressed()
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var z := _zone_at(e.position)
			_touches[e.index] = z
			match z:
				"wheel":
					_wheel_prev_angle = (e.position - _wheel_center()).angle()
				"reverse":
					reverse_on = not reverse_on
				"shift_up":
					shift_pressed.emit(1)
				"shift_dn":
					shift_pressed.emit(-1)
				"mode":
					gear_mode_toggled.emit()
				"reset":
					reset_pressed.emit()
				"radio":
					radio_pressed.emit()
				"menu":
					menu_pressed.emit()
				_:
					if z.begins_with("dbg_"):
						debug_action.emit(z.substr(4))
		else:
			_touches.erase(e.index)
		_refresh_pressed()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		var z: String = _touches.get(d.index, "")
		if z == "wheel":
			var rel := d.position - _wheel_center()
			if rel.length() > WHEEL_R * 0.22:
				var a := rel.angle()
				wheel_angle = clampf(wheel_angle + angle_difference(_wheel_prev_angle, a), -WHEEL_MAX, WHEEL_MAX)
				_wheel_prev_angle = a
		elif z == "look":
			camera_drag.emit(d.relative)


func _refresh_pressed() -> void:
	for k in _pressed:
		_pressed[k] = false
	for z in _touches.values():
		if _pressed.has(z):
			_pressed[z] = true


func _process(delta: float) -> void:
	# the wheel springs back when no finger is on it
	var holding := false
	for z in _touches.values():
		if z == "wheel":
			holding = true
	if not holding:
		wheel_angle = move_toward(wheel_angle, 0.0, delta * (2.2 + absf(wheel_angle) * 4.0))
	queue_redraw()


## Writes the touch state into the shared DriveInput.
func apply_to(di: DriveInput) -> void:
	var s := clampf(wheel_angle / WHEEL_MAX, -1.0, 1.0)
	di.steer = signf(s) * pow(absf(s), 1.3)           # soft near the middle, like the original
	di.throttle = 1.0 if _pressed["gas"] else 0.0
	di.brake = 1.0 if _pressed["brake"] else 0.0
	di.horn = _pressed["horn"]
	di.reverse = reverse_on
	di.auto_gear = auto_on


# ---- drawing ----------------------------------------------------------------------------------------------
func _pedal(rect: Rect2, label: String, active: bool, base: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = base.lightened(0.25) if active else base
	sb.bg_color.a = 0.78 if active else 0.5
	sb.set_corner_radius_all(26)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.set_border_width_all(3)
	draw_style_box(sb, rect)
	var fs := 26
	var ts := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(_font, rect.get_center() + Vector2(-ts.x * 0.5, ts.y * 0.3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))


func _round_button(c: Vector2, r: float, label: String, active: bool, base: Color) -> void:
	draw_circle(c, r, Color(base.r, base.g, base.b, 0.75 if active else 0.45))
	draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0)
	var fs := 24
	var ts := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(_font, c + Vector2(-ts.x * 0.5, ts.y * 0.32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))


func _draw() -> void:
	# --- steering wheel
	var c := _wheel_center()
	draw_circle(c, WHEEL_R + 8, Color(0, 0, 0, 0.18))
	draw_arc(c, WHEEL_R - 8, 0, TAU, 64, Color(0.12, 0.12, 0.13, 0.85), 18.0)
	draw_arc(c, WHEEL_R - 8, 0, TAU, 64, Color(1, 1, 1, 0.25), 2.0)
	for k in 3:
		var a := wheel_angle - PI * 0.5 + TAU * k / 3.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * (WHEEL_R - 16), Color(0.15, 0.15, 0.16, 0.85), 10.0)
	draw_circle(c, 24, Color(0.2, 0.2, 0.22, 0.95))
	var top := wheel_angle - PI * 0.5
	draw_arc(c, WHEEL_R - 8, top - 0.28, top + 0.28, 12, Color(1.0, 0.8, 0.1, 0.95), 18.0)
	# --- pedals
	_pedal(_gas_rect(), "GAS", _pressed["gas"], Color(0.15, 0.6, 0.25))
	_pedal(_brake_rect(), "BRAKE", _pressed["brake"], Color(0.75, 0.15, 0.15))
	_round_button(_horn_center(), 44.0, "HORN", _pressed["horn"], Color(0.9, 0.65, 0.1))
	_round_button(_rev_center(), 44.0, "R", reverse_on, Color(0.2, 0.45, 0.85))
	# gearbox: shift up / gear / shift down + AUTO | MANUAL switch
	var hint_on := shift_hint and int(Time.get_ticks_msec() / 220) % 2 == 0
	_round_button(_shift_up_center(), 40.0, "+", hint_on, Color(0.95, 0.55, 0.1) if hint_on else Color(0.25, 0.3, 0.4))
	_round_button(_shift_dn_center(), 40.0, "−", false, Color(0.25, 0.3, 0.4))
	var gc := _shift_up_center().lerp(_shift_dn_center(), 0.5) + Vector2(0, -92.0)
	_round_button(_mode_center() + Vector2(0, 0), 36.0, "AUTO" if auto_on else "MAN", auto_on, Color(0.2, 0.55, 0.45))
	_round_button(_reset_center(), 30.0, "↺", false, Color(0.3, 0.3, 0.35))
	_round_button(_radio_center(), 30.0, "♪", false, Color(0.55, 0.3, 0.6))
	_round_button(_menu_center(), 30.0, "☰", false, Color(0.2, 0.2, 0.25))
	if GameConfig.DEBUG_KEYS:
		for i in DEBUG_BUTTONS.size():
			_round_button(_debug_center(i), 24.0, DEBUG_LABELS[i], false, Color(0.25, 0.25, 0.3))
