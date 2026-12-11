extends Node2D
## 槍口星芒火光（Muzzle Flash）：持續 3 幀的十字星芒像素閃光

const S0 := Color(1.0, 1.0, 1.0)
const S3 := Color(0.0, 0.0, 0.0)

var duration: float = 0.05  ## 3 幀 @60FPS
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / duration
	var len_x := lerpf(6.0, 3.0, t)
	var len_y := lerpf(5.0, 2.0, t)
	draw_line(Vector2(-len_x, 0), Vector2(len_x, 0), S3, 3.0)
	draw_line(Vector2(0, -len_y), Vector2(0, len_y), S3, 3.0)
	draw_line(Vector2(-len_x, 0), Vector2(len_x, 0), S0, 1.2)
	draw_line(Vector2(0, -len_y), Vector2(0, len_y), S0, 1.2)
	draw_circle(Vector2.ZERO, 2.0 * (1.0 - t * 0.5), S0)
