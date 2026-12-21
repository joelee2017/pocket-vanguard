extends Node2D
## 敵兵基底腳本：透過 EnemyData 設定外觀、速度、HP、分數、掉落與坦克開火行為。

signal killed(enemy: Node2D)
signal hp_changed(hp: int, max_hp: int)
signal summon_requested(pos: Vector2)

const ENEMY_SHELL_SCENE: PackedScene = preload("res://scenes/projectiles/enemy_shell.tscn")
const BOMB_ZONE_SCRIPT := preload("res://scripts/vfx/bomb_zone.gd")
const RING_SCRIPT := preload("res://scripts/vfx/explosion_ring.gd")
const PIXEL_EXPLOSION_SCRIPT := preload("res://scripts/vfx/pixel_explosion.gd")
const BOSS_LASER_SCRIPT := preload("res://scripts/projectiles/boss_laser.gd")
const SMOKE_PUFF_SCRIPT := preload("res://scripts/vfx/smoke_puff.gd")

@export var data: EnemyData

var player: Node2D
var projectile_container: Node2D
var obstacle_rects: Array[Rect2] = []
var velocity: Vector2 = Vector2.ZERO
var hp: int = 1
var max_hp: int = 1
var loop_level: int = 0
var is_enraged: bool = false
var boss_phase: int = 1

var _alive: bool = true
var _flash_timer: float = 0.0
var _transform_invuln: float = 0.0
var _transform_cutscene_timer: float = 0.0
var _transform_boom_acc: float = 0.0
var _transform_swapped: bool = false
var _phase_banner_timer: float = 0.0
var _intro_timer: float = 0.0
var _dying_timer: float = 0.0
var _dying_boom_acc: float = 0.0
var _smoke_acc: float = 0.0
var _armor_hit_acc: int = 0
var _aoe_timer: float = 0.0
var _aoe_cooldown: float = 10.0
var _aoe_result_timer: float = 0.0
var _aoe_result_text: String = ""
var _shoot_timer: float = 0.0
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _boss_pattern: int = 0
var _dash_timer: float = 0.0
var _dash_cooldown: float = 5.0
var _pass_dir: Vector2 = Vector2.ZERO
var _mine_armed: bool = false
var _mine_fuse: float = 1.0

@onready var sprite: Sprite2D = $Sprite
@onready var barrel: Sprite2D = $Barrel
@onready var hurtbox: Area2D = $Hurtbox
@onready var hurt_shape: CollisionShape2D = $Hurtbox/Shape


func _ready() -> void:
	add_to_group("enemies")
	if data:
		apply_data(data, 1)


func apply_data(enemy_data: EnemyData, wave: int, p_loop_level: int = 0) -> void:
	data = enemy_data
	loop_level = p_loop_level
	is_enraged = false
	boss_phase = 1
	_transform_invuln = 0.0
	_intro_timer = 1.2 if data.is_boss else 0.0
	if data.is_boss:
		var sfx := get_tree().get_first_node_in_group("sfx_player")
		if sfx and sfx.has_method("play"):
			sfx.play(&"warning", 1.0, 200)
	_dying_timer = 0.0
	_aoe_timer = 0.0
	_aoe_cooldown = 10.0
	_aoe_result_timer = 0.0
	max_hp = data.get_hp_for_wave(wave)
	if data.is_boss and loop_level > 0:
		max_hp = roundi(float(max_hp) * (1.0 + float(loop_level) * 2.2))
	hp = max_hp
	_shoot_timer = data.shoot_interval * 0.65

	if sprite and data.tex_frame_0:
		sprite.texture = data.tex_frame_0
	if barrel:
		barrel.visible = (data.behavior == EnemyData.Behavior.TANK and data.tex_barrel != null)
		if data.tex_barrel:
			barrel.texture = data.tex_barrel
	if hurt_shape and hurt_shape.shape is CircleShape2D:
		var circle := hurt_shape.shape.duplicate() as CircleShape2D
		circle.radius = data.hurtbox_radius
		hurt_shape.shape = circle


