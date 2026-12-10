extends Node2D
## 4 色階像素三階段煙霧粒子：亮白初噴 (S0) -> 深框亮芯煙圈 (S3+S1) -> 暗煙消散 (S2)

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var velocity: Vector2 = Vector2.ZERO
var lifetime: float = 0.28
var max_radius: float = 3.5
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	global_position += velocity * delta
	queue_redraw()


func _draw() -> void:
	var t := _age / lifetime
	if t < 0.25:
		draw_rect(Rect2(-1, -1, 2, 2), S0)
	elif t < 0.72:
		var r := max_radius * (0.65 + 0.35 * ((t - 0.25) / 0.47))
		draw_circle(Vector2.ZERO, r, S3)
		draw_circle(Vector2.ZERO, maxf(1.0, r - 1.0), S1)
	else:
		draw_rect(Rect2(-1, -1, 2, 2), S2)
