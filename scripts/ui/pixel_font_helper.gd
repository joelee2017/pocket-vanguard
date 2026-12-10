class_name PixelFontHelper
extends RefCounted
## 為 384x320 低解析度畫面建立銳利的繁體中文字體（關閉抗鋸齒 + 開啟 Hinting 對齊像素格）。

static var _cached_font: SystemFont


static func get_crisp_font() -> Font:
	if _cached_font:
		return _cached_font
	var f := SystemFont.new()
	# 微軟正黑體筆畫均勻，搭配 12px/14px + HINTING_NORMAL + 無抗鋸齒，不缺筆畫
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
	for child in root.get_children():
		apply_to_tree(child)
