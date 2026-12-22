extends Node2D
## 戰役關卡撤離傳送點：擊破本區 Boss 並領取特殊空投箱後開啟，玩家走入停留 1 秒即可前往下一戰區。

signal exited

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var radius: float = 36.0
var enter_duration: float = 1.0
var progress: float = 0.0
var player: Node2D
var label_text: String = "ui.exit.next"

var _age: float = 0.0
var _inside: bool = false
var _triggered: bool = false


func _ready() -> void:
	add_to_group("stage_exits")


func _process(delta: float) -> void:
	if _triggered:
		return
	_age += delta
	if is_instance_valid(player):
		_inside = global_position.distance_to(player.global_position) <= radius
		if _inside:
			progress += delta
			if progress >= enter_duration:
				_triggered = true
				remove_from_group("stage_exits")
				exited.emit()
				queue_free()
				return
		else:
			progress = maxf(0.0, progress - delta * 0.5)
	else:
		_inside = false
	queue_redraw()


func _draw() -> void:
	var blink := int(_age * 6.0) % 2 == 0
	var outer_col := S0 if (_inside or blink) else S1
	draw_circle(Vector2.ZERO, radius, Color(0.0, 0.0, 0.0, 0.35))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, outer_col, 2.0)
	draw_arc(Vector2.ZERO, radius * 0.65, _age * 2.5, _age * 2.5 + PI * 1.4, 20, S0 if _inside else S1, 1.5)

	if progress > 0.01:
		var ratio := clampf(progress / enter_duration, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius - 4.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, S0, 3.5)

	# 中央傳送箭頭圖示 (>>)
	for ox in [-5.0, 3.0]:
		draw_line(Vector2(ox - 3.0, -5.0), Vector2(ox + 2.0, 0.0), S0, 2.0)
		draw_line(Vector2(ox + 2.0, 0.0), Vector2(ox - 3.0, 5.0), S0, 2.0)

	var font := PixelFontHelper.get_crisp_font()
	var msg := L10n.t("ui.exit.warping", {"pct": int((progress / enter_duration) * 100.0)}) if _inside else L10n.t(label_text)
	draw_string(font, Vector2(-70, -radius - 6.0), msg, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, S0)
