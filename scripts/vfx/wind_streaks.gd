extends Control
## 高空高速氣流特效：在捲動關卡中於整個遊戲視窗（0..320）持續吹過高速氣流線。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)

var active: bool = false
var _streaks: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 28:
		_streaks.append(_make_streak(true))


func set_active(enabled: bool) -> void:
	active = enabled
	visible = enabled
	if enabled:
		queue_redraw()


func _make_streak(random_y: bool = false) -> Dictionary:
	var vp := get_viewport_rect().size
	var w := maxf(384.0, vp.x)
	var max_h := 320.0 if vp.y > 340.0 else maxf(320.0, vp.y)
	var length := randf_range(18.0, 48.0)
	return {
		"x": randf_range(6.0, w - 6.0),
		"y": randf_range(24.0, max_h) if random_y else (24.0 - length),
		"len": length,
		"speed": randf_range(260.0, 430.0),
		"bright": randf() < 0.45,
		"alpha": randf_range(0.35, 0.78),
	}


func _process(delta: float) -> void:
	if not active:
		return
	var vp := get_viewport_rect().size
	var max_h := 320.0 if vp.y > 340.0 else maxf(320.0, vp.y)
	for i in _streaks.size():
		var s: Dictionary = _streaks[i]
		s["y"] = float(s["y"]) + float(s["speed"]) * delta
		if float(s["y"]) > max_h + 12.0:
			_streaks[i] = _make_streak(false)
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var vp := get_viewport_rect().size
	var max_h := 320.0 if vp.y > 340.0 else maxf(320.0, vp.y)
	for s in _streaks:
		var y0 := float(s["y"])
		var y1 := minf(max_h, y0 + float(s["len"]))
		if y1 <= 24.0 or y0 >= max_h:
			continue
		var y_clamped0 := maxf(24.0, y0)
		var base_col: Color = S0 if bool(s["bright"]) else S1
		var col := Color(base_col.r, base_col.g, base_col.b, float(s["alpha"]))
		var x := float(s["x"])
		draw_line(Vector2(x, y_clamped0), Vector2(x, y1), col, 1.5 if bool(s["bright"]) else 1.0)
