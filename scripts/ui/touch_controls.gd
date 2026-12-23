extends Control
## 手機網頁版多點觸控虛擬按鍵（嚴格 4 色階）：
## 左半邊滑動虛擬搖桿移動、右下角按住射擊、右上角暫停按鈕。
## PC 上預設隱藏；偵測到觸控螢幕、首次觸控事件，或按 F3 預覽時顯示。

const S0 := Color(1.0, 1.0, 1.0, 0.85)
const S1 := Color(0.66, 0.66, 0.66, 0.65)
const S3 := Color(0.0, 0.0, 0.0, 0.55)

var block_controls: Callable
var move_vector: Vector2 = Vector2.ZERO

var _touch_enabled: bool = false
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2(54.0, 266.0)
var _joy_knob: Vector2 = Vector2(54.0, 266.0)
var _fire_touch_id: int = -1
var _dash_touch_id: int = -1
var _shoot_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_enabled = DisplayServer.is_touchscreen_available()
	visible = _touch_enabled
	resized.connect(queue_redraw)
	var l := _get_layout()
	_joy_origin = l["joy_base"]
	_joy_knob = l["joy_base"]
	queue_redraw()


func _get_layout() -> Dictionary:
	var vp := get_viewport_rect().size
	var w := maxf(384.0, vp.x)
	var h := maxf(320.0, vp.y)
	var is_portrait := h >= 400.0
	if is_portrait:
		var cy := maxf(320.0 + 106.0, h - 110.0)
		var deck_top := maxf(320.0, h - 246.0)
		return {
			"portrait": true,
			"joy_base": Vector2(82.0, cy),
			"joy_radius": 38.0,
			"joy_min": Vector2(48.0, maxf(356.0, cy - 96.0)),
			"joy_max": Vector2(w * 0.5 - 32.0, h - 44.0),
			"joy_top": deck_top,
			"fire_pos": Vector2(w - 64.0, cy + 4.0),
			"fire_radius": 34.0,
			"dash_pos": Vector2(w - 142.0, cy + 26.0),
			"dash_radius": 24.0,
			"ult_pos": Vector2(w - 64.0, cy - 68.0),
			"ult_radius": 24.0,
			"pause_rect": Rect2(w - 38.0, 28.0, 32.0, 18.0),
		}
	return {
		"portrait": false,
		"joy_base": Vector2(58.0, h - 56.0),
		"joy_radius": 32.0,
		"joy_min": Vector2(36.0, 60.0),
		"joy_max": Vector2(w * 0.5 - 36.0, h - 30.0),
		"joy_top": 24.0,
		"fire_pos": Vector2(w - 50.0, h - 54.0),
		"fire_radius": 26.0,
		"dash_pos": Vector2(w - 112.0, h - 38.0),
		"dash_radius": 20.0,
		"ult_pos": Vector2(w - 50.0, h - 112.0),
		"ult_radius": 20.0,
		"pause_rect": Rect2(w - 38.0, 28.0, 32.0, 18.0),
	}


