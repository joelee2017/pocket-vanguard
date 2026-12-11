extends Node
## 波次敵兵生成導演（WaveDirector）
## 每波 30 秒；第 1~2 波出偵察機、第 3 波加入機兵、第 5 波加入重裝履帶戰車。

signal boss_spawned(boss: Node2D)

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const DATA_SCOUT: EnemyData = preload("res://data/enemies/scout.tres")
const DATA_TROOPER: EnemyData = preload("res://data/enemies/trooper.tres")
const DATA_TANK: EnemyData = preload("res://data/enemies/tank.tres")
const DATA_BOSS_VANGUARD: EnemyData = preload("res://data/enemies/boss_vanguard.tres")
const DATA_BOSS_CRIMSON: EnemyData = preload("res://data/enemies/boss_crimson.tres")
const DATA_BOSS_FORTRESS: EnemyData = preload("res://data/enemies/boss_fortress.tres")

@export var wave_duration: float = 30.0
@export var base_spawn_interval: float = 0.95
@export var min_spawn_interval: float = 0.35
@export var spawn_margin: float = 14.0

var player: Node2D
var enemies_container: Node2D
var projectile_container: Node2D
var battlefield: Rect2 = Rect2(0, 0, 1152, 896)
var view_rect: Rect2 = Rect2(0, 0, 384, 296)
var obstacle_rects: Array[Rect2] = []
var active: bool = true

var _wave: int = 1
var _wave_timer: float = 0.0
var _spawn_timer: float = 0.6
var _rush_done: bool = false
var _current_boss: Node2D = null


func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(player) or not enemies_container:
		return

	_wave_timer += delta
	if _wave >= 2 and not _rush_done and _wave_timer >= wave_duration * 0.5:
		_rush_done = true
		_spawn_scout_squad(5)

	if _wave_timer >= wave_duration:
		_wave_timer -= wave_duration
		_wave += 1
		_rush_done = false
		var game := get_tree().get_first_node_in_group("game_state")
		if game:
			game.set_wave(_wave)
		# 第 3 波先鋒、第 6 波紅肩、第 9 波要塞；第 12 波起進入 Loop 強化輪迴（第 18 波起加派先鋒護衛）
		if _wave % 3 == 0 and not is_instance_valid(_current_boss):
			var loop_lv := int((_wave - 3) / 9)
			var boss_data := _pick_boss_for_wave(_wave)
			var boss := spawn_enemy(boss_data, Vector2.INF, loop_lv)
			if boss.has_signal("summon_requested"):
				boss.summon_requested.connect(func(pos: Vector2) -> void:
					spawn_enemy(DATA_TROOPER if loop_lv >= 1 else DATA_SCOUT, pos)
				)
			_current_boss = boss
			boss_spawned.emit(boss)
			if loop_lv >= 2:
				spawn_enemy(DATA_BOSS_VANGUARD, Vector2.INF, loop_lv - 1)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		spawn_enemy(_pick_enemy_data())
		_spawn_timer = maxf(min_spawn_interval, base_spawn_interval - float(_wave - 1) * 0.12)


func get_time_to_next_wave() -> float:
	return maxf(0.0, wave_duration - _wave_timer)


func is_next_wave_boss() -> bool:
	return ((_wave + 1) % 3 == 0)


func spawn_enemy(enemy_data: EnemyData, pos: Vector2 = Vector2.INF, loop_lv: int = 0) -> Node2D:
	var e := ENEMY_SCENE.instantiate()
	e.player = player
	e.projectile_container = projectile_container
	e.obstacle_rects = obstacle_rects
	e.global_position = _random_edge_pos() if pos == Vector2.INF else pos
	enemies_container.add_child(e)
	e.apply_data(enemy_data, _wave, loop_lv)
	return e


func _pick_boss_for_wave(w: int) -> EnemyData:
	var slot := ((w / 3) - 1) % 3
	match slot:
		0: return DATA_BOSS_VANGUARD
		1: return DATA_BOSS_CRIMSON
		_: return DATA_BOSS_FORTRESS


func _spawn_scout_squad(count: int) -> void:
	var anchor := _random_edge_pos()
	var dir_to_center := (view_rect.get_center() - anchor).normalized()
	var perp := Vector2(-dir_to_center.y, dir_to_center.x)
	for i in count:
		var offset := perp * ((float(i) - float(count - 1) * 0.5) * 14.0)
		var p := (anchor + offset).clamp(battlefield.position - Vector2(spawn_margin, spawn_margin), battlefield.end + Vector2(spawn_margin, spawn_margin))
		spawn_enemy(DATA_SCOUT, p)


func _pick_enemy_data() -> EnemyData:
	var r := randf()
	if _wave < 2:
		return DATA_SCOUT
	if _wave < 3:
		return DATA_SCOUT if r < 0.72 else DATA_TROOPER
	if r < 0.50:
		return DATA_SCOUT
	if r < 0.82:
		return DATA_TROOPER
	return DATA_TANK


func _random_edge_pos() -> Vector2:
	var r := view_rect
	var side := randi() % 4
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var p := Vector2.ZERO
	match side:
		0: p = Vector2(randf_range(x0, x1), y0 - spawn_margin)
		1: p = Vector2(randf_range(x0, x1), y1 + spawn_margin)
		2: p = Vector2(x0 - spawn_margin, randf_range(y0, y1))
		_: p = Vector2(x1 + spawn_margin, randf_range(y0, y1))
	return p.clamp(battlefield.position - Vector2(spawn_margin, spawn_margin), battlefield.end + Vector2(spawn_margin, spawn_margin))
