extends Node2D
## 巨型 BOSS 蓄力雷射光束：先顯示 0.85 秒亮白瞄準預警線，隨後射出持續 0.35 秒的粗能量光束。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var dir: Vector2 = Vector2.RIGHT
var beam_length: float = 340.0
var beam_width: float = 12.0
var warn_duration: float = 0.85
var fire_duration: float = 0.35
var player: Node2D

var _timer: float = 0.0
var _firing: bool = false
var _hit_done: bool = false


func _process(delta: float) -> void:
	_timer += delta
	if not _firing and _timer >= warn_duration:
		_firing = true
		_timer = 0.0
	if _firing:
		if not _hit_done and is_instance_valid(player):
			var to_p := player.global_position - global_position
			var proj := to_p.dot(dir)
			if proj >= 0.0 and proj <= beam_length:
				var perp_dist := absf(to_p.cross(dir))
				if perp_dist <= beam_width * 0.5 + 5.0 and player.has_method("take_damage"):
					player.take_damage(1)
					_hit_done = true
		if _timer >= fire_duration:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var end_p := dir * beam_length
	if not _firing:
		var blink := int(_timer * 16.0) % 2 == 0
		draw_line(Vector2.ZERO, end_p, S0 if blink else S1, 1.5)
		draw_circle(Vector2.ZERO, 5.0 + (_timer / warn_duration) * 5.0, S0 if blink else S1)
		return
	var fade := 1.0 - (_timer / maxf(0.05, fire_duration))
	var w := beam_width * (0.6 + 0.5 * fade)
	draw_line(Vector2.ZERO, end_p, S3, w + 4.0)
	draw_line(Vector2.ZERO, end_p, S0, w)
	draw_circle(Vector2.ZERO, w * 0.7, S0)
