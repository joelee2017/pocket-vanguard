extends Node2D
## 特殊能力：電磁脈衝護盾（EMP Pulse），週期釋放脈衝環清除敵彈並震傷近身敵兵。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node2D
var level: int = 0
var cooldown: float = 5.2
var radius: float = 88.0
var damage: int = 4

var _timer: float = 0.0
var _pulse_age: float = -1.0


func activate_or_upgrade() -> void:
	level += 1
	if level == 1:
		_timer = 0.6  # 取得後立刻放一次示範
	else:
		cooldown = maxf(2.5, cooldown * 0.8)
		radius += 14.0
		damage += 1


func _physics_process(delta: float) -> void:
	if level <= 0 or not is_instance_valid(player):
		visible = false
		return
	visible = true
	global_position = player.global_position

	if _pulse_age >= 0.0:
		_pulse_age += delta
		if _pulse_age >= 0.32:
			_pulse_age = -1.0
		queue_redraw()

	_timer -= delta
	if _timer <= 0.0:
		_trigger_emp()
		_timer = cooldown


func _trigger_emp() -> void:
	_pulse_age = 0.0
	var r_sq := radius * radius
	# 1. 清除範圍內敵方砲彈 (Layer 4 = bit 8)
	for n in get_tree().root.find_children("*", "Area2D", true, false):
		var a := n as Area2D
		if (a.collision_layer & 8) != 0 and a.global_position.distance_squared_to(global_position) <= r_sq:
			a.queue_free()
	# 2. 震傷範圍內敵兵
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			if e.global_position.distance_squared_to(global_position) <= r_sq and e.has_method("take_damage"):
				e.take_damage(damage)
	queue_redraw()


func _draw() -> void:
	if _pulse_age < 0.0:
		return
	var t := _pulse_age / 0.32
	var r := lerpf(10.0, radius, t)
	draw_arc(Vector2.ZERO, r + 1.5, 0.0, TAU, 32, S3, 2.5)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, S0 if t < 0.6 else S1, 1.5)