func _physics_process(delta: float) -> void:
	if _dying_timer > 0.0:
		_step_boss_dying(delta)
		return
	if _transform_cutscene_timer > 0.0:
		_step_transform_cutscene(delta)
		return
	if _aoe_timer > 0.0:
		_step_aoe_charge(delta)
		return
	if not _alive or not data:
		return
	if _intro_timer > 0.0:
		_intro_timer = maxf(0.0, _intro_timer - delta)
		if is_instance_valid(player):
			var to_p := player.global_position - global_position
			var d := to_p.normalized() if to_p.length_squared() > 0.001 else Vector2.ZERO
			velocity = d * (data.move_speed * 1.2)
			global_position += velocity * delta
			sprite.flip_h = d.x < 0.0
		queue_redraw()
		return
	if data.is_boss and boss_phase >= 2:
		_smoke_acc += delta
		if _smoke_acc >= 0.28:
			_smoke_acc = 0.0
			var parent_n := projectile_container if projectile_container else get_parent()
			if parent_n:
				var puff := Node2D.new()
				puff.set_script(SMOKE_PUFF_SCRIPT)
				puff.max_radius = 5.0
				puff.lifetime = 0.45
				puff.global_position = global_position + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 0.0))
				puff.velocity = Vector2(randf_range(-8.0, 8.0), -24.0)
				parent_n.add_child(puff)

	if is_instance_valid(player):
		var to_player := player.global_position - global_position
		var dir := to_player.normalized() if to_player.length_squared() > 0.001 else Vector2.ZERO
		var speed_mult := 1.28 if (is_enraged or boss_phase >= 3) else (1.15 if boss_phase == 2 else 1.0)
		var move_dir := dir
		if data.behavior == EnemyData.Behavior.BOSS:
			var dist_to_p := to_player.length()
			if dist_to_p > 130.0 or boss_phase >= 2:
				_dash_cooldown -= delta
				if _dash_cooldown <= 0.0:
					_dash_timer = 0.52
					_dash_cooldown = 2.3 if (is_enraged or boss_phase >= 2) else 3.4
			if _dash_timer > 0.0:
				_dash_timer -= delta
				speed_mult *= 2.5 if data.boss_tier == EnemyData.BossTier.CRIMSON else 2.25
			elif dist_to_p > 85.0 and dist_to_p < 165.0:
				# 側翼包抄切線移動，避免單純直線走位被玩家放風箏
				var flank_sign := 1.0 if (_boss_pattern % 2 == 0) else -1.0
				move_dir = (dir + Vector2(-dir.y, dir.x) * (0.45 * flank_sign)).normalized()

		if data.behavior == EnemyData.Behavior.TURRET:
			velocity = Vector2.ZERO
			sprite.rotation = 0.0
			if absf(to_player.x) > 1.0:
				sprite.flip_h = to_player.x < 0.0
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				if to_player.length_squared() <= 360.0 * 360.0:
					for a in [-0.28, 0.0, 0.28]:
						_fire_shell(dir.rotated(float(a)))
				_shoot_timer = data.shoot_interval
		elif data.behavior == EnemyData.Behavior.INTERCEPTOR:
			var dist_sq := to_player.length_squared()
			if _pass_dir == Vector2.ZERO or (dist_sq > 240.0 * 240.0 and _pass_dir.dot(dir) < 0.2):
				_pass_dir = dir
			velocity = _pass_dir * data.move_speed
			global_position += velocity * delta
			sprite.rotation = 0.0
			if absf(velocity.x) > 1.0:
				sprite.flip_h = velocity.x < 0.0
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				if dist_sq <= 220.0 * 220.0:
					_fire_shell(dir)
				_shoot_timer = data.shoot_interval
		elif data.behavior == EnemyData.Behavior.GUNSHIP:
			var dist := to_player.length()
			var radial := dir * (1.0 if dist > 155.0 else (-0.8 if dist < 115.0 else 0.0))
			var tangent := Vector2(-dir.y, dir.x) * 0.75
			velocity = (radial + tangent).normalized() * data.move_speed
			global_position += velocity * delta
			sprite.rotation = 0.0
			if absf(to_player.x) > 1.0:
				sprite.flip_h = to_player.x < 0.0
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				_drop_bomb_zone(player.global_position)
				_shoot_timer = data.shoot_interval
		else:
			if data.behavior == EnemyData.Behavior.SEEK_MINE:
				if not _mine_armed and to_player.length_squared() <= 58.0 * 58.0:
					_mine_armed = true
				if _mine_armed:
					_mine_fuse -= delta
					speed_mult = 1.05
					if _mine_fuse <= 0.0:
						_detonate_mine(true)
						return
			velocity = move_dir * (data.move_speed * speed_mult)
			global_position += velocity * delta
			_resolve_obstacles()
			if data.behavior == EnemyData.Behavior.TANK:
				if velocity.length_squared() > 1.0:
					sprite.rotation = velocity.angle()
				sprite.flip_h = false
				if barrel.visible:
					barrel.rotation = to_player.angle()
				_shoot_timer -= delta
				if _shoot_timer <= 0.0:
					_fire_shell(dir)
					_shoot_timer = data.shoot_interval
			else:
				sprite.rotation = 0.0
				if absf(velocity.x) > 1.0:
					sprite.flip_h = velocity.x < 0.0
				if data.behavior == EnemyData.Behavior.BOSS:
					_shoot_timer -= delta
					if _shoot_timer <= 0.0:
						_fire_boss_tier(dir)
						var cd := data.shoot_interval * (0.68 if is_enraged else (0.82 if boss_phase >= 2 else 1.0))
						_shoot_timer = maxf(0.62, cd * pow(0.88, float(loop_level)))
	else:
		velocity = Vector2.ZERO

	# 雙幀動畫切換（4 FPS）
	_transform_invuln = maxf(0.0, _transform_invuln - delta)
	if _phase_banner_timer > 0.0:
		_phase_banner_timer = maxf(0.0, _phase_banner_timer - delta)
		queue_redraw()
	if _aoe_result_timer > 0.0:
		_aoe_result_timer = maxf(0.0, _aoe_result_timer - delta)
		queue_redraw()
	if data.is_boss and boss_phase >= 2 and not obstacle_rects.is_empty():
		_aoe_cooldown = maxf(0.0, _aoe_cooldown - delta)
	_anim_timer += delta
	if _anim_timer >= 0.25:
		_anim_timer = 0.0
		_anim_frame = 1 - _anim_frame
		var f0: Texture2D = data.tex_frame_0
		var f1: Texture2D = data.tex_frame_1
		if boss_phase == 2 and data.tex_phase2_0:
			f0 = data.tex_phase2_0
			f1 = data.tex_phase2_1 if data.tex_phase2_1 else data.tex_phase2_0
		elif boss_phase >= 3 and data.tex_phase3_0:
			f0 = data.tex_phase3_0
			f1 = data.tex_phase3_1 if data.tex_phase3_1 else data.tex_phase3_0
		if _anim_frame == 1 and f1:
			sprite.texture = f1
		elif f0:
			sprite.texture = f0

	# 受擊閃白
	if _flash_timer > 0.0:
		_flash_timer -= delta
		var tint := Color(2.5, 2.5, 2.5) if _flash_timer > 0.0 else Color.WHITE
		sprite.modulate = tint
		if barrel.visible:
			barrel.modulate = tint


