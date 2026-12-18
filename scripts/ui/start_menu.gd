class_name StartMenu
extends Control
## The menu shown before the game (and again, as a pause menu, from the on-screen menu button).
## Tabs: Vehicle - Paint - Accessories - Fuel - Music - Settings.  A turntable (Showroom) shows the chosen vehicle in real 3D.
## Everything chosen here is stored in SaveData; Main reads it when the player presses PLAY / RESUME.

signal play_pressed
signal settings_changed

const TABS := [
	["vehicle", "Vehicle", "العربية"], ["paint", "Paint", "الدهان"], ["acc", "Accessories", "إكسسوارات"],
	["fuel", "Fuel", "البنزين"], ["music", "Music", "الموسيقى"], ["settings", "Settings", "الإعدادات"],
]
const YELLOW := Color("#FFC107")
const ORANGE := Color("#FF8F00")
const NAVY_TOP := Color(0.17, 0.20, 0.33, 0.88)
const NAVY_BOT := Color(0.07, 0.09, 0.17, 0.88)
const PANEL_W := 470.0

var radio: RadioPlayer
var pause_mode := false
var tank_live: Callable = Callable()             # () -> {"fuel": float}  (reserved, the live values are synced via SaveData)

var _show: Showroom
var _tab := "vehicle"
var _page: VBoxContainer
var _tab_btns := {}
var _money_lbl: Label
var _name_lbl: Label
var _play_btn: Button
var _theme: Theme
var _click: AudioStreamPlayer
var _paint_zone := "body"                        # "body" | "accent"
var _hsv := Vector3(0.0, 0.8, 0.8)
var _now_lbl: Label
var _music_list: VBoxContainer
var _msg_lbl: Label
var _file_dialog: FileDialog
var _scroll: ScrollContainer
var _built_tab := ""
var _holder: Control
var _play_pulse: Tween
var _tex_cache := {}
var _hint: Label


# =====================================================================================================================
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_theme = _make_theme()
	theme = _theme
	_click = AudioStreamPlayer.new()
	_click.stream = load("res://assets/audio/click.wav")
	_click.volume_db = -6.0
	add_child(_click)
	# --- 3D showroom fills the screen
	_show = Showroom.new()
	_show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show.shift = 0.5
	add_child(_show)
	# --- darkening gradient behind the side panel so text stays readable
	var shade := ColorRect.new()
	shade.color = Color.WHITE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade_mat := ShaderMaterial.new()
	shade_mat.shader = load("res://shaders/menu_overlay.gdshader")
	shade.material = shade_mat
	add_child(shade)
	_build_top_bar()
	_build_side_panel()
	_build_bottom()
	_build_file_dialog()
	if radio:
		radio.station_changed.connect(func(_i, _t): if _tab == "music": _refresh_music())
	_select_tab("vehicle")
	_refresh_vehicle_view()
	_intro()


func open(as_pause: bool) -> void:
	pause_mode = as_pause
	_play_btn.text = ("RESUME  ▶\nمتابعة" if as_pause else "PLAY  ▶\nالعب")
	visible = true
	_refresh_money()
	_refresh_vehicle_view()
	_select_tab(_tab)
	_intro()


