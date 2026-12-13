extends Control
## 手機網頁版多點觸控虛擬按鍵（嚴格 4 色階）：
## 左半邊滑動虛擬搖桿移動、右下角按住射擊、右上角暫停按鈕。
## PC 上預設隱藏；偵測到觸控螢幕、首次觸控事件，或按 F3 預覽時顯示。

const S0 := Color(1.0, 1.0, 1.0, 0.85)
const S1 := Color(0.66, 0.66, 0.66, 0.65)
const S3 := Color(0.0, 0.0, 0.0, 0.55)

const JOY_BASE_POS := Vector2(54.0, 266.0)
const JOY_RADIUS: float = 28.0
const FIRE_BTN_POS := Vector2(338.0, 268.0)
const FIRE_BTN_RADIUS: float = 22.0
const DASH_BTN_POS := Vector2(284.0, 282.0)
const DASH_BTN_RADIUS: float = 16.0
const ULT_BTN_POS := Vector2(338.0, 214.0)
const ULT_BTN_RADIUS: float = 16.0
const PAUSE_RECT := Rect2(346.0, 28.0, 32.0, 18.0)

var block_controls: Callable
var move_vector: Vector2 = Vector2.ZERO

var _touch_enabled: bool = false
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = JOY_BASE_POS
var _joy_knob: Vector2 = JOY_BASE_POS
var _fire_touch_id: int = -1
var _shoot_active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_enabled = DisplayServer.is_touchscreen_available()
	visible = _touch_enabled
	queue_redraw()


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
	# 暫停小按鈕
	if PAUSE_RECT.has_point(pos):
		var ev := InputEventAction.new()
		ev.action = &"pause"
		ev.pressed = true
		Input.parse_input_event(ev)
		return

	# 左半畫面：虛擬搖桿（不含頂部 HUD 24px）
	if pos.y > 24.0 and pos.x < 192.0 and _joy_touch_id == -1:
		_joy_touch_id = idx
		_joy_origin = pos.clamp(Vector2(36.0, 60.0), Vector2(156.0, 290.0))
		_joy_knob = _joy_origin
		move_vector = Vector2.ZERO
		return

	# 右下衝刺按鈕 [衝]
	if pos.distance_to(DASH_BTN_POS) <= DASH_BTN_RADIUS + 4.0:
		_tap_action(&"dash")
		return

	# 右側爆發按鈕 [爆]（集滿才有效）
	if pos.distance_to(ULT_BTN_POS) <= ULT_BTN_RADIUS + 4.0:
		_tap_action(&"ultimate")
		return

	# 右半畫面：開火按鈕
	if pos.y > 24.0 and pos.x >= 192.0 and _fire_touch_id == -1:
		_fire_touch_id = idx
		_set_shoot(true)


func _handle_touch_up(idx: int) -> void:
	if idx == _joy_touch_id:
		_joy_touch_id = -1
		_joy_origin = JOY_BASE_POS
		_joy_knob = JOY_BASE_POS
		move_vector = Vector2.ZERO
	if idx == _fire_touch_id:
		_fire_touch_id = -1
		_set_shoot(false)


func _update_joystick(pos: Vector2) -> void:
	var delta := pos - _joy_origin
	var len := delta.length()
	if len > JOY_RADIUS:
		delta = delta / len * JOY_RADIUS
	_joy_knob = _joy_origin + delta
	if len < 4.0:
		move_vector = Vector2.ZERO
	else:
		move_vector = delta / minf(len, JOY_RADIUS)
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
	var ev := InputEventAction.new()
	ev.action = &"shoot"
	ev.pressed = active
	Input.parse_input_event(ev)


func _release_all() -> void:
	_joy_touch_id = -1
	_fire_touch_id = -1
	_joy_origin = JOY_BASE_POS
	_joy_knob = JOY_BASE_POS
	move_vector = Vector2.ZERO
	_set_shoot(false)


func _draw() -> void:
	if not visible:
		return
	# 左下虛擬搖桿
	var base := _joy_origin if _joy_touch_id != -1 else JOY_BASE_POS
	var knob := _joy_knob if _joy_touch_id != -1 else JOY_BASE_POS
	draw_circle(base, JOY_RADIUS, S3)
	draw_arc(base, JOY_RADIUS, 0.0, TAU, 24, S1, 1.5)
	draw_circle(knob, 10.0, S0 if _joy_touch_id != -1 else S1)

	# 右下開火按鈕
	draw_circle(FIRE_BTN_POS, FIRE_BTN_RADIUS, S1 if _shoot_active else S3)
	draw_arc(FIRE_BTN_POS, FIRE_BTN_RADIUS, 0.0, TAU, 24, S0 if _shoot_active else S1, 2.0)
	# 準星圖示（代表射擊）
	draw_line(FIRE_BTN_POS + Vector2(-8, 0), FIRE_BTN_POS + Vector2(8, 0), S0, 1.5)
	draw_line(FIRE_BTN_POS + Vector2(0, -8), FIRE_BTN_POS + Vector2(0, 8), S0, 1.5)

	# 右下衝刺小按鈕
	draw_circle(DASH_BTN_POS, DASH_BTN_RADIUS, S3)
	draw_arc(DASH_BTN_POS, DASH_BTN_RADIUS, 0.0, TAU, 20, S1, 1.5)
	draw_string(PixelFontHelper.get_crisp_font(), DASH_BTN_POS + Vector2(-8, 4), "衝", HORIZONTAL_ALIGNMENT_CENTER, 16, 11, S0)

	# 集滿能量顯示 [爆] 鈕
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "ult_charge" in game and game.ult_charge >= game.ult_max:
		draw_circle(ULT_BTN_POS, ULT_BTN_RADIUS, S1)
		draw_arc(ULT_BTN_POS, ULT_BTN_RADIUS, 0.0, TAU, 20, S0, 2.0)
		draw_string(PixelFontHelper.get_crisp_font(), ULT_BTN_POS + Vector2(-8, 4), "爆", HORIZONTAL_ALIGNMENT_CENTER, 16, 11, S0)

	# 右上暫停按鈕 [II]
	draw_rect(PAUSE_RECT, S3)
	draw_rect(PAUSE_RECT, S1, false, 1.0)
	draw_rect(Rect2(PAUSE_RECT.position + Vector2(11, 4), Vector2(3, 10)), S0)
	draw_rect(Rect2(PAUSE_RECT.position + Vector2(18, 4), Vector2(3, 10)), S0)
