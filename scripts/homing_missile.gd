extends Area2D
## 肩部追蹤飛彈：上方扇形爬升 7~13 幀 (Warmup)，隨後以 186 px/s 追蹤目標；命中造成 14px 小範圍爆破傷害。

const SMOKE_SCRIPT := preload("res://scripts/vfx/smoke_puff.gd")
const RING_SCRIPT := preload("res://scripts/vfx/explosion_ring.gd")

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

@export var speed: float = 172.0
@export var warmup_speed: float = 90.0
@export var turn_rate_per_frame: float = 0.045  ## 初期弱追蹤 (rad/frame)，升級後提升
@export var max_lifetime: float = 2.2  ## 超過壽命自毀，避免弱追蹤時無限繞圈必中
@export var damage: int = 1
@export var explosion_radius: float = 12.0

var target: Variant = null
var vfx_container: Node2D
var bounds: Rect2 = Rect2(-64, -64, 1280, 1024)

var _direction: Vector2 = Vector2.UP
var _warmup_frames: int = 10
var _smoke_tick: int = 0
var _age: float = 0.0
var _exploded: bool = false


func setup(launch_dir: Vector2, assigned_target, vfx_parent: Node2D) -> void:
	_direction = launch_dir.normalized()
	target = assigned_target
	vfx_container = vfx_parent
	_warmup_frames = randi_range(7, 13)


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if _exploded:
		return

	_age += delta
	if _age >= max_lifetime:
		_explode()
		return

	if _warmup_frames > 0:
		_warmup_frames -= 1
		global_position += _direction * warmup_speed * delta
	else:
		_steer_toward_target()
		global_position += _direction * speed * delta

	_smoke_tick += 1
	if _smoke_tick % 2 == 0:
		_spawn_smoke()

	queue_redraw()

	if not bounds.has_point(global_position):
		queue_free()


func _steer_toward_target() -> void:
	if not _is_valid_target(target):
		target = _find_nearest_enemy()
	if not is_instance_valid(target):
		return

	var target_node := target as Node2D
	if not target_node:
		return
	var desired: float = (target_node.global_position - global_position).angle()
	var current := _direction.angle()
	var diff := wrapf(desired - current, -PI, PI)
	var step := clampf(diff, -turn_rate_per_frame, turn_rate_per_frame)
	_direction = Vector2.from_angle(current + step)


func _is_valid_target(node) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	return not node.has_method("is_alive") or node.is_alive()


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if not _is_valid_target(e):
			continue
		var d := global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _draw() -> void:
	# 依速度向量角每 45° 對齊繪製 5x5 尖頭飛彈
	var snapped_angle := roundf(_direction.angle() / (PI * 0.25)) * (PI * 0.25)
	draw_set_transform(Vector2.ZERO, snapped_angle, Vector2.ONE)
	var tip := Vector2(3.0, 0.0)
	var tail_top := Vector2(-2.5, -2.0)
	var tail_bot := Vector2(-2.5, 2.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(1, 0), tail_top + Vector2(-1, -1), tail_bot + Vector2(-1, 1)]), S3)
	draw_colored_polygon(PackedVector2Array([tip, tail_top, tail_bot]), S0)
	draw_rect(Rect2(-2.5, -0.5, 2.0, 1.0), S1)


func _spawn_smoke() -> void:
	if not vfx_container:
		return
	var puff := Node2D.new()
	puff.set_script(SMOKE_SCRIPT)
	puff.global_position = global_position - _direction * 3.0
	puff.velocity = -_direction * 14.0 + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	vfx_container.add_child(puff)


func _on_area_entered(area: Area2D) -> void:
	_explode(area.get_parent())


func _explode(direct_hit: Node = null) -> void:
	if _exploded:
		return
	_exploded = true

	if is_instance_valid(direct_hit) and _is_valid_target(direct_hit) and direct_hit.has_method("take_damage"):
		direct_hit.take_damage(damage)

	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == direct_hit or not _is_valid_target(e):
			continue
		var body_r: float = e.data.hurtbox_radius if ("data" in e and e.data and "hurtbox_radius" in e.data) else 0.0
		var eff_r := explosion_radius + body_r
		if e.global_position.distance_squared_to(global_position) <= eff_r * eff_r:
			if e.has_method("take_damage"):
				e.take_damage(damage)

	if vfx_container:
		var ring := Node2D.new()
		ring.set_script(RING_SCRIPT)
		ring.radius = explosion_radius
		ring.global_position = global_position
		vfx_container.add_child(ring)

	queue_free()
