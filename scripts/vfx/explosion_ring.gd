extends Node2D
## 飛彈命中範圍爆破閃光（4 色階像素閃圈）

const S0 := Color(1.0, 1.0, 1.0)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var radius: float = 14.0
var duration: float = 0.18
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / duration
	var r := radius * (0.45 + 0.55 * t)
	if t < 0.45:
		draw_circle(Vector2.ZERO, r, S3)
		draw_circle(Vector2.ZERO, maxf(1.5, r - 1.5), S0)
	else:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, S2, 1.5)
		draw_arc(Vector2.ZERO, r * 0.6, 0.0, TAU, 12, S3, 1.0)