func _resolve_obstacles() -> void:
	if obstacle_rects.is_empty() or not data:
		return
	var r := data.hurtbox_radius
	for rect in obstacle_rects:
		var closest := Vector2(
			clampf(global_position.x, rect.position.x, rect.end.x),
			clampf(global_position.y, rect.position.y, rect.end.y)
		)
		var diff := global_position - closest
		var dist_sq := diff.length_squared()
		if dist_sq < r * r:
			var dist := sqrt(dist_sq)
			if dist > 0.001:
				global_position += (diff / dist) * (r - dist)
			else:
				global_position.y = rect.position.y - r


func _fire_shell(dir: Vector2, spawn_offset: Vector2 = Vector2.ZERO) -> void:
	if not projectile_container or dir == Vector2.ZERO:
		return
	var shell := ENEMY_SHELL_SCENE.instantiate() as Area2D
	shell.direction = dir
	shell.speed = data.projectile_speed
	var muzzle_dist := 16.0 if (data and data.behavior == EnemyData.Behavior.TANK) else 14.0
	shell.global_position = global_position + dir * muzzle_dist + spawn_offset
	projectile_container.add_child(shell)


func _fire_boss_tier(raw_dir: Vector2) -> void:
	if raw_dir == Vector2.ZERO:
		return
	var dir := raw_dir
	if is_instance_valid(player) and "velocity" in player:
		var lead_factor := 0.65 if boss_phase == 1 else 0.92
		var lead := InterceptMath.solve_direction(global_position, maxf(1.0, data.projectile_speed), player.global_position, player.velocity * lead_factor)
		if lead != Vector2.ZERO:
			dir = lead
	match data.boss_tier:
		EnemyData.BossTier.VANGUARD:
			# 先鋒攻城戰車：第一階段 3 發平行重砲彈；第二階段爆甲改為 4 發平行重砲／5 向扇形掃射交替
			if boss_phase >= 2 and _aoe_cooldown <= 0.0 and not obstacle_rects.is_empty():
				_start_aoe_charge()
				return
			if boss_phase == 1:
				var count := mini(5, 3 + loop_level)
				var perp := Vector2(-dir.y, dir.x)
				for i in count:
					var off := (float(i) - float(count - 1) * 0.5) * 10.0
					_fire_shell(dir, perp * off)
			else:
				_boss_pattern = (_boss_pattern + 1) % 2
				if _boss_pattern == 0:
					var perp := Vector2(-dir.y, dir.x)
					for i in 4:
						var off := (float(i) - 1.5) * 10.0
						_fire_shell(dir, perp * off)
				else:
					for i in 5:
						var deg := (float(i) - 2.0) * 12.0
						_fire_shell(dir.rotated(deg_to_rad(deg)))
		EnemyData.BossTier.FORTRESS:
			# 獄翼魔機神・終焉魔王（3 階段變形）
			if boss_phase >= 2 and _aoe_cooldown <= 0.0 and not obstacle_rects.is_empty():
				_start_aoe_charge()
				return
			_boss_pattern = (_boss_pattern + 1) % 3
			if boss_phase == 1:
				if _boss_pattern != 2:
					var fan_n := 5 + mini(4, loop_level * 2)
					for i in fan_n:
						var deg := (float(i) - float(fan_n - 1) * 0.5) * 14.0
						_fire_shell(dir.rotated(deg_to_rad(deg)))
				else:
					summon_requested.emit(global_position + Vector2(-28, 0))
					summon_requested.emit(global_position + Vector2(28, 0))
			elif boss_phase == 2:
				if _boss_pattern == 0:
					var perp := Vector2(-dir.y, dir.x)
					for i in 3:
						_fire_shell(dir, perp * ((float(i) - 1.0) * 10.0))
				elif _boss_pattern == 1:
					var ring_n := 12 + mini(6, loop_level * 2)
					for i in ring_n:
						_fire_shell(Vector2.from_angle((TAU / float(ring_n)) * float(i)))
				else:
					_fire_boss_laser(dir)
			else:
				if _boss_pattern == 0:
					_fire_boss_laser(dir.rotated(deg_to_rad(-12.0)))
					_fire_boss_laser(dir.rotated(deg_to_rad(12.0)))
				elif _boss_pattern == 1:
					var ring_n := 16 + mini(8, loop_level * 4)
					for i in ring_n:
						_fire_shell(Vector2.from_angle((TAU / float(ring_n)) * float(i) + 0.15 * float(_anim_frame)))
				else:
					if is_instance_valid(player):
						_drop_bomb_zone(player.global_position)
					for i in 5:
						_fire_shell(dir.rotated(deg_to_rad((float(i) - 2.0) * 14.0)))
		EnemyData.BossTier.SKY_DREADNOUGHT:
			# 高空戰艦・暴風雨：第一階段 4 發扇形＋召喚攔截機；第二階段變形展開雙翼齊射＋8 向環彈＋投彈
			_boss_pattern = (_boss_pattern + 1) % 3
			if boss_phase == 1:
				if _boss_pattern != 2:
					for i in 4:
						var deg := (float(i) - 1.5) * 14.0
						_fire_shell(dir.rotated(deg_to_rad(deg)))
				else:
					summon_requested.emit(global_position + Vector2(-24, -10))
			else:
				if _boss_pattern == 0:
					var perp := Vector2(-dir.y, dir.x)
					for off in [-9.0, 0.0, 9.0]:
						_fire_shell(dir, perp * float(off))
				elif _boss_pattern == 1:
					for i in 6:
						_fire_shell(Vector2.from_angle((TAU / 6.0) * float(i)))
				else:
					_fire_boss_laser(dir)
					if is_instance_valid(player):
						_drop_bomb_zone(player.global_position)
		_:
			# 焦土巨神 (CRIMSON/FOUNDRY)：Phase 1 單臂液壓重砲 3 連平行彈；Phase 2 雙臂雙聯重砲＋雙肩焦土爆破＋蓄力雷射
			if boss_phase >= 2 and _aoe_cooldown <= 0.0 and not obstacle_rects.is_empty():
				_start_aoe_charge()
				return
			if boss_phase == 1:
				var perp := Vector2(-dir.y, dir.x)
				var count := mini(5, 3 + loop_level)
				for i in count:
					var off := (float(i) - float(count - 1) * 0.5) * 7.0
					_fire_shell(dir, perp * off)
			else:
				_boss_pattern = (_boss_pattern + 1) % 3
				if _boss_pattern == 0:
					var perp := Vector2(-dir.y, dir.x)
					for i in 4:
						var off := (float(i) - 1.5) * 10.0
						_fire_shell(dir, perp * off)
				elif _boss_pattern == 1:
					if is_instance_valid(player):
						_drop_bomb_zone(player.global_position)
					for i in 3:
						_fire_shell(dir.rotated(deg_to_rad((float(i) - 1.0) * 16.0)))
				else:
					_fire_boss_laser(dir)


