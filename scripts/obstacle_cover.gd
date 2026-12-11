extends StaticBody2D
## 基地戰術掩體（Layer 6: Obstacle）：阻擋主角、敵兵與敵我子彈；追蹤飛彈可從上方飛越。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var box_size: Vector2 = Vector2(48, 32)
var world_rect: Rect2 = Rect2()


func setup(center_pos: Vector2, p_size: Vector2) -> void:
	box_size = p_size
	global_position = center_pos
	world_rect = Rect2(center_pos - p_size * 0.5, p_size)
	collision_layer = 32  # Layer 6
	collision_mask = 0

	var shape_node := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = p_size
	shape_node.shape = rect
	add_child(shape_node)
	queue_redraw()


func _draw() -> void:
	var half := box_size * 0.5
	var full := Rect2(-half, box_size)
	# 外框 + 本體
	draw_rect(full, S3)
	draw_rect(Rect2(-half + Vector2(1, 1), box_size - Vector2(2, 2)), S2)
	# 頂面立體裝甲板（受光面）
	var top_h := box_size.y - 8.0
	draw_rect(Rect2(-half + Vector2(2, 2), Vector2(box_size.x - 4.0, top_h)), S1)
	draw_line(-half + Vector2(2, 2), Vector2(half.x - 2, -half.y + 2), S0, 1.0)
	draw_line(-half + Vector2(2, 2), Vector2(-half.x + 2, -half.y + 2 + top_h), S0, 1.0)
	# 裝甲加強肋線與角釘
	draw_line(Vector2(-half.x + 5, -half.y + 5), Vector2(half.x - 5, -half.y + top_h - 1), S2, 1.0)
	draw_line(Vector2(half.x - 5, -half.y + 5), Vector2(-half.x + 5, -half.y + top_h - 1), S2, 1.0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p := Vector2(sx * (half.x - 4), sy * (half.y - 4) - (2.0 if sy > 0 else 0.0))
			draw_rect(Rect2(p, Vector2(1.5, 1.5)), S3)
