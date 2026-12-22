extends Control
## 左上角戰術雷達小地圖（56x44 半透明）：顯示掩體、視野框、主角、敵兵、Boss 與空投箱。

const S0 := Color(1.0, 1.0, 1.0, 0.9)
const S1 := Color(0.66, 0.66, 0.66, 0.85)
const S2 := Color(0.33, 0.33, 0.33, 0.75)
const S3 := Color(0.0, 0.0, 0.0, 0.48)

const MAP_ORIGIN := Vector2(6.0, 28.0)
const MAP_SIZE := Vector2(56.0, 44.0)
const SCALE_INV: float = 56.0 / 1152.0

var player: Node2D
var enemies_container: Node2D
var drops_container: Node2D
var obstacle_rects: Array[Rect2] = []
var view_rect: Rect2 = Rect2(0, 0, 384, 296)
var wave_director: Node
var block_display: Callable

var _age: float = 0.0
var _redraw_acc: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var blocked: bool = block_display.is_valid() and bool(block_display.call())
	visible = not blocked
	if visible:
		_age += delta
		_redraw_acc += delta
		if _redraw_acc >= 0.04:
			_redraw_acc = 0.0
			queue_redraw()


func _draw() -> void:
	if not visible:
		return
	# 半透明黑底 + 外框
	draw_rect(Rect2(MAP_ORIGIN, MAP_SIZE), S3)
	draw_rect(Rect2(MAP_ORIGIN - Vector2(1, 1), MAP_SIZE + Vector2(2, 2)), S1, false, 1.0)

	# 掩體方塊
	for rect in obstacle_rects:
		var r := Rect2(MAP_ORIGIN + rect.position * SCALE_INV, rect.size * SCALE_INV)
		draw_rect(r, S2)

	# 攝影機可視框
	var vr := Rect2(MAP_ORIGIN + view_rect.position * SCALE_INV, view_rect.size * SCALE_INV)
	draw_rect(vr, S1, false, 1.0)

	# 敵兵與 Boss
	var blink := int(_age * 8.0) % 2 == 0
	if is_instance_valid(enemies_container):
		for child in enemies_container.get_children():
			var e := child as Node2D
			if not is_instance_valid(e):
				continue
			var mp := MAP_ORIGIN + e.global_position * SCALE_INV
			var is_boss: bool = ("data" in e and e.data and "is_boss" in e.data and e.data.is_boss)
			var is_turret: bool = ("data" in e and e.data and e.data.behavior == EnemyData.Behavior.TURRET)
			if is_boss:
				draw_rect(Rect2(mp - Vector2(2, 2), Vector2(4, 4)), S0 if blink else S1)
			elif is_turret:
				draw_rect(Rect2(mp - Vector2(1.5, 1.5), Vector2(3, 3)), S0)
				draw_rect(Rect2(mp - Vector2(0.5, 0.5), Vector2(1, 1)), S3)
			else:
				draw_rect(Rect2(mp - Vector2(1, 1), Vector2(2, 2)), S1)

	# 特殊武裝空投箱（閃爍十字）
	if is_instance_valid(drops_container):
		for child in drops_container.get_children():
			var d := child as Node2D
			if is_instance_valid(d) and d.has_signal("collected"):
				var dp := MAP_ORIGIN + d.global_position * SCALE_INV
				var c := S0 if blink else S1
				draw_line(dp + Vector2(-3, 0), dp + Vector2(3, 0), c, 1.0)
				draw_line(dp + Vector2(0, -3), dp + Vector2(0, 3), c, 1.0)

	# 空投補給佔領圈（閃爍方框）
	for node in get_tree().get_nodes_in_group("supply_drops"):
		var sd := node as Node2D
		if is_instance_valid(sd):
			var sp := MAP_ORIGIN + sd.global_position * SCALE_INV
			var sc := S0 if blink else S1
			draw_rect(Rect2(sp - Vector2(2.5, 2.5), Vector2(5, 5)), sc, false, 1.0)
			draw_rect(Rect2(sp - Vector2(0.5, 0.5), Vector2(1, 1)), S0)

	# 戰役撤離傳送點（閃爍菱形）
	for node in get_tree().get_nodes_in_group("stage_exits"):
		var ex := node as Node2D
		if is_instance_valid(ex):
			var ep := MAP_ORIGIN + ex.global_position * SCALE_INV
			var ec := S0 if blink else S1
			draw_line(ep + Vector2(0, -3.5), ep + Vector2(3.5, 0), ec, 1.5)
			draw_line(ep + Vector2(3.5, 0), ep + Vector2(0, 3.5), ec, 1.5)
			draw_line(ep + Vector2(0, 3.5), ep + Vector2(-3.5, 0), ec, 1.5)
			draw_line(ep + Vector2(-3.5, 0), ep + Vector2(0, -3.5), ec, 1.5)

	# 主角亮點
	if is_instance_valid(player):
		var pp := MAP_ORIGIN + player.global_position * SCALE_INV
		draw_rect(Rect2(pp - Vector2(1.5, 1.5), Vector2(3, 3)), S0)