func take_damage(amount: int) -> void:
	if not _alive or _transform_invuln > 0.0 or _intro_timer > 0.0:
		return
	var final_dmg := amount
	if data and data.is_boss and boss_phase >= 2:
		if final_dmg >= 2:
			final_dmg = maxi(1, final_dmg - 1)
		else:
			_armor_hit_acc = (_armor_hit_acc + 1) % 3
			if _armor_hit_acc == 0:
				_flash_timer = 0.03
				return
	hp -= final_dmg
	_flash_timer = 0.07
	if data and data.is_boss and hp > 0:
		var ratio := float(hp) / maxf(1.0, float(max_hp))
		if boss_phase == 1 and ratio <= data.phase2_hp_ratio:
			boss_phase = 2
			is_enraged = true
			_trigger_boss_transform()
		elif boss_phase == 2 and data.phase3_hp_ratio > 0.0 and ratio <= data.phase3_hp_ratio:
			boss_phase = 3
			is_enraged = true
			_trigger_boss_transform()
	hp_changed.emit(maxi(0, hp), max_hp)
	if hp <= 0:
		_die()


func _trigger_boss_transform() -> void:
	# 魂系即時演出：世界保持運作讓玩家能走位閃避，BOSS 原地停止移動與攻擊並進入無敵換裝狀態
	_transform_invuln = 2.05
	_transform_cutscene_timer = 2.0
	_transform_boom_acc = 0.0
	_transform_swapped = false
	_phase_banner_timer = 2.6
	_anim_timer = 0.0
	_anim_frame = 0
	velocity = Vector2.ZERO
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"transform", 1.0, 200)
	var bonus := maxi(15, roundi(float(max_hp) * 0.25))
	hp = mini(max_hp, hp + bonus)
	hp_changed.emit(hp, max_hp)
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(2, 0.04)
	queue_redraw()


