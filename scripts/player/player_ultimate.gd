extends Node
## 主角全彈爆發系統（Q/E）：無敵狀態、開場消彈震波與持續 4 向追蹤飛彈齊射。

const MISSILE_SCENE: PackedScene = preload("res://scenes/projectiles/homing_missile.tscn")
const RING_SCRIPT := preload("res://scripts/vfx/explosion_ring.gd")

var active_timer: float = 0.0
var _wave_timer: float = 0.0
var _wave_index: int = 0


func is_active() -> bool:
	return active_timer > 0.0


func try_activate(player: Node2D, projectile_container: Node2D, vfx_container: Node2D) -> bool:
	if active_timer > 0.0:
		return false
	var game := get_tree().get_first_node_in_group("game_state")
	if not game or not game.has_method("consume_ult") or not game.consume_ult():
		return false

	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"ultimate", 1.0, 200)
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("flash_invert"):
		pal.flash_invert(2, 0.04)

	# 1. 清除周圍 130px 敵彈並震傷近身敵兵
	var r_sq := 130.0 * 130.0
	for n in get_tree().root.find_children("*", "Area2D", true, false):
		var a := n as Area2D
		if (a.collision_layer & 8) != 0 and a.global_position.distance_squared_to(player.global_position) <= r_sq:
			a.queue_free()
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			if e.global_position.distance_squared_to(player.global_position) <= r_sq and e.has_method("take_damage"):
				e.take_damage(8)
	if vfx_container:
		var ring := Node2D.new()
		ring.set_script(RING_SCRIPT)
		ring.radius = 130.0
		ring.duration = 0.32
		ring.global_position = player.global_position
		vfx_container.add_child(ring)

	# 2. 啟動持續型全彈發射（每 0.32 秒齊射 6 發高傷追蹤飛彈）
	var dur: float = player.ult_duration if "ult_duration" in player else 2.0
	active_timer = dur
	_wave_index = 0
	_fire_wave(player, projectile_container, vfx_container)
	_wave_timer = 0.32
	return true


func step(delta: float, player: Node2D, projectile_container: Node2D, vfx_container: Node2D) -> bool:
	if active_timer <= 0.0:
		return false
	active_timer = maxf(active_timer - delta, 0.0)
	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_fire_wave(player, projectile_container, vfx_container)
		_wave_timer = 0.32
	return true


func _fire_wave(player: Node2D, projectile_container: Node2D, vfx_container: Node2D) -> void:
	if not projectile_container:
		return
	var targets := get_tree().get_nodes_in_group("enemies")
	var base_ang: float = (TAU / 12.0) if (_wave_index % 2 == 1) else 0.0
	var dmg: int = player.ult_missile_damage if "ult_missile_damage" in player else 3
	for i in 6:
		var m := MISSILE_SCENE.instantiate() as Area2D
		m.damage = dmg
		m.explosion_radius = 24.0
		m.turn_rate_per_frame = 0.11
		m.global_position = player.global_position + Vector2(0, -10)
		var ang := base_ang + (TAU / 6.0) * float(i)
		var assigned: Node2D = targets[(i + _wave_index) % targets.size()] as Node2D if not targets.is_empty() else null
		m.setup(Vector2.from_angle(ang), assigned, vfx_container)
		projectile_container.add_child(m)
	_wave_index += 1