# ---- theme ------------------------------------------------------------------------------------------------------
func _make_theme() -> Theme:
	var t := Theme.new()
	var font := FontFile.new()
	font.load_dynamic_font("res://assets/ui/fonts/DejaVuSans.ttf")
	var bold := FontFile.new()
	bold.load_dynamic_font("res://assets/ui/fonts/DejaVuSans-Bold.ttf")
	t.default_font = font
	t.default_font_size = 22
	t.set_font("font", "Button", bold)
	t.set_font_size("font_size", "Button", 21)
	t.set_color("font_color", "Button", Color(0.95, 0.96, 1.0))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(0.16, 0.09, 0.0))
	t.set_color("font_hover_pressed_color", "Button", Color(0.16, 0.09, 0.0))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.6))
	t.set_stylebox("normal", "Button", _grad_box(NAVY_TOP, NAVY_BOT, 14, Color(1, 1, 1, 0.16), 2.0))
	t.set_stylebox("hover", "Button", _grad_box(Color(0.24, 0.28, 0.44, 0.94), Color(0.11, 0.14, 0.26, 0.94), 14, Color(1.0, 0.8, 0.3, 0.7), 2.0))
	t.set_stylebox("pressed", "Button", _grad_box(Color("#FFD54F"), Color("#FF9800"), 14, Color(1, 1, 1, 0.75), 2.0))
	t.set_stylebox("hover_pressed", "Button", _grad_box(Color("#FFE082"), Color("#FFA726"), 14, Color(1, 1, 1, 0.85), 2.0))
	t.set_stylebox("disabled", "Button", _grad_box(Color(0.1, 0.1, 0.14, 0.6), Color(0.06, 0.06, 0.09, 0.6), 14, Color(1, 1, 1, 0.08), 2.0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# glass panel with a thin golden edge and a soft shadow
	var gp := StyleBoxFlat.new()
	gp.bg_color = Color(0.03, 0.04, 0.09, 0.72)
	gp.border_color = Color(1.0, 0.78, 0.25, 0.5)
	gp.set_border_width_all(2)
	gp.set_corner_radius_all(22)
	gp.shadow_color = Color(0, 0, 0, 0.55)
	gp.shadow_size = 22
	gp.shadow_offset = Vector2(0, 6)
	gp.content_margin_left = 16
	gp.content_margin_right = 10
	gp.content_margin_top = 12
	gp.content_margin_bottom = 12
	t.set_stylebox("panel", "PanelContainer", gp)
	t.set_stylebox("fill", "ProgressBar", _grad_box(Color("#FFE082"), Color("#FF9800"), 7, Color(0, 0, 0, 0), 0.0))
	t.set_stylebox("background", "ProgressBar", _grad_box(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.07), 7, Color(0, 0, 0, 0), 0.0))
	t.set_font_size("font_size", "ProgressBar", 16)
	# sliders: slim track, golden fill, round gold knob
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = YELLOW
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _knob_tex(30, Color("#FFD54F"))
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", _knob_tex(30, Color("#FFF0B0")))
	t.set_icon("grabber_disabled", "HSlider", knob)
	# scroll bar
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(1, 1, 1, 0.06)
	sb_track.set_corner_radius_all(8)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(1.0, 0.78, 0.25, 0.55)
	sb_grab.set_corner_radius_all(8)
	var sb_grab_hi := StyleBoxFlat.new()
	sb_grab_hi.bg_color = Color(1.0, 0.85, 0.4, 0.85)
	sb_grab_hi.set_corner_radius_all(8)
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_hi)
	return t