func _step_transform_cutscene(delta: float) -> void:
	_transform_cutscene_timer -= delta
	var elapsed := 2.0 - _transform_cutscene_timer
	if elapsed < 1.1:
		# 第一階段（0~1.1s）：機體高頻震動＋連續小爆破＋閃爍預告
		sprite.position = Vector2(randf_range(-2.5, 2.5), randf_range(-1.5, 1.5))
		sprite.modulate = Color(2.2, 2.2, 2.2) if int(elapsed * 20.0) % 2 == 0 else Color.WHITE
		_transform_boom_acc += delta
		if _transform_boom_acc >= 0.22:
			_transform_boom_acc = 0.0
			_spawn_cutscene_boom(Vector2(randf_range(-18.0, 18.0), randf_range(-16.0, 16.0)), 1.0)
	else:
		if not _transform_swapped:
			_transform_swapped = true
			sprite.position = Vector2.ZERO
			sprite.modulate = Color.WHITE
			if data:
				if boss_phase == 2 and data.tex_phase2_0:
					sprite.texture = data.tex_phase2_0
				elif boss_phase >= 3 and data.tex_phase3_0:
					sprite.texture = data.tex_phase3_0
			var pal := get_node_or_null("/root/Palette")
			if pal and pal.has_method("flash_invert"):
				pal.flash_invert(3, 0.05)
			_spawn_cutscene_boom(Vector2.ZERO, 1.6)
			_spawn_cutscene_ring(60.0)
		# 第二階段（1.1~2.0s）：展示變形後新型態
		_anim_timer += delta
		if _anim_timer >= 0.2 and data:
			_anim_timer = 0.0
			_anim_frame = 1 - _anim_frame
			var f0: Texture2D = data.tex_phase2_0 if (boss_phase == 2 and data.tex_phase2_0) else (data.tex_phase3_0 if (boss_phase >= 3 and data.tex_phase3_0) else data.tex_frame_0)
			var f1: Texture2D = data.tex_phase2_1 if (boss_phase == 2 and data.tex_phase2_1) else (data.tex_phase3_1 if (boss_phase >= 3 and data.tex_phase3_1) else data.tex_frame_1)
			if _anim_frame == 1 and f1:
				sprite.texture = f1
			elif f0:
				sprite.texture = f0
	queue_redraw()
	if _transform_cutscene_timer <= 0.0:
		_transform_cutscene_timer = 0.0
		_transform_invuln = 0.0
		sprite.position = Vector2.ZERO
		sprite.modulate = Color.WHITE


