extends Node2D
## 階段 1 臨時移動測試靶：直線水平或垂直來回移動，驗證提前量命中率與目標黏滯鎖定。

signal destroyed(target_node: Node2D)

@export var max_hp: int = 4
@export var move_velocity: Vector2 = Vector2(59.0, 0.0)
@export var patrol_bounds: Rect2 = Rect2(24, 44, 336, 256)

var velocity: Vector2 = Vector2.ZERO
var hp: int = 4
var _alive: bool = true
var _flash_timer: float = 0.0

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	velocity = move_velocity


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	global_position += velocity * delta
	if global_position.x < patrol_bounds.position.x:
		global_position.x = patrol_bounds.position.x
		velocity.x = absf(velocity.x)
	elif global_position.x > patrol_bounds.end.x:
		global_position.x = patrol_bounds.end.x
		velocity.x = -absf(velocity.x)
	if global_position.y < patrol_bounds.position.y:
		global_position.y = patrol_bounds.position.y
		velocity.y = absf(velocity.y)
	elif global_position.y > patrol_bounds.end.y:
		global_position.y = patrol_bounds.end.y
		velocity.y = -absf(velocity.y)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		sprite.modulate = Color(2.0, 2.0, 2.0) if _flash_timer > 0.0 else Color.WHITE


func take_damage(amount: int) -> void:
	if not _alive:
		return
	hp -= amount
	_flash_timer = 0.07
	if hp <= 0:
		_alive = false
		remove_from_group("enemies")
		destroyed.emit(self)
		queue_free()


func is_alive() -> bool:
	return _alive
