extends Area2D
## 敵方重砲彈（Layer 4: EnemyProjectile）：由重裝履帶戰車發射，速度 102 px/s。

const S0 := Color(1.0, 1.0, 1.0)
const S3 := Color(0.0, 0.0, 0.0)

var direction: Vector2 = Vector2.RIGHT
var speed: float = 102.0
var bounds: Rect2 = Rect2(-48, -48, 1248, 992)


func _ready() -> void:
	body_entered.connect(func(_b: Node2D) -> void: queue_free())


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	if not bounds.has_point(global_position):
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.5, S3)
	draw_circle(Vector2.ZERO, 2.0, S0)
