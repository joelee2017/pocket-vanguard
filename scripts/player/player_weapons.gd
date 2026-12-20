extends Node
## 主角武器系統：豆豆機槍提前量射擊、浮遊砲、電磁脈衝護盾與 Boss 超限強化套用。

const PEA_BULLET_SCENE: PackedScene = preload("res://scenes/projectiles/pea_bullet.tscn")
const FUNNEL_BIT_SCRIPT := preload("res://scripts/funnel_bit.gd")
const EMP_EMITTER_SCRIPT := preload("res://scripts/emp_emitter.gd")
const MUZZLE_FLASH_SCRIPT := preload("res://scripts/vfx/muzzle_flash.gd")
const CLOSE_RANGE_CENTER_DIST: float = 24.0

var funnel_bit: Node2D
var emp_emitter: Node2D


func setup(player: Node2D, p_projectiles: Node2D, p_vfx: Node2D, p_battlefield: Rect2) -> void:
	var pod := player.get_node_or_null("MissilePod")
	if pod:
		pod.player = player
		pod.projectile_container = p_projectiles
		pod.vfx_container = p_vfx
		pod.battlefield = p_battlefield
	if not funnel_bit:
		funnel_bit = Node2D.new()
		funnel_bit.set_script(FUNNEL_BIT_SCRIPT)
		funnel_bit.top_level = true
		player.add_child(funnel_bit)
	funnel_bit.player = player
	funnel_bit.projectile_container = p_projectiles
	funnel_bit.vfx_container = p_vfx
	if not emp_emitter:
		emp_emitter = Node2D.new()
		emp_emitter.set_script(EMP_EMITTER_SCRIPT)
		emp_emitter.top_level = true
		player.add_child(emp_emitter)
	emp_emitter.player = player


func shoot_primary(player: Node2D, target: Node2D, projectile_container: Node2D, vfx_container: Node2D) -> void:
	if not projectile_container:
		return
	var facing: int = player.facing
	var muzzle_pos := player.global_position + Vector2(player.muzzle_offset.x * facing, player.muzzle_offset.y)
	var spawn_pos := muzzle_pos
	var dir := Vector2(facing, 0.0)

	if is_instance_valid(target):
		var dist := player.global_position.distance_to(target.global_position)
		if dist < CLOSE_RANGE_CENTER_DIST:
			spawn_pos = player.global_position
		var target_vel := Vector2.ZERO
		if "velocity" in target:
			target_vel = target.velocity
		dir = InterceptMath.solve_direction(spawn_pos, player.bullet_speed, target.global_position, target_vel)

	var count: int = player.multi_shot
	for i in count:
		var spread := 0.0
		if count > 1:
			spread = deg_to_rad((float(i) - float(count - 1) * 0.5) * 6.0)
		var bullet := PEA_BULLET_SCENE.instantiate() as Area2D
		bullet.direction = dir.rotated(spread)
		bullet.speed = player.bullet_speed
		bullet.damage = player.bullet_damage
		bullet.pierce_left = player.bullet_pierce
		bullet.is_rail_beam = player.is_rail_beam
		bullet.vfx_container = vfx_container
		bullet.global_position = spawn_pos
		projectile_container.add_child(bullet)

	if vfx_container:
		var flash := Node2D.new()
		flash.set_script(MUZZLE_FLASH_SCRIPT)
		flash.global_position = spawn_pos
		vfx_container.add_child(flash)
	var sfx := player.get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"shoot", -4.0, 55)


func grant_special(player: Node, special_id: StringName) -> void:
	var pod := player.get_node_or_null("MissilePod")
	match special_id:
		&"twin_pea":
			player.multi_shot = mini(4, player.multi_shot + 1)
		&"overdrive_dmg":
			player.bullet_damage += 1
			player.ult_missile_damage += 1
			if pod:
				pod.missile_damage += 1
			if funnel_bit:
				funnel_bit.damage += 1
		&"reactor_core":
			player.max_hp += 2
			player.hp = player.max_hp
			player.move_speed += 15.0
			player.hp_changed.emit(player.hp, player.max_hp)
		&"funnel_bit":
			if funnel_bit:
				funnel_bit.bit_count += 1
		&"emp_pulse":
			if emp_emitter:
				emp_emitter.activate_or_upgrade()
