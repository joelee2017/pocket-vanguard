extends Node
## 肩部追蹤飛彈莢艙（MissilePod）
## 初期刻意調弱為 2 枚 / 5.0 秒裝填，留給 Roguelite 升級成長空間（POD SALVO +2 / AUTO-LOADER）。

signal reload_progress(ratio: float)

const MISSILE_SCENE: PackedScene = preload("res://scenes/projectiles/homing_missile.tscn")

## 基礎齊射數量（未解鎖前為 0；首次取得飛彈強化解鎖為 2 枚）
@export var salvo_count: int = 0
## 是否已解鎖飛彈莢艙
@export var unlocked: bool = false
## 基礎裝填冷卻（初期 5.0 秒，升級可縮短至最低 1.25 秒 = 75 幀）
## 基礎裝填冷卻（初期 5.5 秒，升級可縮短至最低 1.25 秒 = 75 幀）
@export var reload_time: float = 5.5
@export var min_reload_time: float = 1.25
@export var missile_damage: int = 1
@export var explosion_radius: float = 12.0
@export var turn_rate_per_frame: float = 0.045
@export var launch_offset: Vector2 = Vector2(-6.0, -14.0)

var player: Node2D
var projectile_container: Node2D
var vfx_container: Node2D
var battlefield: Rect2 = Rect2(0, 24, 384, 296)

var _timer: float = 0.0


func _ready() -> void:
	_timer = reload_time * 0.6
	reload_progress.emit(-1.0 if not unlocked else 0.0)


func unlock_or_add_salvo(add_count: int = 2) -> void:
	if not unlocked:
		unlocked = true
		salvo_count = 1  # 1 級僅發射 1 枚試作飛彈
		_timer = reload_time * 0.75
	else:
		salvo_count += add_count
		turn_rate_per_frame = minf(0.12, turn_rate_per_frame + 0.02)


func _physics_process(delta: float) -> void:
	if not unlocked or salvo_count <= 0:
		reload_progress.emit(-1.0)
		return
	if not is_instance_valid(player) or not projectile_container:
		return

	_timer += delta
	var ratio := clampf(_timer / reload_time, 0.0, 1.0)
	reload_progress.emit(ratio)

	if _timer < reload_time:
		return

	var targets := _collect_sorted_targets()
	if targets.is_empty():
		# 場上沒有敵人時保持待發狀態（Q7）
		_timer = reload_time
		return

	_fire_salvo(targets)
	_timer = 0.0
	reload_progress.emit(0.0)


func _collect_sorted_targets() -> Array[Node2D]:
	var list: Array[Node2D] = []
	var origin := player.global_position
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		if battlefield.has_point(e.global_position):
			list.append(e)
	list.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
	)
	return list


func _fire_salvo(targets: Array[Node2D]) -> void:
	var facing: int = player.facing if "facing" in player else 1
	var origin := player.global_position + Vector2(launch_offset.x * facing, launch_offset.y)

	for i in salvo_count:
		var m := MISSILE_SCENE.instantiate() as Area2D
		m.damage = missile_damage
		m.explosion_radius = explosion_radius
		m.turn_rate_per_frame = turn_rate_per_frame
		m.global_position = origin

		# 上方扇形彈出（-135° 到 -45° 之間均勻分布）
		var t_norm := 0.5 if salvo_count <= 1 else float(i) / float(salvo_count - 1)
		var fan_angle := lerpf(-PI * 0.78, -PI * 0.22, t_norm)
		var assigned := targets[i % targets.size()]
		m.setup(Vector2.from_angle(fan_angle), assigned, vfx_container)
		projectile_container.add_child(m)