func _fire_boss_laser(dir: Vector2) -> void:
	if not projectile_container or dir == Vector2.ZERO:
		return
	var laser := Node2D.new()
	laser.set_script(BOSS_LASER_SCRIPT)
	laser.global_position = global_position + dir * 24.0
	laser.dir = dir
	laser.player = player
	projectile_container.add_child(laser)


func _step_boss_dying(delta: float) -> void:
	_dying_timer -= delta
	sprite.position = Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0))
	sprite.modulate = Color(2.5, 2.5, 2.5) if int(_dying_timer * 18.0) % 2 == 0 else Color.WHITE
	_dying_boom_acc += delta
	if _dying_boom_acc >= 0.16:
		_dying_boom_acc = 0.0
		_spawn_cutscene_boom(Vector2(randf_range(-38.0, 38.0), randf_range(-34.0, 34.0)), 1.8)
	if _dying_timer <= 0.0:
		_dying_timer = 0.0
		_finish_boss_death()


func _finish_boss_death() -> void:
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(3, 0.05)
	_spawn_cutscene_ring(96.0)
	for i in 4:
		var ang := (TAU / 4.0) * float(i) + 0.4
		_spawn_cutscene_boom(Vector2.from_angle(ang) * 26.0, 1.6)
	if data:
		var game := get_tree().get_first_node_in_group("game_state")
		if game:
			game.notify_enemy_killed(global_position, data.score_value, data.drop_count, data.exp_per_drop, data.is_boss)
			if data.ult_bonus > 0 and game.has_method("add_ult_charge"):
				game.add_ult_charge(data.ult_bonus)
	killed.emit(self)
	queue_free()


