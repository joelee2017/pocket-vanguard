extends CharacterBody2D
## 主角機甲（階段 1：8 方向無慣性移動 + 豆豆機槍提前量射擊 + 依規格朝向）
## 節點原點 = 胸口核心（10x10 Hurtbox 中心）。

signal mecha_changed(mecha_name: String)
signal hp_changed(hp: int, max_hp: int)
signal died

const PEA_BULLET_SCENE: PackedScene = preload("res://scenes/projectiles/pea_bullet.tscn")
const MISSILE_SCENE: PackedScene = preload("res://scenes/projectiles/homing_missile.tscn")
const FUNNEL_BIT_SCRIPT := preload("res://scripts/funnel_bit.gd")
const EMP_EMITTER_SCRIPT := preload("res://scripts/emp_emitter.gd")
const MUZZLE_FLASH_SCRIPT := preload("res://scripts/vfx/muzzle_flash.gd")
const SMOKE_PUFF_SCRIPT := preload("res://scripts/vfx/smoke_puff.gd")
const RING_SCRIPT := preload("res://scripts/vfx/explosion_ring.gd")
const CLOSE_RANGE_CENTER_DIST: float = 24.0

const DEFAULT_MECHAS: Array[MechaData] = [
	preload("res://data/mechas/scopedog.tres"),
	preload("res://data/mechas/rail_cannon.tres"),
]

## 可切換的機甲資料列表（新增機甲只需加 .tres 到此陣列）
@export var mechas: Array[MechaData] = []
## 移動速度（規格：98 px/s）
@export var move_speed: float = 98.0
## 經驗磁吸半徑（規格：34 px）
@export var pickup_radius: float = 34.0
## 最大裝甲值（規格：5 格）
@export var max_hp: int = 5
## 受擊後無敵保護時間（規格：0.9 秒）
@export var invuln_duration: float = 0.9
## 豆豆機槍射擊冷卻（初期 0.25 秒 = 15 幀 @60FPS，升級可逐步降至 4 幀）
@export var fire_cooldown: float = 0.25
## 豆豆彈速（規格：348 px/s）
@export var bullet_speed: float = 348.0
## 豆豆單發傷害（規格：1）
@export var bullet_damage: int = 1
## 槍口相對於機甲中心的水平/垂直偏移
@export var muzzle_offset: Vector2 = Vector2(15.0, 2.0)

@export var bounds: Rect2 = Rect2(0, 24, 384, 296)
@export var bounds_margin: Vector2 = Vector2(16, 18)

var facing: int = 1  ## 1 = 向右、-1 = 向左
var lock_on: Node
var projectile_container: Node2D
var vfx_container: Node2D
var touch_controls: Control
var mecha_index: int = 1  ## 0=眼鏡狗, 1=雙肩軌道砲
var hp: int = 5
var multi_shot: int = 1
var bullet_pierce: int = 0
var is_rail_beam: bool = false

var _cooldown: float = 0.0
var _fire_anim_timer: float = 0.0
var _invuln_timer: float = 0.0
var _dash_timer: float = 0.0
var dash_cooldown_left: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _was_zero_dir: bool = true
var _thruster_tick: int = 0
var ult_duration: float = 1.8
var ult_missile_damage: int = 1
var _ult_active_timer: float = 0.0
var _ult_wave_timer: float = 0.0
var _ult_wave_index: int = 0
var _overdrive_timer: float = 0.0
var _mecha_frames: Array[SpriteFrames] = []
var _funnel_bit: Node2D
var _emp_emitter: Node2D

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Area2D = $Hurtbox
@onready var missile_pod: Node = $MissilePod


func _ready() -> void:
	add_to_group("player")
	_ensure_extra_actions()
	if mechas.is_empty():
		mechas.assign(DEFAULT_MECHAS)
	for m in mechas:
		_mecha_frames.append(m.build_sprite_frames() if m else sprite.sprite_frames)
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "selected_mecha_index" in game:
		mecha_index = game.selected_mecha_index
	_apply_mecha(mini(mecha_index, _mecha_frames.size() - 1))
	hp = max_hp
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	hp_changed.emit(hp, max_hp)


