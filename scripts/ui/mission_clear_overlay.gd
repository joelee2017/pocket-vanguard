extends Control
## 過關結算畫面（MISSION CLEAR）：顯示本關耗時、擊破數、受傷次數、評價 S/A/B 與下一戰區預告。

signal continue_requested

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var _panel: ColorRect
var _header_lbl: Label
var _stage_lbl: Label
var _stats_lbl: Label
var _grade_lbl: Label
var _next_lbl: Label
var _next_btn: Button
var _lock_timer: float = 0.0
var _cur_stage_name: String = ""
var _cur_next_name: String = ""
var _cur_time: float = 0.0
var _cur_kills: int = 0
var _cur_hits: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.78)
	add_child(dim)

	var panel := ColorRect.new()
	_panel = panel
	panel.size = Vector2(320.0, 244.0)
	panel.position = (get_viewport_rect().size - panel.size) * 0.5
	panel.color = S3
	add_child(panel)

	var frame := ColorRect.new()
	frame.position = Vector2(2.0, 2.0)
	frame.size = Vector2(316.0, 240.0)
	frame.color = S0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)

	var inner := ColorRect.new()
	inner.position = Vector2(4.0, 4.0)
	inner.size = Vector2(312.0, 236.0)
	inner.color = S3
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inner)

	var header := Label.new()
	_header_lbl = header
	header.position = Vector2(10.0, 14.0)
	header.size = Vector2(300.0, 24.0)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.text = "MISSION CLEAR"
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", S0)
	panel.add_child(header)

	_stage_lbl = Label.new()
	_stage_lbl.position = Vector2(10.0, 40.0)
	_stage_lbl.size = Vector2(300.0, 20.0)
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.clip_text = true
	_stage_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage_lbl.add_theme_font_size_override("font_size", 11)
	_stage_lbl.add_theme_color_override("font_color", S1)
	panel.add_child(_stage_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.position = Vector2(24.0, 68.0)
	_stats_lbl.size = Vector2(180.0, 74.0)
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", S0)
	panel.add_child(_stats_lbl)

	_grade_lbl = Label.new()
	_grade_lbl.position = Vector2(210.0, 68.0)
	_grade_lbl.size = Vector2(88.0, 74.0)
	_grade_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grade_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grade_lbl.add_theme_font_size_override("font_size", 28)
	_grade_lbl.add_theme_color_override("font_color", S0)
	panel.add_child(_grade_lbl)

	_next_lbl = Label.new()
	_next_lbl.position = Vector2(14.0, 152.0)
	_next_lbl.size = Vector2(292.0, 26.0)
	_next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_next_lbl.add_theme_font_size_override("font_size", 11)
	_next_lbl.add_theme_color_override("font_color", S1)
	panel.add_child(_next_lbl)

	_next_btn = Button.new()
	_next_btn.position = Vector2(56.0, 190.0)
	_next_btn.size = Vector2(208.0, 32.0)
	_next_btn.text = "> 前往下一戰區"
	_next_btn.add_theme_font_size_override("font_size", 12)
	_next_btn.pressed.connect(_confirm)
	panel.add_child(_next_btn)

	PixelFontHelper.apply_to_tree(self)
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void:
			if visible:
				_refresh()
		)


func open(stage_name: String, next_stage_name: String, st_time: float, kills: int, hits: int) -> void:
	var vp := get_viewport_rect().size
	size = vp
	if _panel:
		_panel.position = (vp - _panel.size) * 0.5
	_cur_stage_name = stage_name
	_cur_next_name = next_stage_name
	_cur_time = st_time
	_cur_kills = kills
	_cur_hits = hits
	_refresh()
	_lock_timer = 0.35
	visible = true
	get_tree().paused = true
	PixelFontHelper.animate_open(_panel)


func _refresh() -> void:
	if _header_lbl:
		_header_lbl.text = L10n.t("ui.clear.header")
	_stage_lbl.text = L10n.t(_cur_stage_name)
	var sec := maxi(0, int(_cur_time))
	var t_str := "%02d:%02d" % [int(sec / 60), sec % 60]
	_stats_lbl.text = L10n.t("ui.clear.stats", {"time": t_str, "kills": _cur_kills, "hits": _cur_hits})
	var grade := "S" if _cur_hits <= 1 else ("A" if _cur_hits <= 4 else "B")
	_grade_lbl.text = grade
	_next_lbl.text = L10n.t("ui.clear.next_stage", {"name": L10n.t(_cur_next_name)}) if not _cur_next_name.is_empty() else L10n.t("ui.clear.final_done")
	_next_btn.text = L10n.t("ui.clear.btn_next")
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx:
		if sfx.has_method("stop_bgm"):
			sfx.stop_bgm()
		if sfx.has_method("play"):
			sfx.play(&"mission_clear", 1.0, 200)


func _process(delta: float) -> void:
	if visible and _lock_timer > 0.0:
		_lock_timer = maxf(0.0, _lock_timer - delta)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _lock_timer > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_confirm()


func _confirm() -> void:
	if not visible or _lock_timer > 0.0:
		return
	visible = false
	get_tree().paused = false
	continue_requested.emit()
