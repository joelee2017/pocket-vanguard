extends Control
## 戰役通關結算面板：顯示最終戰績，並可選擇進入 Loop 輪迴挑戰或返回標題。

signal loop_requested
signal return_to_title_requested

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var _loop_btn: Button
var _title_btn: Button
var _stats_lbl: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.82)
	add_child(dim)

	var panel := ColorRect.new()
	panel.position = Vector2(36, 40)
	panel.size = Vector2(312, 240)
	panel.color = S3
	add_child(panel)

	var frame := ColorRect.new()
	frame.position = Vector2(2, 2)
	frame.size = Vector2(308, 236)
	frame.color = S0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(frame)

	var inner := ColorRect.new()
	inner.position = Vector2(4, 4)
	inner.size = Vector2(304, 232)
	inner.color = S3
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inner)

	var title := Label.new()
	title.position = Vector2(10, 16)
	title.size = Vector2(292, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "戰役任務達成！"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", S0)
	panel.add_child(title)

	var sub := Label.new()
	sub.position = Vector2(10, 44)
	sub.size = Vector2(292, 22)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "軌道要塞核心已摧毀，全戰區解放"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", S1)
	panel.add_child(sub)

	_stats_lbl = Label.new()
	_stats_lbl.position = Vector2(20, 76)
	_stats_lbl.size = Vector2(272, 66)
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", S0)
	panel.add_child(_stats_lbl)

	_loop_btn = Button.new()
	_loop_btn.position = Vector2(46, 152)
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
	_title_btn.position = Vector2(46, 190)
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


func open() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game and game.has_method("commit_high_score"):
		game.commit_high_score()
	var sc: int = game.score if game else 0
	var lv: int = game.level if game else 1
	var t_str: String = game.format_time(game.elapsed_time) if (game and game.has_method("format_time")) else "00:00"
	_stats_lbl.text = "最終分數：%05d\n通關時間：%s\n機體等級：LV.%d" % [sc, t_str, lv]
	visible = true
	get_tree().paused = true