func _ensure_extra_actions() -> void:
	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("dash", ev)
	if not InputMap.has_action("ultimate"):
		InputMap.add_action("ultimate")
		for k in [KEY_Q, KEY_E]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event("ultimate", ev)


func setup_combat(p_lock_on: Node, p_projectiles: Node2D, p_vfx: Node2D, p_battlefield: Rect2) -> void:
	lock_on = p_lock_on
	projectile_container = p_projectiles
	vfx_container = p_vfx
	bounds = p_battlefield
	if missile_pod:
		missile_pod.player = self
		missile_pod.projectile_container = p_projectiles
		missile_pod.vfx_container = p_vfx
		missile_pod.battlefield = p_battlefield
	if not _funnel_bit:
		_funnel_bit = Node2D.new()
		_funnel_bit.set_script(FUNNEL_BIT_SCRIPT)
		_funnel_bit.top_level = true
		add_child(_funnel_bit)
	_funnel_bit.player = self
	_funnel_bit.projectile_container = p_projectiles
	_funnel_bit.vfx_container = p_vfx
	if not _emp_emitter:
		_emp_emitter = Node2D.new()
		_emp_emitter.set_script(EMP_EMITTER_SCRIPT)
		_emp_emitter.top_level = true
		add_child(_emp_emitter)
	_emp_emitter.player = self


func grant_special(special_id: StringName) -> void:
	match special_id:
		&"twin_pea":
			multi_shot = mini(4, multi_shot + 1)
		&"overdrive_dmg":
			bullet_damage += 1
			if missile_pod:
				missile_pod.missile_damage += 1
			if _funnel_bit:
				_funnel_bit.damage += 1
		&"reactor_core":
			max_hp += 2
			hp = max_hp
			move_speed += 15.0
			hp_changed.emit(hp, max_hp)
		&"funnel_bit":
			if _funnel_bit:
				_funnel_bit.bit_count += 1
		&"emp_pulse":
			if _emp_emitter:
				_emp_emitter.activate_or_upgrade()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		if not _mecha_frames.is_empty():
			_apply_mecha((mecha_index + 1) % _mecha_frames.size())
			get_viewport().set_input_as_handled()


func _apply_mecha(idx: int) -> void:
	mecha_index = idx
	if idx >= 0 and idx < _mecha_frames.size() and _mecha_frames[idx]:
		sprite.sprite_frames = _mecha_frames[idx]
		sprite.play("idle")
	if idx >= 0 and idx < mechas.size() and mechas[idx]:
		var data := mechas[idx]
		move_speed = data.move_speed
		max_hp = data.max_hp
		hp = mini(hp, max_hp) if hp > 0 else max_hp
		muzzle_offset = data.muzzle_offset
		fire_cooldown = data.fire_cooldown
		bullet_damage = data.bullet_damage
		bullet_speed = data.bullet_speed
		bullet_pierce = data.bullet_pierce
		is_rail_beam = data.is_rail_beam
		hp_changed.emit(hp, max_hp)
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "selected_mecha_index" in game:
		game.selected_mecha_index = idx
	mecha_changed.emit(get_mecha_name())


func get_mecha_name() -> String:
	if mecha_index >= 0 and mecha_index < mechas.size() and mechas[mecha_index]:
		return mechas[mecha_index].display_name
	return "MECHA"


