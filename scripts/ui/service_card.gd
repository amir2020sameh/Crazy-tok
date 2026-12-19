class_name ServiceCard
extends PanelContainer
## A small glass card with big buttons (works with touch and with the keyboard) - ride requests, line selection, "Depart".
## items: [{"id": "accept", "text": "...", "kind": "ok" | "gold" | "bad" | "plain"}]
## Keys while open: 1-5 = n-th button, Y / Enter = first button, N / Esc = the red button.
signal picked(id: String)

var _title: Label
var _sub: Label
var _rows: VBoxContainer
var _bar: ColorRect
var _items: Array = []
var _timeout := -1.0
var _t := 0.0
var _open := false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -300
	offset_right = 300
	offset_top = 150
	var theme := Theme.new()
	var f := FontFile.new()
	f.load_dynamic_font("res://assets/ui/fonts/DejaVuSans.ttf")
	var fb := FontFile.new()
	fb.load_dynamic_font("res://assets/ui/fonts/DejaVuSans-Bold.ttf")
	theme.default_font = f
	theme.default_font_size = 22
	theme.set_font("font", "Button", fb)
	self.theme = theme
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.10, 0.88)
	sb.border_color = Color(1.0, 0.78, 0.25, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 16
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	_title = Label.new()
	_title.add_theme_font_override("font", fb)
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("#FFC107"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 19)
	_sub.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sub)
	_bar = ColorRect.new()
	_bar.color = Color(1.0, 0.78, 0.25, 0.9)
	_bar.custom_minimum_size = Vector2(564, 5)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_bar)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	col.add_child(_rows)


func is_open() -> bool:
	return _open


func show_card(title: String, sub: String, items: Array, timeout: float = -1.0) -> void:
	_title.text = title
	_sub.text = sub
	_items = items
	_timeout = timeout
	_t = timeout
	for c in _rows.get_children():
		c.queue_free()
	for i in items.size():
		var it: Dictionary = items[i]
		var b := Button.new()
		b.text = String(it["text"])
		b.custom_minimum_size = Vector2(0, 62)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 21)
		var kind := String(it.get("kind", "plain"))
		var bg := Color(0.16, 0.20, 0.32)
		var fg := Color.WHITE
		match kind:
			"ok": bg = Color(0.16, 0.58, 0.30)
			"gold":
				bg = Color(1.0, 0.76, 0.16)
				fg = Color(0.18, 0.10, 0.0)
			"bad": bg = Color(0.55, 0.16, 0.20)
		for st in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = bg.lightened(0.12 if st == "hover" else (-0.12 if st == "pressed" else 0.0))
			s.set_corner_radius_all(14)
			s.border_color = Color(1, 1, 1, 0.25)
			s.set_border_width_all(2)
			s.content_margin_left = 12
			s.content_margin_right = 12
			b.add_theme_stylebox_override(st, s)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, fg)
		var id := String(it["id"])
		b.pressed.connect(func(): _pick(id))
		_rows.add_child(b)
	_bar.visible = timeout > 0.0
	_open = true
	visible = true
	reset_size()


func set_sub(text: String) -> void:
	_sub.text = text


func hide_card() -> void:
	_open = false
	visible = false


func _pick(id: String) -> void:
	if not _open:
		return
	hide_card()
	picked.emit(id)


func _process(dt: float) -> void:
	if not _open:
		return
	if _timeout > 0.0:
		_t -= dt
		_bar.custom_minimum_size.x = 564.0 * clampf(_t / _timeout, 0.0, 1.0)
		_bar.size.x = _bar.custom_minimum_size.x
		if _t <= 0.0:
			_pick("timeout")


func _unhandled_key_input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).keycode
	if k >= KEY_1 and k <= KEY_5:
		var i := k - KEY_1
		if i < _items.size():
			_pick(String(_items[i]["id"]))
	elif k == KEY_Y or k == KEY_ENTER:
		_pick(String(_items[0]["id"]))
	elif k == KEY_N or k == KEY_ESCAPE:
		for it in _items:
			if String(it.get("kind", "")) == "bad":
				_pick(String(it["id"]))
				return
