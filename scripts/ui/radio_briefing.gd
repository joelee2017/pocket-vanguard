extends Control
## Game Boy 風格無線電通訊故事簡報框（支援打字機效果與按鍵／點擊推進）

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var _title: String = ""
var _lines: PackedStringArray = PackedStringArray()
var _line_idx: int = 0
var _char_count: float = 0.0
var _on_closed: Callable = Callable()
var _age: float = 0.0
var _hold_skip_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open(title_text: String, lines: PackedStringArray, on_closed: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_closed.is_valid():
			on_closed.call()
		return
	_title = title_text
	_lines = lines
	_line_idx = 0
	_char_count = 0.0
	_on_closed = on_closed
	_age = 0.0
	visible = true
	get_tree().paused = true
	if L10n and L10n.has_signal("language_changed") and not L10n.language_changed.is_connected(_on_lang_changed):
		L10n.language_changed.connect(_on_lang_changed)


func _on_lang_changed(_l: String) -> void:
	if visible:
		var cur := L10n.t(_lines[_line_idx]) if _line_idx < _lines.size() else ""
		_char_count = minf(_char_count, float(cur.length()))
		queue_redraw()
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"radio_open", 0.0, 120)
	if sfx and sfx.has_method("play_bgm"):
		sfx.play_bgm(&"title")
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_hold_skip_timer += delta
		if _hold_skip_timer >= 0.45:
			_hold_skip_timer = 0.0
			_skip_all()
			return
	else:
		_hold_skip_timer = 0.0
	var cur_key: String = _lines[_line_idx] if _line_idx < _lines.size() else ""
	var cur := L10n.t(cur_key)
	var cps := 70.0 if (L10n and L10n.lang == "en") else 36.0
	if _char_count < float(cur.length()):
		var prev_i := int(_char_count)
		_char_count = minf(float(cur.length()), _char_count + delta * cps)
		var next_i := int(_char_count)
		if next_i > prev_i and next_i % 3 == 0:
			var sfx := get_tree().get_first_node_in_group("sfx_player")
			if sfx and sfx.has_method("play"):
				sfx.play(&"type_blip", -3.0, 65)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var advance := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_skip_all()
			return
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_Z]:
			advance = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	if advance:
		get_viewport().set_input_as_handled()
		_step_dialogue()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_step_dialogue()


func _skip_all() -> void:
	visible = false
	get_tree().paused = false
	if _on_closed.is_valid():
		_on_closed.call()


func _step_dialogue() -> void:
	var cur := L10n.t(_lines[_line_idx]) if _line_idx < _lines.size() else ""
	if int(_char_count) < cur.length():
		_char_count = float(cur.length())
		queue_redraw()
		return
	_line_idx += 1
	if _line_idx >= _lines.size():
		visible = false
		get_tree().paused = false
		if _on_closed.is_valid():
			_on_closed.call()
	else:
		_char_count = 0.0
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.0, 0.45))

	var box_w := minf(352.0, vp.x - 16.0)
	var box := Rect2((vp.x - box_w) * 0.5, minf(vp.y - 118.0, 198.0), box_w, 108.0)
	draw_rect(box, S3)
	draw_rect(Rect2(box.position + Vector2(2, 2), box.size - Vector2(4, 4)), S1, false, 1.5)

	var font := PixelFontHelper.get_crisp_font()
	var blink := int(_age * 5.0) % 2 == 0

	# 標題列
	draw_rect(Rect2(box.position.x + 4.0, box.position.y + 4.0, box.size.x - 8.0, 18.0), S2)
	draw_string(font, Vector2(box.position.x + 10.0, box.position.y + 17.0), L10n.t(_title), HORIZONTAL_ALIGNMENT_LEFT, 260.0, 11, S0)
	draw_string(font, Vector2(box.end.x - 68.0, box.position.y + 17.0), "RADIO" if blink else ".....", HORIZONTAL_ALIGNMENT_RIGHT, 58.0, 11, S0)

	# 左側通訊波形框
	var port := Rect2(box.position.x + 10.0, box.position.y + 28.0, 44.0, 48.0)
	draw_rect(port, S3)
	draw_rect(port, S1, false, 1.0)
	for i in 6:
		var bx := port.position.x + 6.0 + float(i) * 6.0
		var bh := 6.0 + absf(sin(_age * 7.0 + float(i) * 1.1)) * 22.0
		draw_rect(Rect2(bx, port.get_center().y - bh * 0.5, 3.0, bh), S0 if i % 2 == 0 else S1)

	# 內文（支援英文單字斷行與最多 3 行顯示）
	var cur := L10n.t(_lines[_line_idx]) if _line_idx < _lines.size() else ""
	var shown: String = cur.substr(0, int(_char_count))
	var tx := box.position.x + 64.0
	var ty := box.position.y + 42.0
	var max_w := box.end.x - tx - 12.0
	var wrapped := _wrap_text(font, shown, max_w, 12)
	for li in mini(3, wrapped.size()):
		draw_string(font, Vector2(tx, ty + float(li) * 16.0), wrapped[li], HORIZONTAL_ALIGNMENT_LEFT, max_w, 12, S0)

	# 底部提示
	var hint := L10n.t("ui.radio.hint", {"idx": _line_idx + 1, "total": _lines.size()})
	draw_string(font, Vector2(box.position.x + 64.0, box.end.y - 8.0), hint, HORIZONTAL_ALIGNMENT_RIGHT, max_w, 10, S1 if blink else S0)


func _wrap_text(font: Font, text: String, max_w: float, font_size: int) -> PackedStringArray:
	var result: Array[String] = []
	var cur := ""
	var word := ""
	for i in text.length():
		var ch := text.substr(i, 1)
		if ch == "\n":
			cur += word
			word = ""
			result.append(cur)
			cur = ""
			continue
		var is_ascii := ch.unicode_at(0) < 128
		if is_ascii and ch != " ":
			word += ch
		else:
			if not word.is_empty():
				if font.get_string_size(cur + word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
					cur += word
				else:
					if not cur.is_empty():
						result.append(cur.strip_edges())
					cur = word
				word = ""
			if ch == " ":
				if not cur.is_empty() and font.get_string_size(cur + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
					cur += " "
				elif not cur.is_empty():
					result.append(cur.strip_edges())
					cur = ""
			else:
				if font.get_string_size(cur + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
					cur += ch
				else:
					result.append(cur)
					cur = ch
	if not word.is_empty():
		if font.get_string_size(cur + word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
			cur += word
		else:
			if not cur.is_empty():
				result.append(cur.strip_edges())
			cur = word
	if not cur.is_empty():
		result.append(cur.strip_edges())
	return PackedStringArray(result)