func _box(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


## Rounded gradient 9-patch drawn once into a small texture (StyleBoxFlat has no gradients).
func _grad_box(top: Color, bot: Color, radius: int, border: Color, bw: float) -> StyleBoxTexture:
	var key := "%s|%s|%d|%s|%.1f" % [top, bot, radius, border, bw]
	var tex: ImageTexture
	if _tex_cache.has(key):
		tex = _tex_cache[key]
	else:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var half := Vector2(n, n) * 0.5
		for y in n:
			var fill := top.lerp(bot, float(y) / float(n - 1))
			for x in n:
				var q := (Vector2(x + 0.5, y + 0.5) - half).abs() - (half - Vector2(radius, radius))
				var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius
				var cover := clampf(0.5 - d, 0.0, 1.0)
				var inner := clampf(0.5 - (d + bw), 0.0, 1.0) if bw > 0.0 else 1.0
				var rgb := Color(border.r, border.g, border.b).lerp(Color(fill.r, fill.g, fill.b), inner)
				var al := cover * lerpf(border.a, fill.a, inner)
				img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, al))
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var m := float(radius) + 6.0
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _knob_tex(size: int, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := (Vector2(x + 0.5, y + 0.5) - c).length()
			var r := size * 0.5 - 1.0
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var rim := clampf(d - (r - 3.0), 0.0, 1.0)
			var k := col.lerp(Color(0.5, 0.3, 0.0), rim * 0.55)
			k = k.lerp(Color.WHITE, clampf(1.0 - d / (r * 0.9), 0.0, 1.0) * 0.25)
			img.set_pixel(x, y, Color(k.r, k.g, k.b, a))
	return ImageTexture.create_from_image(img)


# ---- frame ------------------------------------------------------------------------------------------------------
func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 12
	bar.offset_bottom = 88
	bar.name = "TopBar"
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	bar.add_child(row)
	# logo: a little yellow tuk-tuk badge + two-tone title
	var badge := PanelContainer.new()
	var bs := _box(YELLOW, Color(1, 1, 1, 0.9), 16)
	bs.content_margin_left = 10
	bs.content_margin_right = 10
	bs.content_margin_top = 2
	bs.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", bs)
	var bl := Label.new()
	bl.text = "3D"
	bl.add_theme_font_size_override("font_size", 28)
	bl.add_theme_color_override("font_color", Color(0.16, 0.09, 0.0))
	badge.add_child(bl)
	row.add_child(badge)
	var title := RichTextLabel.new()
	title.bbcode_enabled = true
	title.fit_content = true
	title.scroll_active = false
	title.text = "[font_size=34][color=#FFFFFF]CRAZY [/color][color=#FFC107]TUK-TUK[/color][/font_size]   [font_size=26][color=#FFB74D]توكتوك مجنون[/color][/font_size]"
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_font_override("bold_font", load("res://assets/ui/fonts/DejaVuSans-Bold.ttf"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	# wallet pill with a gold coin
	var pill := PanelContainer.new()
	var ps := _box(Color(0.0, 0.0, 0.0, 0.35), Color(1.0, 0.8, 0.3, 0.6), 24)
	ps.content_margin_top = 4
	ps.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", ps)
	row.add_child(pill)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	pill.add_child(prow)
	var coin := PanelContainer.new()
	var cs := _box(Color("#FFC107"), Color("#FFF3C0"), 18)
	cs.content_margin_left = 7
	cs.content_margin_right = 7
	cs.content_margin_top = 0
	cs.content_margin_bottom = 0
	coin.add_theme_stylebox_override("panel", cs)
	var cl := Label.new()
	cl.text = "E£"
	cl.add_theme_font_size_override("font_size", 18)
	cl.add_theme_color_override("font_color", Color(0.3, 0.17, 0.0))
	coin.add_child(cl)
	prow.add_child(coin)
	_money_lbl = Label.new()
	_money_lbl.add_theme_font_size_override("font_size", 26)
	_money_lbl.add_theme_color_override("font_color", Color("#FFE082"))
	_money_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prow.add_child(_money_lbl)
	_refresh_money()


func _build_side_panel() -> void:
	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	holder.offset_left = 16
	holder.offset_top = 96
	holder.offset_bottom = -16
	holder.offset_right = 16 + PANEL_W
	holder.add_theme_constant_override("separation", 10)
	holder.clip_contents = true
	holder.name = "SidePanel"
	add_child(holder)
	_holder = holder
	# two rows of tabs
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	holder.add_child(grid)
	for t in TABS:
		var b := Button.new()
		b.text = "%s\n%s" % [t[1], t[2]]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_on_tab_pressed.bind(t[0]))
		grid.add_child(b)
		_tab_btns[t[0]] = b
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14                           # a slightly shaky finger tap must not turn into a scroll
	sc.get_v_scroll_bar().custom_minimum_size.x = 16  # fatter scroll bar for fingers
	panel.add_child(sc)
	_scroll = sc
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 10)
	sc.add_child(_page)


func _build_bottom() -> void:
	_play_btn = Button.new()
	_play_btn.text = "PLAY  ▶\nالعب"
	_play_btn.add_theme_font_size_override("font_size", 30)
	_play_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_play_btn.offset_left = -350
	_play_btn.offset_right = -22
	_play_btn.offset_top = -114
	_play_btn.offset_bottom = -22
	var pn := _grad_box(Color("#FFE082"), Color("#FF9800"), 24, Color(1, 1, 1, 0.9), 3.0)
	var ph := _grad_box(Color("#FFECB3"), Color("#FFB300"), 24, Color(1, 1, 1, 1.0), 3.0)
	var pp := _grad_box(Color("#FFB300"), Color("#EF6C00"), 24, Color(1, 1, 1, 0.9), 3.0)
	_play_btn.add_theme_stylebox_override("normal", pn)
	_play_btn.add_theme_stylebox_override("hover", ph)
	_play_btn.add_theme_stylebox_override("pressed", pp)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_play_btn.add_theme_color_override(k, Color(0.16, 0.08, 0.0))
	_play_btn.pivot_offset = Vector2(164, 46)
	_play_btn.pressed.connect(func():
		_play_click()
		SaveData.save()
		play_pressed.emit())
	add_child(_play_btn)
	var shine := ColorRect.new()
	shine.color = Color.WHITE
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/shine.gdshader")
	sm.set_shader_parameter("size", Vector2(328, 92))
	sm.set_shader_parameter("radius", 24.0)
	shine.material = sm
	_play_btn.add_child(shine)
	# vehicle name + prev / next arrows under the turntable
	var nav := HBoxContainer.new()
	nav.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav.offset_left = PANEL_W + 40
	nav.offset_right = -372
	nav.offset_top = -108
	nav.offset_bottom = -24
	nav.add_theme_constant_override("separation", 12)
	add_child(nav)
	var prev := _round_btn("◀", func(): _cycle_vehicle(-1))
	nav.add_child(prev)
	var name_box := PanelContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nb := _box(Color(0.02, 0.03, 0.08, 0.55), Color(1.0, 0.78, 0.25, 0.35), 20)
	name_box.add_theme_stylebox_override("panel", nb)
	nav.add_child(name_box)
	_name_lbl = Label.new()
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 26)
	_name_lbl.add_theme_color_override("font_color", Color("#FFE082"))
	_name_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_name_lbl.add_theme_constant_override("outline_size", 8)
	name_box.add_child(_name_lbl)
	nav.add_child(_round_btn("▶", func(): _cycle_vehicle(1)))
	# hint
	_hint = Label.new()
	_hint.text = "اسحب لتدوير العربية   |   Drag to rotate"
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = 60
	_hint.offset_right = 520
	_hint.offset_top = 104
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


