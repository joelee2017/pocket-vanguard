class_name PixelFontHelper
extends RefCounted
## 為 384x320 低解析度畫面建立「關閉抗鋸齒」的銳利繁體中文字體，避免半透明邊緣被 4 色階 Shader 吃掉。

static var _cached_font: SystemFont


static func get_crisp_font() -> Font:
	if _cached_font:
		return _cached_font
	var f := SystemFont.new()
	# 優先使用點陣/等寬清晰字體，Web 環境則自動 fallback 到系統 sans-serif
	f.font_names = PackedStringArray(["MingLiU", "PMingLiU", "Microsoft JhengHei", "Noto Sans CJK TC", "sans-serif"])
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.hinting = TextServer.HINTING_NONE
	_cached_font = f
	return _cached_font


static func apply_to_tree(root: Node) -> void:
	var font := get_crisp_font()
	if root is Control:
		(root as Control).add_theme_font_override("font", font)
	for child in root.get_children():
		apply_to_tree(child)
