extends Control
## 直式手機螢幕專用：在 y >= 320 下方區域繪製 Game Boy 掌機外殼面板，讓虛擬按鍵不遮擋戰場。

const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _process(_delta: float) -> void:
	var show_deck := size.y > 340.0
	if visible != show_deck:
		visible = show_deck
	if visible:
		queue_redraw()


func _draw() -> void:
	if size.y <= 340.0:
		return
	var deck_rect := Rect2(0.0, 320.0, size.x, size.y - 320.0)
	draw_rect(deck_rect, S3)
	# 螢幕下緣雙層掌機邊框
	draw_line(Vector2(0.0, 320.0), Vector2(size.x, 320.0), S1, 2.0)
	draw_line(Vector2(0.0, 323.0), Vector2(size.x, 323.0), S2, 1.0)
	# 掌機面板外框裝飾
	var inner := Rect2(8.0, 330.0, size.x - 16.0, size.y - 340.0)
	draw_rect(inner, S2, false, 1.0)
	var font := PixelFontHelper.get_crisp_font()
	draw_string(font, Vector2(12.0, size.y - 16.0), "POCKET VANGUARD // TACTICAL DECK", HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 10, S2)