## Slide-in / fade-in when the menu opens; the PLAY button breathes.
## Hover / press feedback for every button below `root` (scale pop, like a console game menu).
func _juice(root: Node) -> void:
	for c in root.get_children():
		if c is Button and not c.has_meta("juiced"):
			var b := c as Button
			b.set_meta("juiced", true)
			b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
			b.pivot_offset = b.size * 0.5
			b.mouse_entered.connect(func():
				if b != _play_btn:
					create_tween().tween_property(b, "scale", Vector2(1.03, 1.03), 0.10))
			b.mouse_exited.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
			b.button_down.connect(func(): create_tween().tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
			b.button_up.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		_juice(c)


func _pop_name() -> void:
	if _name_lbl == null:
		return
	_name_lbl.pivot_offset = _name_lbl.size * 0.5
	_name_lbl.scale = Vector2(0.85, 0.85)
	_name_lbl.modulate.a = 0.3
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_name_lbl, "scale", Vector2.ONE, 0.35)
	t.tween_property(_name_lbl, "modulate:a", 1.0, 0.25)


func _intro() -> void:
	var i := 0
	for k in _tab_btns:
		var tb: Button = _tab_btns[k]
		tb.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.08 + i * 0.06)
		tw.tween_property(tb, "modulate:a", 1.0, 0.3)
		i += 1
	if _holder:
		_holder.modulate.a = 0.0
		var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_holder, "modulate:a", 1.0, 0.45)
		t.tween_property(_holder, "offset_left", 16.0, 0.45).from(-44.0)
		t.tween_property(_holder, "offset_right", 16.0 + PANEL_W, 0.45).from(-44.0 + PANEL_W)
	if _hint:
		_hint.modulate.a = 1.0
		var th := create_tween()
		th.tween_interval(6.0)
		th.tween_property(_hint, "modulate:a", 0.0, 1.5)
	if _play_pulse:
		_play_pulse.kill()
	if _play_btn:
		_play_pulse = create_tween().set_loops()
		_play_pulse.tween_property(_play_btn, "scale", Vector2(1.035, 1.035), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_play_pulse.tween_property(_play_btn, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _round_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(80, 80)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", _grad_box(Color(0.2, 0.23, 0.36, 0.9), Color(0.08, 0.1, 0.19, 0.9), 24, Color(1.0, 0.8, 0.3, 0.55), 2.0))
	b.pressed.connect(func():
		_play_click()
		cb.call())
	return b


func _build_file_dialog() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = false
	_file_dialog.filters = PackedStringArray(["*.mp3, *.ogg ; Songs (mp3 / ogg)"])
	_file_dialog.title = "Add songs"
	_file_dialog.min_size = Vector2i(900, 520)
	_file_dialog.files_selected.connect(_on_files_selected)
	add_child(_file_dialog)


# ---- selection helpers ----------------------------------------------------------------------------------------------
func _models() -> Array:
	return VehicleDefs.stage1_models()


func _selected() -> Dictionary:
	return VehicleDefs.model_by_id(String(SaveData.data["vehicle"]))


func _cycle_vehicle(dir: int) -> void:
	var ms := _models()
	var i := 0
	for k in ms.size():
		if ms[k]["id"] == SaveData.data["vehicle"]:
			i = k
	_select_vehicle(ms[(i + dir + ms.size()) % ms.size()]["id"])


func _select_vehicle(id: String) -> void:
	SaveData.data["vehicle"] = id
	_refresh_vehicle_view()
	if _tab != "vehicle":
		_select_tab(_tab)
	else:
		_build_page()


func _refresh_vehicle_view() -> void:
	if _show == null or _name_lbl == null:
		return
	var m := _selected()
	var new_txt := "%s\n%s" % [VehicleDefs.en_name(m), m["name"]]
	if _name_lbl.text != new_txt:
		_name_lbl.text = new_txt
		_pop_name()
	_show.set_vehicle(m, SaveData.look_for(m["id"]), VehicleDefs.DRIVERS[int(SaveData.data["driver"])])


func _refresh_money() -> void:
	if _money_lbl:
		_money_lbl.text = "EGP  %.2f   جنيه" % float(SaveData.data["money"])


func _play_click() -> void:
	if _click:
		_click.play()
	if OS.get_name() == "Android":
		Input.vibrate_handheld(18)


# ---- tabs -------------------------------------------------------------------------------------------------------------
func _on_tab_pressed(id: String) -> void:
	_play_click()
	_select_tab(id)


func _select_tab(id: String) -> void:
	_tab = id
	for k in _tab_btns:
		_tab_btns[k].set_pressed_no_signal(k == id)
	_build_page()


func _build_page() -> void:
	var keep := _scroll.scroll_vertical if (_scroll and _built_tab == _tab) else 0   # stay where you were when a button rebuilds the page
	_built_tab = _tab
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	match _tab:
		"vehicle": _page_vehicle()
		"paint": _page_paint()
		"acc": _page_acc()
		"fuel": _page_fuel()
		"music": _page_music()
		"settings": _page_settings()
	if keep > 0 and _scroll:
		_restore_scroll.call_deferred(keep)
	_juice(_page)
	if keep == 0:
		_page.modulate.a = 0.0
		create_tween().tween_property(_page, "modulate:a", 1.0, 0.22)


func _restore_scroll(v: int) -> void:
	await get_tree().process_frame
	if _scroll and is_instance_valid(_scroll):
		_scroll.scroll_vertical = v


# ---- small widget factories -----------------------------------------------------------------------------------------
func _head(en: String, ar: String) -> Label:
	var l := Label.new()
	l.text = "%s   |   %s" % [en, ar]
	l.add_theme_color_override("font_color", YELLOW)
	l.add_theme_font_size_override("font_size", 22)
	l.clip_text = true
	_page.add_child(l)
	var ul := ColorRect.new()
	ul.color = Color(1.0, 0.78, 0.25, 0.45)
	ul.custom_minimum_size = Vector2(0, 2)
	_page.add_child(ul)
	return l


func _note(txt: String, col: Color = Color(0.75, 0.78, 0.82)) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PANEL_W - 70, 0)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", col)
	_page.add_child(l)
	return l


func _button(txt: String, cb: Callable, toggled: bool = false, h: float = 56.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if toggled:
		b.toggle_mode = true
		b.button_pressed = true
	b.pressed.connect(func():
		_play_click()
		cb.call())
	return b


func _slider_row(en: String, ar: String, value: float, lo: float, hi: float, on_change: Callable) -> void:
	var l := Label.new()
	l.text = "%s | %s" % [en, ar]
	l.add_theme_font_size_override("font_size", 18)
	_page.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = value
	s.custom_minimum_size = Vector2(0, 38)
	s.value_changed.connect(func(v: float): on_change.call(v))
	_page.add_child(s)


func _cycle_row(en: String, ar: String, options: Array, current: int, on_change: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 18)
	var idx := [current]
	var upd := func(): b.text = "%s | %s:   %s ▸" % [en, ar, options[idx[0]]]
	upd.call()
	b.pressed.connect(func():
		_play_click()
		idx[0] = (idx[0] + 1) % options.size()
		upd.call()
		on_change.call(idx[0]))
	_page.add_child(b)


func _toggle_row(en: String, ar: String, value: bool, on_change: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 18)
	var st := [value]
	var upd := func(): b.text = "%s | %s:   %s" % [en, ar, "ON ✔" if st[0] else "OFF ✘"]
	upd.call()
	b.pressed.connect(func():
		_play_click()
		st[0] = not st[0]
		upd.call()
		on_change.call(st[0]))
	_page.add_child(b)


# ---- page: vehicle -------------------------------------------------------------------------------------------------
func _page_vehicle() -> void:
	_head("Choose your vehicle", "اختار عربيتك")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_page.add_child(grid)
	var sel: String = SaveData.data["vehicle"]
	for m in _models():
		var b := Button.new()
		b.text = "%s\n%s" % [VehicleDefs.en_name(m), m["name"]]
		b.toggle_mode = true
		b.button_pressed = (m["id"] == sel)
		b.custom_minimum_size = Vector2(0, 66)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func():
			_play_click()
			_select_vehicle(m["id"]))
		grid.add_child(b)
	var m := _selected()
	_head("Specs", "المواصفات")
	_stat("Top speed | السرعة", float(m["speed"]), 1.4)
	_stat("Acceleration | التسارع", float(m["accel"]), 1.4)
	_stat("Handling | التحكم", float(m["handling"]), 1.5)
	_stat("Fuel tank | الخزان  (%d L)" % int(m["tank"]), float(m["tank"]), 40.0)
	_note(String(m["desc"]))
	_head("Driver", "السواق")
	var names := []
	for d in VehicleDefs.DRIVERS:
		names.append(d["name"])
	_cycle_row("Driver", "السواق", names, int(SaveData.data["driver"]), func(i: int):
		SaveData.data["driver"] = i
		_refresh_vehicle_view())
	_note(String(VehicleDefs.DRIVERS[int(SaveData.data["driver"])]["desc"]))


func _stat(label: String, v: float, vmax: float) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 17)
	_page.add_child(l)
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = vmax
	pb.value = v
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 16)
	_page.add_child(pb)


