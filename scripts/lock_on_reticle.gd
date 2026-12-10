extends Node2D
## 程式繪製 (_draw) 近/中/遠三段式鎖定準星（嚴格 4 色階灰階，交由 PaletteLayer 映射）

const S0 := Color(1.0, 1.0, 1.0)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var lock_on: Node
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not lock_on or not is_instance_valid(lock_on.current_target):
		return

	var target: Node2D = lock_on.current_target
	var pos := to_local(target.global_position)
	var locked: bool = lock_on.is_locked
	var tier: int = lock_on.current_tier

	# 依距離分層設定準星半徑：近緊湊、中標準、遠大框
	var base_r := 11.0 if tier == 0 else (14.0 if tier == 1 else 17.0)
	var pulse := 0.0 if locked else sin(_time * 8.0) * 1.5
	var r := base_r + pulse
	var arm := 4.0 if tier == 0 else (5.0 if tier == 1 else 6.0)
	var col := S3 if locked else S2

	# 四角括號（外框）
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := pos + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * arm, 0.0), col, 1.0)
			draw_line(corner, corner - Vector2(0.0, sy * arm), col, 1.0)

	# 距離分層差異標記
	if tier == 0:
		# 近距離警戒：額外畫斜向內夾角，強化高威脅感
		var d := r * 0.65
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var p := pos + Vector2(sx * d, sy * d)
				draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(2, 2)), S0 if locked else S3)
	elif tier == 2:
		# 遠距離狙擊：上下左右十字延長刻度
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(pos + dir * (r - 2.0), pos + dir * (r + 3.0), col, 1.0)

	# 死鎖狀態：中心高亮鎖點（S3 框 + S0 亮心）
	if locked:
		draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), S3)
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(2, 2)), S0)
