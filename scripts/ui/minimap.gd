extends Control
## 左上角戰術雷達小地圖（72x56 = 1152x896 的 1/16 比例）：顯示掩體、視野框、主角、敵兵、Boss 與空投箱。

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0, 0.72)
const S3_SOLID := Color(0.0, 0.0, 0.0, 1.0)

const MAP_ORIGIN := Vector2(6.0, 28.0)
const MAP_SIZE := Vector2(72.0, 56.0)
const SCALE_INV: float = 1.0 / 16.0

var player: Node2D
var enemies_container: Node2D
var drops_container: Node2D
var obstacle_rects: Array[Rect2] = []
var view_rect: Rect2 = Rect2(0, 0, 384, 296)
var wave_director: Node
var block_display: Callable

var _age: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var blocked: bool = block_display.is_valid() and bool(block_display.call())
	visible = not blocked
	if visible:
		_age += delta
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

	# 小地圖下方：總生存時間 ＋ 下一波 / Boss 倒數
	var game := get_tree().get_first_node_in_group("game_state")
	var t_sec: float = game.elapsed_time if game else 0.0
	var total_i := maxi(0, int(t_sec))
	var time_str := "%02d:%02d" % [int(total_i / 60), total_i % 60]
	var font := PixelFontHelper.get_crisp_font()
	var ty := MAP_ORIGIN.y + MAP_SIZE.y + 3.0
	var panel_w := 112.0
	var panel_h := 56.0
	draw_rect(Rect2(MAP_ORIGIN.x - 1.0, ty, panel_w, panel_h), S3_SOLID)
	draw_rect(Rect2(MAP_ORIGIN.x - 1.0, ty, panel_w, panel_h), S1, false, 1.0)
	draw_string(font, Vector2(MAP_ORIGIN.x + 3.0, ty + 12.0), L10n.t("ui.minimap.time", {"time": time_str}), HORIZONTAL_ALIGNMENT_LEFT, panel_w - 6.0, 11, S0)

	if is_instance_valid(wave_director) and wave_director.has_method("get_time_to_next_wave"):
		var rem: int = ceili(float(wave_director.get_time_to_next_wave()))
		var next_boss: bool = bool(wave_director.is_next_wave_boss())
		var wave_str := L10n.t("ui.minimap.boss_in", {"sec": "%02d" % rem}) if (next_boss and rem <= 6) else L10n.t("ui.minimap.next_wave", {"sec": "%02d" % rem})
		var w_col := S0 if (not next_boss or rem > 6 or blink) else S1
		draw_string(font, Vector2(MAP_ORIGIN.x + 3.0, ty + 25.0), wave_str, HORIZONTAL_ALIGNMENT_LEFT, panel_w - 6.0, 11, w_col)

	var dash_cd: float = player.dash_cooldown_left if (is_instance_valid(player) and "dash_cooldown_left" in player) else 0.0
	var dash_str := L10n.t("ui.minimap.dash_ready") if dash_cd <= 0.05 else L10n.t("ui.minimap.dash_cd", {"sec": "%.1f" % dash_cd})
	var d_col := S0 if dash_cd <= 0.05 else S1
	draw_string(font, Vector2(MAP_ORIGIN.x + 3.0, ty + 38.0), dash_str, HORIZONTAL_ALIGNMENT_LEFT, panel_w - 6.0, 11, d_col)

	var ult_cd: float = game.ult_cooldown_left if (game and "ult_cooldown_left" in game) else 0.0
	var ult_str := L10n.t("ui.minimap.ult_ready") if ult_cd <= 0.05 else L10n.t("ui.minimap.ult_cd", {"sec": "%.1f" % ult_cd})
	var u_col := S0 if (ult_cd <= 0.05 and blink) else (S0 if ult_cd <= 0.05 else S1)
	draw_string(font, Vector2(MAP_ORIGIN.x + 3.0, ty + 51.0), ult_str, HORIZONTAL_ALIGNMENT_LEFT, panel_w - 6.0, 11, u_col)
