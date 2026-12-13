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
