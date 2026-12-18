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
const DATA_BOSS_SKY: EnemyData = preload("res://data/enemies/boss_sky_dreadnought.tres")
const DATA_TURRET: EnemyData = preload("res://data/enemies/bunker_turret.tres")
const DATA_INTERCEPTOR: EnemyData = preload("res://data/enemies/interceptor.tres")
const DATA_SEEK_MINE: EnemyData = preload("res://data/enemies/seek_mine.tres")
const DATA_GUNSHIP: EnemyData = preload("res://data/enemies/gunship.tres")
const BOMB_ZONE_SCRIPT := preload("res://scripts/vfx/bomb_zone.gd")
const COVER_SCRIPT := preload("res://scripts/obstacle_cover.gd")
const SUPPLY_DROP_SCRIPT := preload("res://scripts/drops/supply_drop.gd")
const EXP_GEM_SCENE: PackedScene = preload("res://scenes/drops/exp_gem.tscn")

@export var wave_duration: float = 30.0
@export var campaign_boss_time: float = 60.0
@export var base_spawn_interval: float = 0.95
@export var min_spawn_interval: float = 0.68
@export var spawn_margin: float = 14.0

var player: Node2D
var enemies_container: Node2D
var drops_container: Node2D
var projectile_container: Node2D
var battlefield: Rect2 = Rect2(0, 0, 1152, 896)
var view_rect: Rect2 = Rect2(0, 0, 384, 296)
var obstacle_rects: Array[Rect2] = []
var active: bool = true
var stage_data: StageData = null
var campaign_mode: bool = true

var _wave: int = 1
var _stage_wave_count: int = 1
var _stage_cleared: bool = false
var _stage_elapsed: float = 0.0
var _mid_squad_done: bool = false
var _event_drop_done: bool = false
var _wave_timer: float = 0.0
var _spawn_timer: float = 0.6
var _rush_done: bool = false
var _current_boss: Node2D = null
var _supply_timer: float = 25.0
var _hazard_timer: float = 0.0
var _cargo_timer: float = 2.6


func configure_stage(p_stage: StageData, p_campaign: bool, reset_all: bool = false) -> void:
	stage_data = p_stage
	campaign_mode = p_campaign
	_stage_wave_count = 1
	_stage_cleared = false
	_stage_elapsed = 0.0
	_mid_squad_done = false
	_event_drop_done = false
	_wave_timer = 0.0
	_rush_done = false
	_current_boss = null
	_supply_timer = 22.0
	_hazard_timer = p_stage.forward_hazard_interval if p_stage else 0.0
	_cargo_timer = 2.6
	if reset_all:
		_wave = 1
	if p_stage and _wave >= 2:
		_spawn_wave_turrets(p_stage.turret_base_count)


func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(player) or not enemies_container:
		return
	if _stage_cleared:
		return

	var boss_active := is_instance_valid(_current_boss)
	if not boss_active:
		_stage_elapsed += delta
		_wave_timer += delta
		if campaign_mode and stage_data:
			# 開發期濃縮三段式節奏（預設 60s 出 BOSS；正式版調回 130s 即可）
			if not _mid_squad_done and _stage_elapsed >= campaign_boss_time * 0.25:
				_mid_squad_done = true
				_spawn_scout_squad(4)
			if not _event_drop_done and _stage_elapsed >= campaign_boss_time * 0.50:
				_event_drop_done = true
				_try_spawn_supply_drop()
			if _stage_elapsed >= campaign_boss_time and not is_instance_valid(_current_boss):
				_spawn_stage_boss()
		else:
			if _wave >= 2 and not _rush_done and _wave_timer >= wave_duration * 0.5:
				_rush_done = true
				_spawn_scout_squad(5)

		if _wave_timer >= wave_duration:
			_wave_timer -= wave_duration
			_wave += 1
			_stage_wave_count += 1
			_rush_done = false
			var game := get_tree().get_first_node_in_group("game_state")
			if game:
				game.set_wave(_wave)
			if _wave >= 2:
				_spawn_wave_turrets()
			if not campaign_mode and (_wave % 3 == 0) and not is_instance_valid(_current_boss):
				_spawn_stage_boss()

	_supply_timer -= delta
	if _supply_timer <= 0.0:
		_try_spawn_supply_drop()
		_supply_timer = randf_range(35.0, 45.0)

	if stage_data and stage_data.forward_hazard_interval > 0.0:
		_hazard_timer -= delta
		if _hazard_timer <= 0.0:
			_spawn_forward_airstrike_lane()
			_hazard_timer = stage_data.forward_hazard_interval

	if stage_data and stage_data.scroll_speed != Vector2.ZERO:
		_cargo_timer -= delta
		if _cargo_timer <= 0.0:
			_spawn_scrolling_cargo()
			_cargo_timer = 2.8

	if not boss_active:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			spawn_enemy(_pick_enemy_data())
			var assist_mult := 1.0
			var g := get_tree().get_first_node_in_group("game_state")
			if g and "stage_retry_count" in g and g.stage_retry_count >= 2:
				assist_mult = 1.18
			var phase_mult := 0.92 if (campaign_mode and _stage_elapsed >= campaign_boss_time * 0.5) else 1.0
			_spawn_timer = maxf(min_spawn_interval, base_spawn_interval - float(_wave - 1) * 0.06) * phase_mult * assist_mult


