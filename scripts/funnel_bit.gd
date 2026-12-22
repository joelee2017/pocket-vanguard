extends Node2D
## 特殊背包武裝：浮遊光束子機（Funnel Bit），繞主角旋轉並自動射擊最近敵人。

const PEA_BULLET_SCENE: PackedScene = preload("res://scenes/projectiles/pea_bullet.tscn")

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node2D
var projectile_container: Node2D
var vfx_container: Node2D
var bit_count: int = 0
var damage: int = 3
var shots_per_fire: int = 1
var fire_interval: float = 2.0
var orbit_radius: float = 24.0

var _angle: float = 0.0
var _timer: float = 0.0
var _burst_left: int = 0
var _burst_timer: float = 0.0


func _physics_process(delta: float) -> void:
	if bit_count <= 0 or not is_instance_valid(player):
		visible = false
		return
	visible = true
	global_position = player.global_position
	_angle = wrapf(_angle + delta * 2.6, 0.0, TAU)
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_fire_all()
			_burst_left -= 1
			if _burst_left > 0:
				_burst_timer = 0.14
			else:
				_timer = fire_interval
	else:
		_timer -= delta
		if _timer <= 0.0:
			_fire_all()
			if shots_per_fire > 1:
				_burst_left = shots_per_fire - 1
				_burst_timer = 0.14
			else:
				_timer = fire_interval
	queue_redraw()


func _fire_all() -> void:
	if not projectile_container:
		return
	var target := _find_nearest_enemy()
	if not is_instance_valid(target):
		return
	for i in bit_count:
		var a := _angle + (TAU / float(bit_count)) * float(i)
		var origin := global_position + Vector2.from_angle(a) * orbit_radius
		var dir := (target.global_position - origin).normalized()
		var b := PEA_BULLET_SCENE.instantiate() as Area2D
		b.direction = dir
		b.speed = 320.0
		b.damage = damage
		b.vfx_container = vfx_container
		b.global_position = origin
		projectile_container.add_child(b)


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		var d := global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _draw() -> void:
	for i in bit_count:
		var a := _angle + (TAU / float(bit_count)) * float(i)
		var p := Vector2.from_angle(a) * orbit_radius
		draw_circle(p, 3.5, S3)
		draw_circle(p, 2.0, S0)
		draw_rect(Rect2(p - Vector2(0.5, 0.5), Vector2(1, 1)), S1)