# ---- page: paint ---------------------------------------------------------------------------------------------------------
func _page_paint() -> void:
	var m := _selected()
	var id: String = m["id"]
	_head("Paint", "الدهان")
	var zrow := HBoxContainer.new()
	zrow.add_theme_constant_override("separation", 8)
	_page.add_child(zrow)
	for z in [["body", "Body\nالهيكل"], ["accent", "Accent\nالتفاصيل"]]:
		var b := Button.new()
		b.text = z[1]
		b.toggle_mode = true
		b.button_pressed = (_paint_zone == z[0])
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_play_click()
			_paint_zone = z[0]
			_build_page())
		zrow.add_child(b)
	_note("Glass, tyres and lamps are never painted. | الإزاز والكاوتش والكشافات ما بتتدهنش.")
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_page.add_child(grid)
	var cur := SaveData.paint_for(id)
	var cur_hex := String(cur["body"] if _paint_zone == "body" else cur["accent"]).to_upper()
	if _paint_zone == "accent":
		grid.add_child(_swatch(Color(0.25, 0.25, 0.28), "", cur_hex == "", "↺"))
	for c in PaintDefs.COLORS:
		grid.add_child(_swatch(Color(c["c"]), c["c"], cur_hex == String(c["c"]).to_upper(), ""))
	_head("Custom colour", "لون مخصص")
	var col := Color(cur_hex) if cur_hex != "" else Color(PaintDefs.DEFAULT_BODY)
	_hsv = Vector3(col.h, col.s, col.v)
	_slider_row("Hue", "درجة اللون", _hsv.x, 0.0, 1.0, func(v: float): _custom_color(id, v, -1.0, -1.0))
	_slider_row("Saturation", "التشبع", _hsv.y, 0.0, 1.0, func(v: float): _custom_color(id, -1.0, v, -1.0))
	_slider_row("Brightness", "السطوع", _hsv.z, 0.05, 1.0, func(v: float): _custom_color(id, -1.0, -1.0, v))
	_head("Finish", "نوع الدهان")
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 8)
	_page.add_child(frow)
	for f in PaintDefs.FINISHES:
		var b := Button.new()
		b.text = "%s\n%s" % [f["en"], f["ar"]]
		b.toggle_mode = true
		b.button_pressed = (cur["finish"] == f["id"])
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_play_click()
			SaveData.set_paint(id, "finish", f["id"])
			_show.set_look(SaveData.look_for(id))
			_build_page())
		frow.add_child(b)


