extends Node2D
## 受擊火花（Hit Spark）：命中點生成 6 幀擴散十字白光（嚴格 4 色階）

const S0 := Color(1.0, 1.0, 1.0)
const S3 := Color(0.0, 0.0, 0.0)

var duration: float = 0.10  ## 6 幀 @60FPS
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / duration
	var arm := lerpf(3.0, 7.0, t)
	var gap := lerpf(0.0, 2.5, t)
	# 外框 + 擴散十字白光
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var p0: Vector2 = dir * gap
		var p1: Vector2 = dir * arm
		draw_line(p0, p1, S3, 3.0)
		draw_line(p0, p1, S0, 1.2)
	if t < 0.5:
		draw_rect(Rect2(-1.5, -1.5, 3.0, 3.0), S0)
	# 四角斜向小火花
	var diag := lerpf(2.0, 5.5, t)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			draw_rect(Rect2(Vector2(sx * diag, sy * diag) - Vector2(0.5, 0.5), Vector2(1.5, 1.5)), S0)
