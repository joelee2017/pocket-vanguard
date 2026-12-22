extends Control
## 戰役通關結算與製作名單（Credits）：顯示破台時間、各關評價、最快紀錄與 Loop 挑戰選項。

signal loop_requested
signal return_to_title_requested

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var _panel: ColorRect
var _title_lbl: Label
var _sub_lbl: Label
var _loop_btn: Button
var _title_btn: Button
var _stats_lbl: Label
var _credits_lbl: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.85)
	add_child(dim)

	var panel := ColorRect.new()
	_panel = panel
	panel.size = Vector2(328, 264)
	panel.position = (get_viewport_rect().size - panel.size) * 0.5
	panel.color = S3
	add_child(panel)

	var frame := ColorRect.new()
	frame.position = Vector2(2, 2)
	frame.size = Vector2(324, 260)
	frame.color = S0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)

	var inner := ColorRect.new()
	inner.position = Vector2(4, 4)
	inner.size = Vector2(320, 256)
	inner.color = S3
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inner)

	var title := Label.new()
	_title_lbl = title
	title.position = Vector2(10, 12)
	title.size = Vector2(308, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "作戰任務達成！ // VICTORY"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", S0)
	panel.add_child(title)

	var sub := Label.new()
	_sub_lbl = sub
	sub.position = Vector2(10, 38)
	sub.size = Vector2(308, 20)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "魔機神・獄翼已擊破，全戰區解放！"
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", S1)
	panel.add_child(sub)

	_stats_lbl = Label.new()
	_stats_lbl.position = Vector2(16, 62)
	_stats_lbl.size = Vector2(296, 86)
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.add_theme_color_override("font_color", S0)
	panel.add_child(_stats_lbl)

	_credits_lbl = Label.new()
	_credits_lbl.position = Vector2(14, 150)
	_credits_lbl.size = Vector2(300, 30)
	_credits_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_credits_lbl.text = "CREDITS: JOELEE2017 & ANTIGRAVITY\nFONT: CUBIC 11 (OFL-1.1) | GODOT 4.8"
	_credits_lbl.add_theme_font_size_override("font_size", 10)
	_credits_lbl.add_theme_color_override("font_color", S1)
	panel.add_child(_credits_lbl)

	_loop_btn = Button.new()
	_loop_btn.position = Vector2(54, 186)
	_loop_btn.size = Vector2(220, 30)
	_loop_btn.text = "進入 Loop 輪迴無盡挑戰"
	_loop_btn.add_theme_font_size_override("font_size", 12)
	_loop_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		loop_requested.emit()
	)
	panel.add_child(_loop_btn)

	_title_btn = Button.new()
	_title_btn.position = Vector2(54, 222)
	_title_btn.size = Vector2(220, 28)
	_title_btn.text = "返回標題畫面"
	_title_btn.add_theme_font_size_override("font_size", 12)
	_title_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		return_to_title_requested.emit()
	)
	panel.add_child(_title_btn)

	PixelFontHelper.apply_to_tree(self)
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void:
			if visible:
				_refresh()
		)


func open() -> void:
	var vp := get_viewport_rect().size
	size = vp
	if _panel:
		_panel.position = (vp - _panel.size) * 0.5
	var game := get_tree().get_first_node_in_group("game_state")
	if game and game.has_method("commit_campaign_clear"):
		game.commit_campaign_clear()
	elif game and game.has_method("commit_high_score"):
		game.commit_high_score()
	_refresh()
	visible = true
	get_tree().paused = true
	PixelFontHelper.animate_open(_panel)
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx:
		if sfx.has_method("stop_bgm"):
			sfx.stop_bgm()
		if sfx.has_method("play"):
			sfx.play(&"victory", 1.0, 200)


func _refresh() -> void:
	if _title_lbl:
		_title_lbl.text = L10n.t("ui.victory.header")
	if _sub_lbl:
		_sub_lbl.text = L10n.t("ui.victory.sub")
	if _loop_btn:
		_loop_btn.text = L10n.t("ui.victory.btn_loop")
	if _title_btn:
		_title_btn.text = L10n.t("ui.victory.btn_title")
	var game := get_tree().get_first_node_in_group("game_state")
	var sc: int = game.score if game else 0
	var lv: int = game.level if game else 1
	var t_str: String = game.format_time(game.elapsed_time) if (game and game.has_method("format_time")) else "00:00"
	var best_c: String = game.format_time(game.best_clear_time) if (game and "best_clear_time" in game and game.best_clear_time > 0.0) else t_str
	var tag := L10n.t("ui.victory.new_record") if (game and "is_new_best_clear" in game and game.is_new_best_clear) else ""
	var grades_line := ""
	var grade_src: Dictionary = {}
	if game and "run_stage_grades" in game and not game.run_stage_grades.is_empty():
		grade_src = game.run_stage_grades
	elif game and "stage_grades" in game:
		grade_src = game.stage_grades
	if not grade_src.is_empty():
		for i in range(1, 5):
			var g: String = str(grade_src.get(i, "-"))
			grades_line += "S%d:%s  " % [i, g]
	_stats_lbl.text = L10n.t("ui.victory.stats", {"score": "%05d" % sc, "lv": lv, "time": t_str, "tag": tag, "best": best_c, "grades": grades_line.strip_edges()})