func _swatch(c: Color, hex: String, selected: bool, glyph: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(58, 58)
	b.text = glyph
	var sb := _box(c, Color.WHITE if selected else Color(1, 1, 1, 0.25), 14)
	sb.set_border_width_all(5 if selected else 2)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(func():
		_play_click()
		var id: String = SaveData.data["vehicle"]
		SaveData.set_paint(id, "body" if _paint_zone == "body" else "accent", hex)
		_show.set_look(SaveData.look_for(id))
		_build_page())
	return b


func _custom_color(id: String, h: float, s: float, v: float) -> void:
	if h >= 0.0: _hsv.x = h
	if s >= 0.0: _hsv.y = s
	if v >= 0.0: _hsv.z = v
	var hex := "#" + Color.from_hsv(_hsv.x, _hsv.y, _hsv.z).to_html(false)
	SaveData.set_paint(id, "body" if _paint_zone == "body" else "accent", hex)
	_show.set_look(SaveData.look_for(id))


# ---- page: accessories -----------------------------------------------------------------------------------------------------
func _page_acc() -> void:
	var m := _selected()
	var id: String = m["id"]
	_head("Accessories", "الإكسسوارات")
	_note("Tap an item to switch its option. They appear on the real 3D model. | دوس على الإكسسوار عشان تغيّره.")
	var cur := SaveData.acc_for(id)
	for a in PaintDefs.accessories_for(m):
		var opts := []
		for o in a["opts"]:
			opts.append("%s / %s" % [o[1], o[2]])
		var start := PaintDefs.opt_index(a, String(cur.get(a["id"], a["opts"][0][0])))
		_cycle_row(a["en"], a["ar"], opts, start, func(i: int):
			SaveData.set_acc(id, a["id"], a["opts"][i][0])
			_show.set_look(SaveData.look_for(id)))
	_page.add_child(_button("Remove all accessories | شيل الكل", func():
		SaveData.data["acc"][id] = {}
		_show.set_look(SaveData.look_for(id))
		_build_page()))
	_note("Accessories are cosmetic for now. | الإكسسوارات شكلية حالياً.")


# ---- page: fuel ---------------------------------------------------------------------------------------------------------
func _page_fuel() -> void:
	var m := _selected()
	var id: String = m["id"]
	var tank := float(m["tank"])
	var price := float(m["full_cost"]) / maxf(tank, 1.0)
	var fuel := SaveData.fuel_for(id, tank)
	_head("Fuel", "البنزين")
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = tank
	pb.value = fuel
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 34)
	_page.add_child(pb)
	var l := Label.new()
	l.text = "%.1f / %.0f L      %.2f EGP per litre | سعر اللتر" % [fuel, tank, price]
	l.add_theme_font_size_override("font_size", 18)
	_page.add_child(l)
	_msg_lbl = _note("")
	for amt in [5.0, 10.0, -1.0]:
		var litres: float = minf(tank - fuel, amt) if amt > 0.0 else tank - fuel
		var cost := litres * price
		var txt := ("+%d L" % int(amt) if amt > 0.0 else "FULL TANK | فل") + "   —   %.2f EGP" % cost
		var b := _button(txt, func(): _buy_fuel(id, litres, cost))
		b.disabled = litres < 0.05 or cost > float(SaveData.data["money"]) + 0.001
		_page.add_child(b)
	if float(SaveData.data["money"]) < price:
		_note("Not enough money — earn some by carrying passengers in the city! | الفلوس مش كفاية.", Color(1, 0.6, 0.5))
	_note("You can also refuel at the gas stations in the city. | وممكن تتموّن من محطات البنزين في المدينة.")


