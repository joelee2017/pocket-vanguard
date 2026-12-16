extends StaticBody2D
## 基地戰術掩體（Layer 6: Obstacle）：阻擋主角、敵兵與敵我子彈；追蹤飛彈可從上方飛越。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var box_size: Vector2 = Vector2(48, 32)
var world_rect: Rect2 = Rect2()
var style: int = 0
var scroll_velocity: Vector2 = Vector2.ZERO
var max_y: float = 960.0


func _physics_process(delta: float) -> void:
	if scroll_velocity != Vector2.ZERO:
		global_position += scroll_velocity * delta
		world_rect = Rect2(global_position - box_size * 0.5, box_size)
		if global_position.y > max_y:
			queue_free()


func setup(center_pos: Vector2, p_size: Vector2, p_style: int = 0) -> void:
	box_size = p_size
	style = p_style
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
	if style == 1:
		# 焦土工業廢墟斷牆：深色底 + 底部黃黑警示斜紋 + 破損裂痕
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(1, 1), box_size - Vector2(2, 2)), S2)
		var top_h := maxf(8.0, box_size.y - 10.0)
		draw_rect(Rect2(-half + Vector2(2, 2), Vector2(box_size.x - 4.0, top_h)), S1)
		# 底部警示斜紋帶
		var stripe_y := -half.y + top_h + 2.0
		var x_cur := -half.x + 3.0
		while x_cur < half.x - 6.0:
			draw_line(Vector2(x_cur, stripe_y), Vector2(x_cur + 5.0, half.y - 2.0), S0, 1.5)
			x_cur += 10.0
		# 破損裂紋
		draw_line(Vector2(-half.x + 6, -half.y + 4), Vector2(-half.x + 12, -half.y + 10), S3, 1.5)
		draw_line(Vector2(half.x - 8, -half.y + 3), Vector2(half.x - 14, -half.y + 9), S3, 1.5)
	elif style == 2:
		# 軌道要塞能量護牆：黑曜石裝甲 + 高對比亮框 + 中央能量導管
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(2, 2), box_size - Vector2(4, 4)), S2)
		draw_rect(Rect2(-half + Vector2(2, 2), box_size - Vector2(4, 4)), S0, false, 1.0)
		if box_size.x >= box_size.y:
			draw_line(Vector2(-half.x + 6, 0), Vector2(half.x - 6, 0), S0, 2.0)
		elif style == 4:
		# 艦載渦輪散熱塔 / 通訊塔（Stage 3 固定設施）
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(2, 2), box_size - Vector2(4, 4)), S2)
		draw_rect(Rect2(-half + Vector2(3, 3), box_size - Vector2(6, 6)), S1, false, 1.0)
		var y_fin := -half.y + 8.0
		while y_fin < half.y - 8.0:
			draw_line(Vector2(-half.x + 5, y_fin), Vector2(half.x - 5, y_fin), S3, 2.0)
			y_fin += 7.0
		draw_circle(Vector2(0, -half.y + 6.0), 2.5, S0)
		draw_circle(Vector2(0, half.y - 6.0), 2.5, S0)
	else:
			draw_line(Vector2(0, -half.y + 6), Vector2(0, half.y - 6), S0, 2.0)
	elif style == 3:
		# 高空強襲貨櫃路障：銀灰裝甲貨櫃 + 亮白方向箭頭
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(2, 2), box_size - Vector2(4, 4)), S1)
		draw_rect(Rect2(-half + Vector2(4, 4), box_size - Vector2(8, 8)), S2)
		draw_line(Vector2(-half.x + 4, 0), Vector2(half.x - 4, 0), S0, 2.0)
	elif style == 4:
		# 艦載渦輪散熱塔 / 通訊塔（Stage 3 固定設施）
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(2, 2), box_size - Vector2(4, 4)), S2)
		draw_rect(Rect2(-half + Vector2(3, 3), box_size - Vector2(6, 6)), S1, false, 1.0)
		var y_fin := -half.y + 8.0
		while y_fin < half.y - 8.0:
			draw_line(Vector2(-half.x + 5, y_fin), Vector2(half.x - 5, y_fin), S3, 2.0)
			y_fin += 7.0
		draw_circle(Vector2(0, -half.y + 6.0), 2.5, S0)
		draw_circle(Vector2(0, half.y - 6.0), 2.5, S0)
	else:
		# 前線基地裝甲箱
		draw_rect(full, S3)
		draw_rect(Rect2(-half + Vector2(1, 1), box_size - Vector2(2, 2)), S2)
		var top_h := box_size.y - 8.0
		draw_rect(Rect2(-half + Vector2(2, 2), Vector2(box_size.x - 4.0, top_h)), S1)
		draw_line(-half + Vector2(2, 2), Vector2(half.x - 2, -half.y + 2), S0, 1.0)
		draw_line(-half + Vector2(2, 2), Vector2(-half.x + 2, -half.y + 2 + top_h), S0, 1.0)
		draw_line(Vector2(-half.x + 5, -half.y + 5), Vector2(half.x - 5, -half.y + top_h - 1), S2, 1.0)
		draw_line(Vector2(half.x - 5, -half.y + 5), Vector2(-half.x + 5, -half.y + top_h - 1), S2, 1.0)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var p := Vector2(sx * (half.x - 4), sy * (half.y - 4) - (2.0 if sy > 0 else 0.0))
				draw_rect(Rect2(p, Vector2(1.5, 1.5)), S3)
