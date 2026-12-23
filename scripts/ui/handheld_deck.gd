extends Control
## 直式手機螢幕專用：在 y >= 320 下方區域繪製 Game Boy 掌機外殼面板，讓虛擬按鍵不遮擋戰場。

const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var vp := get_viewport_rect().size
	var show_deck := vp.y > 340.0
	if visible != show_deck:
		visible = show_deck
	if visible:
		queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= 340.0:
		return
	var deck_rect := Rect2(0.0, 320.0, vp.x, vp.y - 320.0)
	draw_rect(deck_rect, S3)
	# 螢幕下緣雙層掌機邊框
	draw_line(Vector2(0.0, 320.0), Vector2(vp.x, 320.0), S1, 2.0)
	draw_line(Vector2(0.0, 323.0), Vector2(vp.x, 323.0), S2, 1.0)
	# 掌機面板外框從 y=320 一路填滿至底部，搭配格線與音響孔裝飾消除空白感
	var inner := Rect2(8.0, 330.0, vp.x - 16.0, vp.y - 340.0)
	var grid_col := Color(0.12, 0.12, 0.12)
	var gx := 24.0
	while gx < vp.x - 16.0:
		draw_line(Vector2(gx, 332.0), Vector2(gx, vp.y - 12.0), grid_col, 1.0)
		gx += 24.0
	var gy := 354.0
	while gy < vp.y - 16.0:
		draw_line(Vector2(10.0, gy), Vector2(vp.x - 10.0, gy), grid_col, 1.0)
		gy += 24.0
	draw_rect(inner, S2, false, 1.0)
	# 上緣戰術通風孔／喇叭格柵裝飾
	for i in 5:
		var sx := vp.x * 0.5 - 22.0 + float(i) * 10.0
		draw_rect(Rect2(sx, 338.0, 6.0, 3.0), S2)
	# 四角鉚釘
	for corner in [Vector2(13, 335), Vector2(vp.x - 16, 335), Vector2(13, vp.y - 16), Vector2(vp.x - 16, vp.y - 16)]:
		draw_rect(Rect2(corner, Vector2(3, 3)), S2)
	var font := PixelFontHelper.get_crisp_font()
	draw_string(font, Vector2(12.0, vp.y - 16.0), "POCKET VANGUARD // TACTICAL DECK", HORIZONTAL_ALIGNMENT_CENTER, vp.x - 24.0, 10, S2)
