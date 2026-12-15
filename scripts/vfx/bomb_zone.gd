extends Node2D
## 地面預警轟炸區：先閃爍框線預警 1.0 秒，隨後引爆並對範圍內機甲造成 1 點傷害。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var warn_duration: float = 1.0
var zone_size: Vector2 = Vector2(52.0, 52.0)
var player: Node2D

var _timer: float = 0.0
var _detonated: bool = false


func _process(delta: float) -> void:
	_timer += delta
	if not _detonated and _timer >= warn_duration:
		_detonated = true
		var rect := Rect2(global_position - zone_size * 0.5, zone_size)
		if is_instance_valid(player) and rect.has_point(player.global_position) and player.has_method("take_damage"):
			player.take_damage(1)
	if _timer >= warn_duration + 0.22:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var half := zone_size * 0.5
	var rect := Rect2(-half, zone_size)
	if _detonated:
		draw_rect(rect, S0)
		draw_rect(rect, S3, false, 2.0)
		return
	var blink := int(_timer * 14.0) % 2 == 0
	var col := S0 if blink else S1
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(rect, col, false, 1.5)
	var ratio := clampf(_timer / maxf(0.1, warn_duration), 0.0, 1.0)
	var fill_w := zone_size.x * ratio
	draw_rect(Rect2(-half.x, half.y - 4.0, fill_w, 4.0), S0)
	draw_line(Vector2(-6, -6), Vector2(6, 6), col, 1.5)
	draw_line(Vector2(6, -6), Vector2(-6, 6), col, 1.5)
