class_name Hud
extends Control
## Minimal on-screen display: speed, gear (D / R) and an optional fps counter.

var vehicle: ArcadeVehicle
var reverse_on := false
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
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
	var gear := "R" if reverse_on else "D"
	draw_string_outline(_font, c + Vector2(70, 0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 6, Color(0, 0, 0, 0.7))
	draw_string(_font, c + Vector2(70, 0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1.0, 0.8, 0.2) if not reverse_on else Color(0.5, 0.75, 1.0))
	if GameConfig.SHOW_FPS:
		draw_string_outline(_font, Vector2(18, 34), "%d fps" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.7))
		draw_string(_font, Vector2(18, 34), "%d fps" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 1.0, 0.7))
