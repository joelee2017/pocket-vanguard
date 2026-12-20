extends Area2D
## 豆豆機槍彈丸（Pea-Gun）：彈速 348 px/s，附帶 3 節漸縮點狀殘影。

const HIT_SPARK_SCRIPT := preload("res://scripts/vfx/hit_spark.gd")

const S0 := Color(1.0, 1.0, 1.0)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)
const TRAIL_COUNT: int = 3

var direction: Vector2 = Vector2.RIGHT
var speed: float = 348.0
var damage: int = 1
var pierce_left: int = 0  ## 剩餘可穿透敵人數（0 = 命中即消）
var is_rail_beam: bool = false
var vfx_container: Node2D
var bounds: Rect2 = Rect2(-48, -48, 1248, 992)

var _trail: Array[Vector2] = []
var _hit_ids: Array[int] = []


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	if is_rail_beam and has_node("Sprite"):
		$Sprite.visible = false


func _physics_process(delta: float) -> void:
	_trail.push_front(global_position)
	if _trail.size() > TRAIL_COUNT:
		_trail.resize(TRAIL_COUNT)

	global_position += direction * speed * delta
	queue_redraw()

	if not bounds.has_point(global_position):
		queue_free()


func _draw() -> void:
	if is_rail_beam:
		var back := -direction.normalized()
		draw_line(back * 10.0, direction.normalized() * 4.0, S3, 4.0)
		draw_line(back * 9.0, direction.normalized() * 3.0, S0, 2.0)
		return
	# 3 節漸縮點狀殘影（越遠越小、越暗）
	for i in _trail.size():
		var local_p := to_local(_trail[i])
		var size := 3.0 - float(i) * 0.8
		var col := S0 if i == 0 else S2
		draw_rect(Rect2(local_p - Vector2(size * 0.5, size * 0.5), Vector2(size, size)), col)


func _on_body_entered(_body: Node2D) -> void:
	_spawn_spark_and_free()


func _on_area_entered(area: Area2D) -> void:
	var owner_node := area.get_parent()
	if owner_node:
		var oid := owner_node.get_instance_id()
		if oid in _hit_ids:
			return
		_hit_ids.append(oid)
		if owner_node.has_method("take_damage"):
			var dealt := damage
			if not is_rail_beam and "data" in owner_node and owner_node.data and owner_node.data.is_boss:
				dealt = maxi(1, int(floorf(float(damage) * 0.5)))
			owner_node.take_damage(dealt)

	if pierce_left > 0:
		pierce_left -= 1
		_spawn_spark_only()
	else:
		_spawn_spark_and_free()


func _spawn_spark_only() -> void:
	if vfx_container:
		var spark := Node2D.new()
		spark.set_script(HIT_SPARK_SCRIPT)
		spark.global_position = global_position
		vfx_container.add_child(spark)


func _spawn_spark_and_free() -> void:
	_spawn_spark_only()
	queue_free()
