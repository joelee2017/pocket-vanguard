extends CharacterBody2D
## 主角機甲（階段 1：8 方向無慣性移動 + 豆豆機槍提前量射擊 + 依規格朝向）
## 節點原點 = 胸口核心（10x10 Hurtbox 中心）。

signal mecha_changed(mecha_name: String)
signal hp_changed(hp: int, max_hp: int)
signal died

const WEAPONS_SCRIPT := preload("res://scripts/player/player_weapons.gd")
const ULTIMATE_SCRIPT := preload("res://scripts/player/player_ultimate.gd")
const SMOKE_PUFF_SCRIPT := preload("res://scripts/vfx/smoke_puff.gd")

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
var mag_size: int = 24
var reload_time: float = 0.95
var ammo_in_mag: int = 24
var reload_left: float = 0.0

var _cooldown: float = 0.0
var _fire_anim_timer: float = 0.0
var _invuln_timer: float = 0.0
var _dash_timer: float = 0.0
var dash_cooldown_left: float = 0.0
var boost_en: float = 100.0
var boost_max_en: float = 100.0
var is_boosting: bool = false
var _boost_overheat_timer: float = 0.0
var _dash_invuln_cd: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _was_zero_dir: bool = true
var _thruster_tick: int = 0
var ult_duration: float = 2.0
var ult_missile_damage: int = 2
var _overdrive_timer: float = 0.0
var _boost_timer: float = 0.0
var stage_drift: Vector2 = Vector2.ZERO
var _mecha_frames: Array[SpriteFrames] = []
var _weapons: Node
var _ultimate: Node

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
	if not _weapons:
		_weapons = Node.new()
		_weapons.set_script(WEAPONS_SCRIPT)
		add_child(_weapons)
	_weapons.setup(self, p_projectiles, p_vfx, p_battlefield)
	if not _ultimate:
		_ultimate = Node.new()
		_ultimate.set_script(ULTIMATE_SCRIPT)
		add_child(_ultimate)


func grant_special(special_id: StringName) -> void:
	if _weapons:
		_weapons.grant_special(self, special_id)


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
		mag_size = data.mag_size
		reload_time = data.reload_time
		ammo_in_mag = mag_size
		reload_left = 0.0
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

	_dash_invuln_cd = maxf(_dash_invuln_cd - delta, 0.0)
	_boost_overheat_timer = maxf(_boost_overheat_timer - delta, 0.0)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)

	var wants_boost := Input.is_action_pressed("dash") and input_dir != Vector2.ZERO and _boost_overheat_timer <= 0.0 and boost_en > 0.0
	if wants_boost:
		if not is_boosting and _dash_invuln_cd <= 0.0:
			_start_dash(input_dir.normalized())
		is_boosting = true
		boost_en = maxf(0.0, boost_en - delta * 62.0)
		if boost_en <= 0.0:
			is_boosting = false
			_boost_overheat_timer = 0.55
	else:
		is_boosting = false
		if _boost_overheat_timer <= 0.0:
			boost_en = minf(boost_max_en, boost_en + delta * 28.0)
	dash_cooldown_left = 0.0 if (boost_en > 5.0 and _boost_overheat_timer <= 0.0) else ((boost_max_en - boost_en) / 28.0)
	_was_zero_dir = (input_dir == Vector2.ZERO)

	if Input.is_action_just_pressed("ultimate") and _ultimate:
		_ultimate.try_activate(self, projectile_container, vfx_container)

	var ult_active: bool = _ultimate != null and bool(_ultimate.step(delta, self, projectile_container, vfx_container))
	if ult_active:
		sprite.visible = int(_ultimate.active_timer * 16.0) % 2 == 0
	elif _invuln_timer <= 0.0 and not sprite.visible:
		sprite.visible = true
	_overdrive_timer = maxf(_overdrive_timer - delta, 0.0)
	_boost_timer = maxf(_boost_timer - delta, 0.0)

	if _dash_timer > 0.0:
		velocity = _dash_dir * 270.0
	else:
		var spd := move_speed * (1.85 if is_boosting else 1.0) * (1.55 if _boost_timer > 0.0 else 1.0)
		velocity = input_dir * spd + stage_drift
	move_and_slide()
	global_position = global_position.clamp(
		bounds.position + bounds_margin,
		bounds.end - bounds_margin
	)

	_cooldown = maxf(_cooldown - delta, 0.0)
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - delta)
		if reload_left <= 0.0:
			ammo_in_mag = mag_size
	_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - delta, 0.0)
		sprite.visible = int(_invuln_timer * 18.0) % 2 == 0
		if _invuln_timer <= 0.0:
			sprite.visible = true
	if _invuln_timer <= 0.0 and _dash_timer <= 0.0 and not (_ultimate and _ultimate.is_active()) and not hurtbox.get_overlapping_areas().is_empty():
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

	if shooting and _cooldown <= 0.0 and reload_left <= 0.0:
		shoot(target)
		_cooldown = fire_cooldown * (0.7 if _overdrive_timer > 0.0 else 1.0)
		_fire_anim_timer = 0.08
		ammo_in_mag = maxi(0, ammo_in_mag - 1)
		if ammo_in_mag <= 0:
			reload_left = reload_time

	if _dash_timer > 0.0 or is_boosting or input_dir != Vector2.ZERO:
		_thruster_tick += 1
		var rate := 1 if (_dash_timer > 0.0 or is_boosting) else 4
		if _thruster_tick % rate == 0 and vfx_container:
			var puff := Node2D.new()
			puff.set_script(SMOKE_PUFF_SCRIPT)
			puff.max_radius = 3.5 if (_dash_timer > 0.0 or is_boosting) else 2.5
			puff.lifetime = 0.22
			puff.global_position = global_position + Vector2(-facing * 10.0, 12.0)
			var back_dir := _dash_dir if _dash_timer > 0.0 else input_dir
			puff.velocity = -back_dir * 24.0
			vfx_container.add_child(puff)

	_update_visual(_dash_dir if _dash_timer > 0.0 else input_dir)


func shoot(target = null) -> void:
	if _weapons:
		_weapons.shoot_primary(self, target as Node2D, projectile_container, vfx_container)


func trigger_overdrive(duration: float = 8.0) -> void:
	_overdrive_timer = maxf(_overdrive_timer, duration)


func trigger_boost(duration: float = 1.25) -> void:
	_boost_timer = maxf(_boost_timer, duration)


func grant_grace_invuln(duration: float = 0.3) -> void:
	_invuln_timer = maxf(_invuln_timer, duration)


func _start_dash(dir: Vector2) -> void:
	_dash_dir = dir
	_dash_timer = 0.18
	_dash_invuln_cd = 1.0
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"dash", 0.0, 120)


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
	if _invuln_timer > 0.0 or _dash_timer > 0.0 or (_ultimate and _ultimate.is_active()) or hp <= 0:
		return
	take_damage(1)


func take_damage(amount: int) -> void:
	if _invuln_timer > 0.0 or _dash_timer > 0.0 or (_ultimate and _ultimate.is_active()) or hp <= 0:
		return
	hp = maxi(hp - amount, 0)
	_invuln_timer = invuln_duration
	hp_changed.emit(hp, max_hp)
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "stage_hits" in game:
		game.stage_hits += 1
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"hit", 0.0, 80)
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(2, 0.05)
	if hp <= 0:
		died.emit()