func get_mecha_short_name() -> String:
	if mecha_index >= 0 and mecha_index < mechas.size() and mechas[mecha_index]:
		return mechas[mecha_index].short_name
	return "MECHA"


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir == Vector2.ZERO and is_instance_valid(touch_controls) and "move_vector" in touch_controls:
		input_dir = touch_controls.move_vector

	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
	elif input_dir != Vector2.ZERO and dash_cooldown_left <= 0.0:
		if Input.is_action_just_pressed("dash") or (Input.is_action_pressed("dash") and _was_zero_dir):
			_start_dash(input_dir.normalized())
	_was_zero_dir = (input_dir == Vector2.ZERO)

	if Input.is_action_just_pressed("ultimate"):
		_try_ultimate()

	if _ult_active_timer > 0.0:
		_ult_active_timer = maxf(_ult_active_timer - delta, 0.0)
		_ult_wave_timer -= delta
		if _ult_wave_timer <= 0.0:
			_fire_ult_wave()
			_ult_wave_timer = 0.45
		sprite.visible = int(_ult_active_timer * 16.0) % 2 == 0
		if _ult_active_timer <= 0.0 and _invuln_timer <= 0.0:
			sprite.visible = true
	_overdrive_timer = maxf(_overdrive_timer - delta, 0.0)

	if _dash_timer > 0.0:
		velocity = _dash_dir * 290.0
	else:
		velocity = input_dir * move_speed
	move_and_slide()
	global_position = global_position.clamp(
		bounds.position + bounds_margin,
		bounds.end - bounds_margin
	)

	_cooldown = maxf(_cooldown - delta, 0.0)
	_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - delta, 0.0)
		sprite.visible = int(_invuln_timer * 18.0) % 2 == 0
		if _invuln_timer <= 0.0:
			sprite.visible = true
	if _invuln_timer <= 0.0 and _dash_timer <= 0.0 and _ult_active_timer <= 0.0 and not hurtbox.get_overlapping_areas().is_empty():
		_handle_hit(hurtbox.get_overlapping_areas()[0])

	var shooting := Input.is_action_pressed("shoot")
	var target: Node2D = lock_on.current_target if (lock_on and is_instance_valid(lock_on.current_target)) else null

	# 朝向規則（規格 2.3）：開火且有鎖定目標時面向目標 X 軸；未開火或無目標時跟隨移動方向
	if shooting and target:
		var dx := target.global_position.x - global_position.x
		if absf(dx) > 1.0:
			facing = 1 if dx > 0.0 else -1
	elif input_dir.x != 0.0:
		facing = 1 if input_dir.x > 0.0 else -1

	if shooting and _cooldown <= 0.0:
		shoot(target)
		_cooldown = fire_cooldown * (0.7 if _overdrive_timer > 0.0 else 1.0)
		_fire_anim_timer = 0.08

	if _dash_timer > 0.0 or input_dir != Vector2.ZERO:
		_thruster_tick += 1
		var rate := 1 if _dash_timer > 0.0 else 4
		if _thruster_tick % rate == 0 and vfx_container:
			var puff := Node2D.new()
			puff.set_script(SMOKE_PUFF_SCRIPT)
			puff.max_radius = 3.5 if _dash_timer > 0.0 else 2.5
			puff.lifetime = 0.22
			puff.global_position = global_position + Vector2(-facing * 10.0, 12.0)
			var back_dir := _dash_dir if _dash_timer > 0.0 else input_dir
			puff.velocity = -back_dir * 24.0
			vfx_container.add_child(puff)

	_update_visual(_dash_dir if _dash_timer > 0.0 else input_dir)


func shoot(target = null) -> void:
	if not projectile_container:
		return
	var muzzle_pos := global_position + Vector2(muzzle_offset.x * facing, muzzle_offset.y)
	var spawn_pos := muzzle_pos
	var dir := Vector2(facing, 0.0)

	if is_instance_valid(target):
		var dist := global_position.distance_to(target.global_position)
		# 貼臉 (< 24px) 改由機甲中心點發射，防止貼臉打空
		if dist < CLOSE_RANGE_CENTER_DIST:
			spawn_pos = global_position
		var target_vel := Vector2.ZERO
		if "velocity" in target:
			target_vel = target.velocity
		dir = InterceptMath.solve_direction(spawn_pos, bullet_speed, target.global_position, target_vel)

	for i in multi_shot:
		var spread := 0.0
		if multi_shot > 1:
			spread = deg_to_rad((float(i) - float(multi_shot - 1) * 0.5) * 6.0)
		var bullet := PEA_BULLET_SCENE.instantiate() as Area2D
		bullet.direction = dir.rotated(spread)
		bullet.speed = bullet_speed
		bullet.damage = bullet_damage
		bullet.pierce_left = bullet_pierce
		bullet.is_rail_beam = is_rail_beam
		bullet.vfx_container = vfx_container
		bullet.global_position = spawn_pos
		projectile_container.add_child(bullet)

	if vfx_container:
		var flash := Node2D.new()
		flash.set_script(MUZZLE_FLASH_SCRIPT)
		flash.global_position = spawn_pos
		vfx_container.add_child(flash)


