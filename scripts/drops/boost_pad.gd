extends Node2D
## 高空強襲甲板「氣流彈射加速帶 (^^)」：機甲踏入後獲得 1.25 秒高速推進加速。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node2D
var pad_size: Vector2 = Vector2(44.0, 32.0)
var _age: float = 0.0
var _cooldown: float = 0.0


func _ready() -> void:
	add_to_group("boost_pads")


func _process(delta: float) -> void:
	_age += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _cooldown <= 0.0 and is_instance_valid(player):
		var rect := Rect2(global_position - pad_size * 0.5, pad_size)
		if rect.has_point(player.global_position) and player.has_method("trigger_boost"):
			player.trigger_boost(1.25)
			_cooldown = 1.6
	queue_redraw()


func _draw() -> void:
	var half := pad_size * 0.5
	draw_rect(Rect2(-half, pad_size), S3)
	draw_rect(Rect2(-half, pad_size), S1 if _cooldown <= 0.0 else S2, false, 1.5)
	var step := int(_age * 8.0) % 3
	for i in 3:
		var y := half.y - 6.0 - float(i) * 9.0
		var col := S0 if (i == step and _cooldown <= 0.0) else S1
		draw_line(Vector2(-12, y + 4), Vector2(0, y - 3), col, 2.0)
		draw_line(Vector2(0, y - 3), Vector2(12, y + 4), col, 2.0)