func _buy_fuel(id: String, litres: float, cost: float) -> void:
	if litres <= 0.0 or cost > float(SaveData.data["money"]):
		return
	SaveData.data["money"] = float(SaveData.data["money"]) - cost
	var m := VehicleDefs.model_by_id(id)
	SaveData.set_fuel(id, SaveData.fuel_for(id, float(m["tank"])) + litres)
	_refresh_money()
	_build_page()


# ---- page: music ----------------------------------------------------------------------------------------------------------
func _page_music() -> void:
	_head("Music", "الموسيقى")
	if radio == null:
		_note("No music player.")
		return
	_now_lbl = Label.new()
	_now_lbl.add_theme_font_size_override("font_size", 22)
	_now_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_now_lbl.custom_minimum_size = Vector2(PANEL_W - 70, 0)
	_page.add_child(_now_lbl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_page.add_child(row)
	for spec in [["⏮", func(): radio.prev_track()], ["⏯", func(): radio.toggle_pause()], ["⏭", func(): radio.next_track()], ["⏹", func(): radio.set_station(-1)]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		var cb: Callable = spec[1]
		b.pressed.connect(func():
			_play_click()
			cb.call())
		row.add_child(b)
	_slider_row("Music volume", "صوت الموسيقى", float(SaveData.setting("music")), 0.0, 1.0, func(v: float):
		SaveData.set_setting("music", v)
		settings_changed.emit())
	_toggle_row("Radio on when the game starts", "الراديو يشتغل مع اللعبة", bool(SaveData.data["music"]["radio_on"]), func(v: bool):
		SaveData.data["music"]["radio_on"] = v)
	_head("Tracks", "الأغاني")
	_music_list = VBoxContainer.new()
	_music_list.add_theme_constant_override("separation", 6)
	_page.add_child(_music_list)
	_page.add_child(_button("＋  Add my songs | ضيف أغانيك", _open_add_songs))
	_msg_lbl = _note("Add your own .mp3 / .ogg songs (for example the Umm Kulthum or Amr Khairat tracks you own). They play here and on the in-game radio. | ضيف أغانيك الخاصة (mp3 أو ogg) وهتشتغل هنا وفي الراديو.")
	_refresh_music()


func _refresh_music() -> void:
	if radio == null or _music_list == null or not is_instance_valid(_music_list):
		return
	if _now_lbl and is_instance_valid(_now_lbl):
		var st := "⏸ " if radio.paused else ("▶ " if radio.index >= 0 else "■ ")
		_now_lbl.text = st + (radio.title() if radio.index >= 0 else "Stopped | واقف")
	for c in _music_list.get_children():
		_music_list.remove_child(c)
		c.queue_free()
	for i in radio.tracks.size():
		var t: Dictionary = radio.tracks[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var b := Button.new()
		b.text = ("♪  %s" % t["title"]) + (("   %s" % t["ar"]) if t["ar"] != "" else "")
		b.toggle_mode = true
		b.button_pressed = (i == radio.index)
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		var idx := i
		b.pressed.connect(func():
			_play_click()
			radio.set_station(idx))
		row.add_child(b)
		if t["user"]:
			var x := Button.new()
			x.text = "✕"
			x.custom_minimum_size = Vector2(56, 50)
			x.pressed.connect(func():
				_play_click()
				radio.remove_user_track(idx)
				_refresh_music())
			row.add_child(x)
		_music_list.add_child(row)


func _open_add_songs() -> void:
	if OS.get_name() == "Android":
		OS.request_permissions()
		for d in ["/storage/emulated/0/Music", "/storage/emulated/0/Download"]:
			if DirAccess.dir_exists_absolute(d):
				_file_dialog.current_dir = d
				break
	else:
		_file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)
	_file_dialog.popup_centered(Vector2i(900, 520))


func _on_files_selected(paths: PackedStringArray) -> void:
	var added := 0
	var err := ""
	for p in paths:
		var e := radio.add_user_file(p)
		if e == "":
			added += 1
		else:
			err = e
	if _msg_lbl and is_instance_valid(_msg_lbl):
		_msg_lbl.text = ("Added %d song(s). | تمت الإضافة" % added) if err == "" else err
	_refresh_music()


# ---- page: settings -------------------------------------------------------------------------------------------------------------
func _apply(key: String, v: Variant) -> void:
	SaveData.set_setting(key, v)
	settings_changed.emit()


func _page_settings() -> void:
	_head("Sound", "الصوت")
	_slider_row("Master volume", "الصوت العام", float(SaveData.setting("master")), 0.0, 1.0, func(v: float): _apply("master", v))
	_slider_row("Music volume", "صوت الموسيقى", float(SaveData.setting("music")), 0.0, 1.0, func(v: float): _apply("music", v))
	_slider_row("Engine & effects", "المحرك والمؤثرات", float(SaveData.setting("sfx")), 0.0, 1.0, func(v: float): _apply("sfx", v))
	_head("Graphics", "الجرافيك")
	_cycle_row("Quality", "الجودة", ["Low | منخفضة", "Medium | متوسطة", "High | عالية"], int(SaveData.setting("quality")), func(i: int): _apply("quality", i))
	_toggle_row("Shadows", "الظلال", bool(SaveData.setting("shadows")), func(v: bool): _apply("shadows", v))
	_toggle_row("Show FPS", "عرض الفريمات", bool(SaveData.setting("fps")), func(v: bool): _apply("fps", v))
	_head("World", "العالم")
	_cycle_row("Traffic", "الزحمة", ["Light | خفيفة", "Normal | عادية", "Busy | زحمة"], int(SaveData.setting("traffic")), func(i: int): _apply("traffic", i))
	_cycle_row("Pedestrians", "المشاة", ["Few | قليل", "Normal | عادي", "Crowded | كتير"], int(SaveData.setting("peds")), func(i: int): _apply("peds", i))
	_note("Traffic and pedestrians change the next time the city loads. | الزحمة والمشاة بتتغيّر مع التحميل الجاي.")
	_cycle_row("Start time", "وقت البداية", ["Morning | صباح", "Noon | ظهر", "Evening | مغرب", "Night | ليل"], int(SaveData.setting("start_time")), func(i: int): _apply("start_time", i))
	_toggle_row("Day / night cycle", "تغيّر الليل والنهار", bool(SaveData.setting("day_cycle")), func(v: bool): _apply("day_cycle", v))
	_head("Controls", "التحكم")
	_toggle_row("Automatic gearbox (off = you pick the gear)", "فتيس أوتوماتيك (مقفول = انت بتختار الغيار)", bool(SaveData.setting("auto_gear")), func(v: bool): _apply("auto_gear", v))
	_cycle_row("Camera distance", "بُعد الكاميرا", ["Close | قريبة", "Normal | عادية", "Far | بعيدة"], int(SaveData.setting("cam_dist")), func(i: int): _apply("cam_dist", i))
	_slider_row("Camera sensitivity", "حساسية الكاميرا", float(SaveData.setting("cam_sens")), 0.3, 2.0, func(v: float): _apply("cam_sens", v))
	_slider_row("Steering sensitivity", "حساسية الدركسيون", float(SaveData.setting("steer_sens")), 0.5, 1.6, func(v: float): _apply("steer_sens", v))
	_head("Game", "اللعبة")
	_toggle_row("Infinite fuel (testing)", "بنزين لا ينتهي (تجربة)", bool(SaveData.setting("infinite_fuel")), func(v: bool): _apply("infinite_fuel", v))
	var reset := _button("Reset progress | مسح التقدم", func(): _confirm_reset())
	_page.add_child(reset)


func _confirm_reset() -> void:
	var dlg := ConfirmationDialog.new()
	dlg.dialog_text = "Delete money, fuel, paint and accessories and start over?\nمسح الفلوس والدهانات والإكسسوارات والبدء من جديد؟"
	dlg.confirmed.connect(func():
		SaveData.reset_progress()
		_refresh_money()
		_refresh_vehicle_view()
		_build_page()
		settings_changed.emit())
	add_child(dlg)
	dlg.popup_centered()
