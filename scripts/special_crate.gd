extends Node2D
## Boss 死亡掉落的特殊武裝空投箱：閃爍星形方箱，靠近機甲即開啟特殊武裝／能力三選一！

signal collected

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node2D
var _age: float = 0.0
var _collected: bool = false
var _magnetized: bool = false


func magnetize() -> void:
	_magnetized = true


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if is_instance_valid(player):
		var pickup_r: float = (player.pickup_radius if "pickup_radius" in player else 34.0) + 12.0
		var to_p := player.global_position - global_position
		var dist := to_p.length()
		if dist <= 12.0:
			_collected = true
			collected.emit()
			queue_free()
			return
		elif _magnetized:
			global_position += (to_p / dist) * 240.0 * delta
		elif dist <= pickup_r:
			global_position += (to_p / dist) * 160.0 * delta
	queue_redraw()


func _draw() -> void:
	var pulse := int(_age * 6.0) % 2 == 0
	var bg := S0 if pulse else S1
	var fg := S3
	draw_rect(Rect2(-6, -6, 12, 12), S3)
	draw_rect(Rect2(-5, -5, 10, 10), bg)
	# 中央星芒圖示
	draw_line(Vector2(-3, 0), Vector2(3, 0), fg, 1.5)
	draw_line(Vector2(0, -3), Vector2(0, 3), fg, 1.5)
	draw_rect(Rect2(-1, -1, 2, 2), S3)