func _spawn_stage_boss() -> void:
	if enemies_container:
		for child in enemies_container.get_children():
			if is_instance_valid(child) and not ("data" in child and child.data and child.data.is_boss):
				child.queue_free()
	var loop_lv := maxi(0, int((_wave - 3) / 9))
	var boss_data: EnemyData = _pick_boss_by_tier(stage_data.boss_tier_override) if (campaign_mode and stage_data) else _pick_boss_for_wave(_wave)
	var boss := spawn_enemy(boss_data, Vector2.INF, loop_lv)
	var g := get_tree().get_first_node_in_group("game_state")
	if g and "stage_retry_count" in g and g.stage_retry_count >= 2 and "max_hp" in boss:
		boss.max_hp = maxi(20, roundi(float(boss.max_hp) * 0.85))
		boss.hp = boss.max_hp
	if boss.has_signal("summon_requested"):
		boss.summon_requested.connect(func(pos: Vector2) -> void:
			var minion := DATA_INTERCEPTOR if boss_data.boss_tier == EnemyData.BossTier.SKY_DREADNOUGHT else (DATA_TROOPER if loop_lv >= 1 else DATA_SCOUT)
			spawn_enemy(minion, pos)
		)
	if boss.has_signal("killed"):
		boss.killed.connect(func(_b: Node2D) -> void:
			_current_boss = null
			if campaign_mode:
				_stage_cleared = true
		)
	_current_boss = boss
	boss_spawned.emit(boss)
	if loop_lv >= 2:
		spawn_enemy(DATA_BOSS_VANGUARD, Vector2.INF, loop_lv - 1)


func get_time_to_next_wave() -> float:
	if campaign_mode and stage_data:
		return maxf(0.0, campaign_boss_time - _stage_elapsed)
	return maxf(0.0, wave_duration - _wave_timer)


func is_next_wave_boss() -> bool:
	if campaign_mode and stage_data:
		return (campaign_boss_time - _stage_elapsed <= 10.0) and not is_instance_valid(_current_boss) and not _stage_cleared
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


func _pick_boss_by_tier(tier: int) -> EnemyData:
	match tier:
		0: return DATA_BOSS_VANGUARD
		1: return DATA_BOSS_CRIMSON
		2: return DATA_BOSS_FORTRESS
		4: return DATA_BOSS_SKY
		_: return DATA_BOSS_FORTRESS


func _pick_boss_for_wave(w: int) -> EnemyData:
	var slot := ((w / 3) - 1) % 3
	match slot:
		0: return DATA_BOSS_VANGUARD
		1: return DATA_BOSS_CRIMSON
		_: return DATA_BOSS_FORTRESS


func _spawn_scout_squad(count: int) -> void:
	var ed: EnemyData = DATA_SCOUT
	if campaign_mode and stage_data and not stage_data.enemy_pool.is_empty():
		ed = _enemy_by_id(stage_data.enemy_pool[0])
	var anchor := _random_edge_pos()
	var dir_to_center := (view_rect.get_center() - anchor).normalized()
	var perp := Vector2(-dir_to_center.y, dir_to_center.x)
	for i in count:
		var offset := perp * ((float(i) - float(count - 1) * 0.5) * 14.0)
		var p := (anchor + offset).clamp(battlefield.position - Vector2(spawn_margin, spawn_margin), battlefield.end + Vector2(spawn_margin, spawn_margin))
		spawn_enemy(ed, p)


func _pick_enemy_data() -> EnemyData:
	if campaign_mode and stage_data and not stage_data.enemy_pool.is_empty():
		var picked_id := _pick_weighted_id(stage_data.enemy_pool, stage_data.enemy_weights)
		if picked_id == "gunship":
			var gun_cap := 1 if stage_data.floor_style == 3 else 2
			if _count_enemies_of_behavior(EnemyData.Behavior.GUNSHIP) >= gun_cap:
				picked_id = stage_data.enemy_pool[0]
		return _enemy_by_id(picked_id)

	var r := randf()
	if _wave < 2:
		return DATA_SCOUT
	if _wave < 3:
		return DATA_SCOUT if r < 0.72 else DATA_TROOPER
	if _wave < 5:
		if r < 0.42:
			return DATA_SCOUT
		if r < 0.72:
			return DATA_TROOPER
		if r < 0.88:
			return DATA_INTERCEPTOR
		return DATA_TANK
	if r < 0.28:
		return DATA_SCOUT
	if r < 0.50:
		return DATA_TROOPER
	if r < 0.68:
		return DATA_INTERCEPTOR
	if r < 0.82:
		return DATA_SEEK_MINE
	if r < 0.93:
		return DATA_TANK
	if _count_enemies_of_behavior(EnemyData.Behavior.GUNSHIP) < 2:
		return DATA_GUNSHIP
	return DATA_TROOPER