func trigger_overdrive(duration: float = 8.0) -> void:
	_overdrive_timer = maxf(_overdrive_timer, duration)


func _start_dash(dir: Vector2) -> void:
	_dash_dir = dir
	_dash_timer = 0.22
	dash_cooldown_left = 2.4


func _try_ultimate() -> void:
	if _ult_active_timer > 0.0:
		return
	var game := get_tree().get_first_node_in_group("game_state")
	if not game or not game.has_method("consume_ult") or not game.consume_ult():
		return
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(2, 0.04)

	# 1. 清除周圍 85px 敵彈並震傷近身敵兵
	var r_sq := 85.0 * 85.0
	for n in get_tree().root.find_children("*", "Area2D", true, false):
		var a := n as Area2D
		if (a.collision_layer & 8) != 0 and a.global_position.distance_squared_to(global_position) <= r_sq:
			a.queue_free()
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			if e.global_position.distance_squared_to(global_position) <= r_sq and e.has_method("take_damage"):
				e.take_damage(2)
	if vfx_container:
		var ring := Node2D.new()
		ring.set_script(RING_SCRIPT)
		ring.radius = 85.0
		ring.duration = 0.28
		ring.global_position = global_position
		vfx_container.add_child(ring)

	# 2. 啟動持續型全彈發射（每 0.45 秒齊射 4 發追蹤飛彈）
	_ult_active_timer = ult_duration
	_ult_wave_index = 0
	_fire_ult_wave()
	_ult_wave_timer = 0.45


func _fire_ult_wave() -> void:
	if not projectile_container:
		return
	var targets := get_tree().get_nodes_in_group("enemies")
	var base_ang: float = (TAU / 8.0) if (_ult_wave_index % 2 == 1) else 0.0
	for i in 4:
		var m := MISSILE_SCENE.instantiate() as Area2D
		m.damage = ult_missile_damage
		m.explosion_radius = 18.0
		m.turn_rate_per_frame = 0.085
		m.global_position = global_position + Vector2(0, -10)
		var ang := base_ang + (TAU / 4.0) * float(i)
		var assigned: Node2D = targets[(i + _ult_wave_index) % targets.size()] as Node2D if not targets.is_empty() else null
		m.setup(Vector2.from_angle(ang), assigned, vfx_container)
		projectile_container.add_child(m)
	_ult_wave_index += 1


func _update_visual(input_dir: Vector2) -> void:
	sprite.flip_h = facing < 0
	var anim: StringName
	if _fire_anim_timer > 0.0 and input_dir == Vector2.ZERO:
		anim = &"fire"
	elif input_dir != Vector2.ZERO:
		anim = &"dash"
	else:
		anim = &"idle"
	if sprite.animation != anim:
		sprite.play(anim)


func _on_hurtbox_area_entered(area: Area2D) -> void:
	_handle_hit(area)


func _handle_hit(area: Area2D) -> void:
	# 如果是敵方砲彈（Layer 4 = bit 8），撞上時先銷毀砲彈
	if (area.collision_layer & 8) != 0:
		area.queue_free()
	if _invuln_timer > 0.0 or _dash_timer > 0.0 or hp <= 0:
		return
	take_damage(1)


func take_damage(amount: int) -> void:
	if _invuln_timer > 0.0 or _dash_timer > 0.0 or hp <= 0:
		return
	hp = maxi(hp - amount, 0)
	_invuln_timer = invuln_duration
	hp_changed.emit(hp, max_hp)
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(2, 0.05)
	if hp <= 0:
		died.emit()
