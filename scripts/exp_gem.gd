extends Node2D
## 經驗能量核心結晶：掉落時微彈開，進入玩家磁吸半徑後加速飛向機甲並被吸收。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S3 := Color(0.0, 0.0, 0.0)

var exp_value: int = 2
var player: Node2D
var battlefield: Rect2 = Rect2(0, 24, 384, 296)

var _scatter_vel: Vector2 = Vector2.ZERO
var _magnetized: bool = false
var _magnet_speed: float = 110.0
var _age: float = 0.0


func _ready() -> void:
	add_to_group("exp_gems")


func magnetize() -> void:
	_magnetized = true
	_magnet_speed = maxf(_magnet_speed, 220.0)


func setup(p_player: Node2D, p_exp: int, p_battlefield: Rect2) -> void:
	player = p_player
	exp_value = p_exp
	battlefield = p_battlefield
	var angle := randf() * TAU
	_scatter_vel = Vector2.from_angle(angle) * randf_range(28.0, 56.0)


func _physics_process(delta: float) -> void:
	_age += delta
	if _scatter_vel.length_squared() > 1.0:
		global_position += _scatter_vel * delta
		_scatter_vel = _scatter_vel.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))
		global_position = global_position.clamp(battlefield.position + Vector2(6, 6), battlefield.end - Vector2(6, 6))

	if is_instance_valid(player):
		var pickup_r: float = player.pickup_radius if "pickup_radius" in player else 34.0
		var to_player := player.global_position - global_position
		var dist := to_player.length()
		if dist <= pickup_r:
			_magnetized = true
		if _magnetized:
			_magnet_speed = minf(_magnet_speed + 420.0 * delta, 320.0)
			if dist <= 8.0 or _magnet_speed * delta >= dist:
				_collect()
				return
			global_position += (to_player / dist) * _magnet_speed * delta

	queue_redraw()


func _collect() -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"pickup", -3.0, 60)
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.add_exp(exp_value)
	queue_free()


func _draw() -> void:
	# 4 色階菱形結晶（閃爍亮芯）
	var pulse := int(_age * 8.0) % 2 == 0
	var inner := S0 if pulse else S1
	var outer_pts := PackedVector2Array([Vector2(0, -4), Vector2(3, 0), Vector2(0, 4), Vector2(-3, 0)])
	var inner_pts := PackedVector2Array([Vector2(0, -2.5), Vector2(2, 0), Vector2(0, 2.5), Vector2(-2, 0)])
	draw_colored_polygon(outer_pts, S3)
	draw_colored_polygon(inner_pts, inner)
