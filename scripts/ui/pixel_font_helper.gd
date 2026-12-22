class_name PixelFontHelper
extends RefCounted
## 為 384x320 低解析度畫面建立銳利的繁體中文字體（關閉抗鋸齒 + 開啟 Hinting 對齊像素格）。

static var _cached_font: Font


static func get_crisp_font() -> Font:
	if _cached_font:
		return _cached_font
	var base := load("res://art/fonts/Cubic_11.ttf") as Font
	if base:
		if base is FontFile:
			var ff := base as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			ff.hinting = TextServer.HINTING_NORMAL
		_cached_font = base
		return _cached_font
	var f := SystemFont.new()
	# 備援系統字型（桌面環境）
	f.font_names = PackedStringArray(["Microsoft JhengHei", "Noto Sans CJK TC", "PingFang TC", "sans-serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.hinting = TextServer.HINTING_NORMAL
	_cached_font = f
	return _cached_font


static func apply_to_tree(root: Node) -> void:
	var font := get_crisp_font()
	if root is Control:
		(root as Control).add_theme_font_override("font", font)
	if root is Button:
		style_button(root as Button)
	for child in root.get_children():
		apply_to_tree(child)


static func style_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.0, 0.0, 0.0)
	normal.border_color = Color(0.66, 0.66, 0.66)
	normal.set_border_width_all(2)

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.33, 0.33, 0.33)
	hover.border_color = Color(1.0, 1.0, 1.0)
	hover.set_border_width_all(2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", Color(0.66, 0.66, 0.66))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))

	if not btn.has_meta("ui_juice_bound"):
		btn.set_meta("ui_juice_bound", true)
		btn.mouse_entered.connect(func() -> void:
			var sfx := btn.get_tree().get_first_node_in_group("sfx_player") if btn.is_inside_tree() else null
			if sfx and sfx.has_method("play"):
				sfx.play(&"ui_move", -4.0, 45)
		)
		btn.button_down.connect(func() -> void:
			btn.position.y += 1.0
		)
		btn.button_up.connect(func() -> void:
			btn.position.y -= 1.0
		)
		btn.pressed.connect(func() -> void:
			var sfx := btn.get_tree().get_first_node_in_group("sfx_player") if btn.is_inside_tree() else null
			if sfx and sfx.has_method("play"):
				sfx.play(&"ui_confirm", -2.0, 60)
		)


static func animate_open(panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	var target_y := panel.position.y
	panel.position.y = target_y + 4.0
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(panel, "position:y", target_y, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.14)