func _start_aoe_charge() -> void:
	_aoe_timer = 2.2
	_aoe_cooldown = 16.0
	velocity = Vector2.ZERO
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"warning", 1.5, 200)
	queue_redraw()


func _step_aoe_charge(delta: float) -> void:
	_aoe_timer -= delta
	velocity = Vector2.ZERO
	sprite.position = Vector2(randf_range(-1.5, 1.5), 0.0)
	sprite.modulate = Color(2.0, 2.0, 2.0) if int(_aoe_timer * 14.0) % 2 == 0 else Color.WHITE
	queue_redraw()
	if _aoe_timer <= 0.0:
		_aoe_timer = 0.0
		sprite.position = Vector2.ZERO
		sprite.modulate = Color.WHITE
		var pal := get_node_or_null("/root/Palette")
		if pal and pal.has_method("flash_invert"):
			pal.flash_invert(3, 0.05)
		_spawn_cutscene_ring(140.0)
		_spawn_cutscene_ring(240.0)
		if is_instance_valid(player):
			var blocked := _is_cover_blocking(global_position, player.global_position)
			if blocked:
				_aoe_result_text = "ui.boss.aoe_safe"
			elif player.has_method("take_damage"):
				player.take_damage(1)
				_aoe_result_text = "ui.boss.aoe_hit"
			_aoe_result_timer = 1.2


func _is_cover_blocking(from_p: Vector2, to_p: Vector2) -> bool:
	for rect in obstacle_rects:
		if rect.has_point(from_p) or rect.has_point(to_p):
			return true
		var tl := rect.position
		var tr := Vector2(rect.end.x, rect.position.y)
		var br := rect.end
		var bl := Vector2(rect.position.x, rect.end.y)
		if Geometry2D.segment_intersects_segment(from_p, to_p, tl, tr) != null:
			return true
		if Geometry2D.segment_intersects_segment(from_p, to_p, tr, br) != null:
			return true
		if Geometry2D.segment_intersects_segment(from_p, to_p, br, bl) != null:
			return true
		if Geometry2D.segment_intersects_segment(from_p, to_p, bl, tl) != null:
			return true
	return false


func _spawn_cutscene_boom(off: Vector2, sc: float) -> void:
	var parent_n := projectile_container if projectile_container else get_parent()
	if not parent_n:
		return
	var boom := Node2D.new()
	boom.set_script(PIXEL_EXPLOSION_SCRIPT)
	boom.scale_factor = sc
	boom.global_position = global_position + off
	parent_n.add_child(boom)


func _spawn_cutscene_ring(r: float) -> void:
	var parent_n := projectile_container if projectile_container else get_parent()
	if not parent_n:
		return
	var ring := Node2D.new()
	ring.set_script(RING_SCRIPT)
	ring.radius = r
	ring.duration = 0.38
	ring.global_position = global_position
	parent_n.add_child(ring)


func _drop_bomb_zone(target_pos: Vector2) -> void:
	if not projectile_container:
		return
	var bz := Node2D.new()
	bz.set_script(BOMB_ZONE_SCRIPT)
	bz.global_position = target_pos
	bz.player = player
	bz.warn_duration = 1.6
	bz.zone_size = Vector2(28.0, 28.0)
	projectile_container.add_child(bz)


func _mine_splash() -> void:
	if projectile_container:
		var ring := Node2D.new()
		ring.set_script(RING_SCRIPT)
		ring.radius = 46.0
		ring.duration = 0.24
		ring.global_position = global_position
		projectile_container.add_child(ring)
	var r_sq := 46.0 * 46.0
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.global_position.distance_squared_to(global_position) <= r_sq:
			if e.has_method("take_damage"):
				e.take_damage(2)