func _process(_delta: float) -> void:
	var blocked: bool = block_controls.is_valid() and bool(block_controls.call())
	if blocked:
		_release_all()
	visible = _touch_enabled and not blocked


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		_touch_enabled = not _touch_enabled
		if not _touch_enabled:
			_release_all()
		queue_redraw()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		if not _touch_enabled:
			_touch_enabled = true
		if block_controls.is_valid() and block_controls.call():
			return
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_touch_down(st.index, st.position)
		else:
			_handle_touch_up(st.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		if not _touch_enabled or (block_controls.is_valid() and block_controls.call()):
			return
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joystick(sd.position)
			queue_redraw()


func _handle_touch_down(idx: int, pos: Vector2) -> void:
	var l := _get_layout()
	var pause_r: Rect2 = l["pause_rect"]
	if pause_r.has_point(pos):
		var ev := InputEventAction.new()
		ev.action = &"pause"
		ev.pressed = true
		Input.parse_input_event(ev)
		return

	var half_w := maxf(384.0, get_viewport_rect().size.x) * 0.5
	var joy_top: float = l["joy_top"]
	if pos.y > joy_top and pos.x < half_w and _joy_touch_id == -1:
		_joy_touch_id = idx
		_joy_origin = pos.clamp(l["joy_min"], l["joy_max"])
		_joy_knob = _joy_origin
		move_vector = Vector2.ZERO
		return

	var dash_p: Vector2 = l["dash_pos"]
	var dash_r: float = l["dash_radius"]
	if pos.distance_to(dash_p) <= dash_r + 5.0 and _dash_touch_id == -1:
		_dash_touch_id = idx
		_set_action(&"dash", true)
		return

	var ult_p: Vector2 = l["ult_pos"]
	var ult_r: float = l["ult_radius"]
	if pos.distance_to(ult_p) <= ult_r + 5.0:
		_tap_action(&"ultimate")
		return

	if pos.y > joy_top and pos.x >= half_w and _fire_touch_id == -1:
		_fire_touch_id = idx
		_set_shoot(true)


func _handle_touch_up(idx: int) -> void:
	var l := _get_layout()
	var joy_b: Vector2 = l["joy_base"]
	if idx == _joy_touch_id:
		_joy_touch_id = -1
		_joy_origin = joy_b
		_joy_knob = joy_b
		move_vector = Vector2.ZERO
	if idx == _fire_touch_id:
		_fire_touch_id = -1
		_set_shoot(false)
	if idx == _dash_touch_id:
		_dash_touch_id = -1
		_set_action(&"dash", false)


func _update_joystick(pos: Vector2) -> void:
	var l := _get_layout()
	var joy_r: float = l["joy_radius"]
	var delta := pos - _joy_origin
	var len := delta.length()
	if len > joy_r:
		delta = delta / len * joy_r
	_joy_knob = _joy_origin + delta
	if len < 4.0:
		move_vector = Vector2.ZERO
	else:
		move_vector = delta / minf(len, joy_r)
		if move_vector.length() > 1.0:
			move_vector = move_vector.normalized()


func _tap_action(act: StringName) -> void:
	var down := InputEventAction.new()
	down.action = act
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = act
	up.pressed = false
	Input.parse_input_event.call_deferred(up)


func _set_shoot(active: bool) -> void:
	if _shoot_active == active:
		return
	_shoot_active = active
	_set_action(&"shoot", active)


func _set_action(act: StringName, active: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = act
	ev.pressed = active
	Input.parse_input_event(ev)


func _release_all() -> void:
	var l := _get_layout()
	var joy_b: Vector2 = l["joy_base"]
	_joy_touch_id = -1
	_fire_touch_id = -1
	_joy_origin = joy_b
	_joy_knob = joy_b
	move_vector = Vector2.ZERO
	_set_shoot(false)


func _draw() -> void:
	if not visible:
		return
	var l := _get_layout()
	var joy_b: Vector2 = l["joy_base"]
	var joy_r: float = l["joy_radius"]
	var fire_p: Vector2 = l["fire_pos"]
	var fire_r: float = l["fire_radius"]
	var dash_p: Vector2 = l["dash_pos"]
	var dash_r: float = l["dash_radius"]
	var ult_p: Vector2 = l["ult_pos"]
	var ult_r: float = l["ult_radius"]
	var pause_r: Rect2 = l["pause_rect"]

	# 左側虛擬搖桿
	var base: Vector2 = _joy_origin if _joy_touch_id != -1 else joy_b
	var knob: Vector2 = _joy_knob if _joy_touch_id != -1 else joy_b
	draw_circle(base, joy_r, S3)
	draw_arc(base, joy_r, 0.0, TAU, 24, S1, 1.5)
	draw_circle(knob, 10.0, S0 if _joy_touch_id != -1 else S1)

	# 右側開火按鈕
	draw_circle(fire_p, fire_r, S1 if _shoot_active else S3)
	draw_arc(fire_p, fire_r, 0.0, TAU, 24, S0 if _shoot_active else S1, 2.0)
	draw_line(fire_p + Vector2(-8, 0), fire_p + Vector2(8, 0), S0, 1.5)
	draw_line(fire_p + Vector2(0, -8), fire_p + Vector2(0, 8), S0, 1.5)

	# 衝刺小按鈕
	draw_circle(dash_p, dash_r, S3)
	draw_arc(dash_p, dash_r, 0.0, TAU, 24, S1, 1.5)
	draw_string(PixelFontHelper.get_crisp_font(), dash_p + Vector2(-12, 4), L10n.t("ui.touch.dash"), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, S0)

	# 集滿能量顯示 [爆] 鈕
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "ult_charge" in game and game.ult_charge >= game.ult_max:
		draw_circle(ult_p, ult_r, S1)
		draw_arc(ult_p, ult_r, 0.0, TAU, 24, S0, 2.0)
		draw_string(PixelFontHelper.get_crisp_font(), ult_p + Vector2(-12, 4), L10n.t("ui.touch.ult"), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, S0)

	# 右上暫停按鈕 [II]
	draw_rect(pause_r, S3)
	draw_rect(pause_r, S1, false, 1.0)
	draw_rect(Rect2(pause_r.position + Vector2(11, 4), Vector2(3, 10)), S0)
	draw_rect(Rect2(pause_r.position + Vector2(18, 4), Vector2(3, 10)), S0)