func _pick_weighted_id(pool: PackedStringArray, weights: PackedFloat32Array) -> String:
	if weights.size() != pool.size() or pool.is_empty():
		return pool[randi() % pool.size()] if not pool.is_empty() else "scout"
	var total := 0.0
	for w in weights:
		total += maxf(0.0, w)
	if total <= 0.0:
		return pool[0]
	var roll := randf() * total
	var acc := 0.0
	for i in pool.size():
		acc += maxf(0.0, weights[i])
		if roll <= acc:
			return pool[i]
	return pool[pool.size() - 1]


func _enemy_by_id(eid: String) -> EnemyData:
	match eid:
		"trooper": return DATA_TROOPER
		"tank": return DATA_TANK
		"interceptor": return DATA_INTERCEPTOR
		"seek_mine": return DATA_SEEK_MINE
		"gunship": return DATA_GUNSHIP
		_: return DATA_SCOUT


func _spawn_forward_airstrike_lane() -> void:
	if not projectile_container or not is_instance_valid(player):
		return
	var bz := Node2D.new()
	bz.set_script(BOMB_ZONE_SCRIPT)
	bz.global_position = Vector2(view_rect.get_center().x, clampf(player.global_position.y + randf_range(-44.0, 44.0), battlefield.position.y + 40.0, battlefield.end.y - 40.0))
	bz.player = player
	bz.warn_duration = 1.75
	bz.zone_size = Vector2(140.0, 22.0)
	projectile_container.add_child(bz)


func _count_enemies_of_behavior(beh: int) -> int:
	if not enemies_container:
		return 0
	var cnt := 0
	for c in enemies_container.get_children():
		if "data" in c and c.data and c.data.behavior == beh:
			cnt += 1
	return cnt


func _spawn_scrolling_cargo() -> void:
	if not enemies_container or not is_instance_valid(player):
		return
	var parent_node := enemies_container.get_parent()
	if not parent_node:
		return
	var cargo := AnimatableBody2D.new()
	cargo.set_script(COVER_SCRIPT)
	cargo.sync_to_physics = false
	parent_node.add_child(cargo)
	var y_pos := maxf(battlefield.position.y + 18.0, view_rect.position.y - 24.0)
	var x_pos := randf_range(340.0, 812.0)
	for attempt in 6:
		if absf(x_pos - player.global_position.x) >= 80.0 or absf(y_pos - player.global_position.y) >= 80.0:
			break
		x_pos = randf_range(340.0, 812.0)
	var w := 64.0 if randf() < 0.5 else 44.0
	cargo.setup(Vector2(x_pos, y_pos), Vector2(w, 24.0), 3)
	cargo.scroll_velocity = Vector2(0.0, 95.0)
	cargo.max_y = battlefield.end.y + 40.0
	cargo.add_to_group("scrolling_cargos")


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


func _try_spawn_supply_drop() -> void:
	if not drops_container or not is_instance_valid(player):
		return
	if not get_tree().get_nodes_in_group("supply_drops").is_empty():
		return
	var pos := _find_open_pos(140.0, 240.0, 56.0, 26.0)
	var drop := Node2D.new()
	drop.set_script(SUPPLY_DROP_SCRIPT)
	drop.global_position = pos
	drop.player = player
	drop.drops_container = drops_container
	drop.world_rect = battlefield
	drop.exp_gem_scene = EXP_GEM_SCENE
	drops_container.add_child(drop)


func _spawn_wave_turrets(override_count: int = -1) -> void:
	if not enemies_container or not is_instance_valid(player):
		return
	if stage_data and stage_data.turret_base_count <= 0:
		return
	var active_turrets := 0
	for child in enemies_container.get_children():
		if "data" in child and child.data and child.data.behavior == EnemyData.Behavior.TURRET:
			active_turrets += 1
	var max_turrets := 3 if _wave >= 4 else 2
	var want: int = override_count if override_count >= 0 else (2 if _wave >= 4 else 1)
	var to_spawn := mini(want, max_turrets - active_turrets)
	for i in to_spawn:
		var pos := _find_open_pos(160.0, 420.0, 48.0, 20.0)
		spawn_enemy(DATA_TURRET, pos)


func _find_open_pos(min_dist: float, max_dist: float, margin: float, obs_pad: float) -> Vector2:
	var min_r := battlefield.position + Vector2(margin, margin)
	var max_r := battlefield.end - Vector2(margin, margin)
	var origin: Vector2 = player.global_position if is_instance_valid(player) else battlefield.get_center()
	for attempt in 20:
		var ang := randf() * TAU
		var dist := randf_range(min_dist, max_dist)
		var cand := (origin + Vector2.from_angle(ang) * dist).clamp(min_r, max_r)
		if cand.distance_to(origin) < min_dist * 0.75:
			continue
		var blocked := false
		for rect in obstacle_rects:
			if rect.grow(obs_pad).has_point(cand):
				blocked = true
				break
		if not blocked:
			return cand
	return Vector2(randf_range(min_r.x, max_r.x), randf_range(min_r.y, max_r.y))