func _detonate_mine(hurt_player: bool) -> void:
	if not _alive:
		return
	_alive = false
	remove_from_group("enemies")
	_mine_splash()
	if hurt_player and is_instance_valid(player) and player.global_position.distance_squared_to(global_position) <= 42.0 * 42.0:
		if player.has_method("take_damage"):
			player.take_damage(1)
	killed.emit(self)
	queue_free()


func _die() -> void:
	_alive = false
	remove_from_group("enemies")
	if data and data.is_boss:
		_dying_timer = 1.2
		_dying_boom_acc = 0.18
		if hurtbox:
			hurtbox.set_deferred("monitoring", false)
			hurtbox.set_deferred("monitorable", false)
		return
	if data:
		if data.behavior == EnemyData.Behavior.SEEK_MINE:
			_mine_splash()
		var game := get_tree().get_first_node_in_group("game_state")
		if game:
			game.notify_enemy_killed(global_position, data.score_value, data.drop_count, data.exp_per_drop, data.is_boss)
			if data.ult_bonus > 0 and game.has_method("add_ult_charge"):
				game.add_ult_charge(data.ult_bonus)
	killed.emit(self)
	queue_free()


func is_alive() -> bool:
	return _alive


func _draw() -> void:
	if not data:
		return
	if data.behavior == EnemyData.Behavior.INTERCEPTOR or data.behavior == EnemyData.Behavior.GUNSHIP:
		var r := 8.5 if data.behavior == EnemyData.Behavior.GUNSHIP else 5.5
		draw_set_transform(Vector2(0.0, 12.0), 0.0, Vector2(1.4, 0.55))
		draw_circle(Vector2.ZERO, r, Color(0.0, 0.0, 0.0, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if data.is_boss and _aoe_timer > 0.0:
		var font := PixelFontHelper.get_crisp_font()
		var blink := int(_aoe_timer * 14.0) % 2 == 0
		var col := Color(1.0, 1.0, 1.0) if blink else Color(0.66, 0.66, 0.66)
		var r_in := 18.0 + (_aoe_timer / 2.2) * 58.0
		draw_arc(Vector2.ZERO, r_in, 0.0, TAU, 32, col, 2.5)
		if is_instance_valid(player):
			var blocked := _is_cover_blocking(global_position, player.global_position)
			var line_col := Color(0.66, 0.66, 0.66, 0.4) if blocked else col
			draw_line(Vector2.ZERO, to_local(player.global_position), line_col, 1.0 if blocked else 2.0)
		draw_rect(Rect2(-96.0, -76.0, 192.0, 18.0), Color(0.0, 0.0, 0.0, 0.9))
		draw_string(font, Vector2(-96.0, -62.0), L10n.t("ui.boss.aoe_warn", {"sec": "%.1f" % _aoe_timer}), HORIZONTAL_ALIGNMENT_CENTER, 192.0, 11, col)
	elif data.is_boss and _aoe_result_timer > 0.0:
		var font := PixelFontHelper.get_crisp_font()
		draw_rect(Rect2(-64.0, -72.0, 128.0, 16.0), Color(0.0, 0.0, 0.0, 0.85))
		draw_string(font, Vector2(-64.0, -59.0), L10n.t(_aoe_result_text), HORIZONTAL_ALIGNMENT_CENTER, 128.0, 11, Color(1.0, 1.0, 1.0))
	elif data.is_boss and (_intro_timer > 0.0 or _phase_banner_timer > 0.0 or _transform_cutscene_timer > 0.0):
		var font := PixelFontHelper.get_crisp_font()
		var msg := "WARNING!!" if _intro_timer > 0.0 else (L10n.t("ui.boss.phase_transform") if (_transform_cutscene_timer > 0.9) else L10n.t("ui.boss.phase_num", {"phase": boss_phase}))
		draw_rect(Rect2(-64.0, -72.0, 128.0, 16.0), Color(0.0, 0.0, 0.0, 0.85))
		draw_string(font, Vector2(-64.0, -59.0), msg, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 12, Color(1.0, 1.0, 1.0))
