extends TileMapLayer
## 大型基地戰場（1152x896 = 72x56 格 16px 地磚）：自動配置鋼板、維修板、散熱格柵、警示邊帶與基地圍牆線。

const COLS: int = 72
const ROWS: int = 56
const TILE_PX: int = 16
const WORLD_RECT := Rect2(0, 0, COLS * TILE_PX, ROWS * TILE_PX)

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var floor_style: int = 0
var scroll_speed: Vector2 = Vector2.ZERO
var _scroll_offset: Vector2 = Vector2.ZERO


func set_floor_style(style: int, p_scroll_speed: Vector2 = Vector2.ZERO) -> void:
	floor_style = style
	scroll_speed = p_scroll_speed
	_scroll_offset = Vector2.ZERO
	_populate_floor()
	queue_redraw()


func _process(delta: float) -> void:
	if scroll_speed != Vector2.ZERO:
		_scroll_offset.x = fposmod(_scroll_offset.x + scroll_speed.x * delta, 128.0)
		_scroll_offset.y = fposmod(_scroll_offset.y + scroll_speed.y * delta, 128.0)
		queue_redraw()


func _ready() -> void:
	position = Vector2.ZERO
	# 降低地板與格線對比度，讓最深色 S3 專屬於機體、敵兵與子彈輪廓
	RenderingServer.set_default_clear_color(Color(0.66, 0.66, 0.66, 1.0))
	modulate = Color(1.0, 1.0, 1.0, 0.58)
	tile_set = _build_tileset()
	_populate_floor()
	queue_redraw()


func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	return ImageTexture.create_from_image(img) if img else null


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	var paths := [
		"res://art/placeholder/floor_tile.png",
		"res://art/placeholder/floor_vent.png",
		"res://art/placeholder/floor_hazard.png",
		"res://art/placeholder/floor_panel.png",
	]
	for i in paths.size():
		var src := TileSetAtlasSource.new()
		src.texture = _load_tex(paths[i])
		src.texture_region_size = Vector2i(TILE_PX, TILE_PX)
		src.create_tile(Vector2i.ZERO)
		ts.add_source(src, i)
	return ts


func _populate_floor() -> void:
	clear()
	for y in ROWS:
		for x in COLS:
			var tile_id := 0  # 預設基本鋼板
			if x == 0 or x == COLS - 1 or y == 0 or y == ROWS - 1:
				tile_id = 2  # 最外圈警示斜紋邊界
			elif floor_style == 1:
				# 工業廢墟：水平輸送帶通道 ＋ 密集散熱格柵 ＋ 零星警示板
				if (y >= 13 and y <= 15) or (y >= 40 and y <= 42):
					tile_id = 2 if (x % 4 == 0) else 3
				elif (x % 8 >= 3 and x % 8 <= 4) and (y % 8 >= 3 and y % 8 <= 4):
					tile_id = 1
				elif (x * 11 + y * 5) % 19 == 0:
					tile_id = 3
			elif floor_style == 2:
				# 要塞核心：同心反應爐棋盤陣列 ＋ 高密度能量導管
				var dx := absi(x - COLS / 2)
				var dy := absi(y - ROWS / 2)
				if (dx == 14 and dy <= 14) or (dy == 14 and dx <= 14):
					tile_id = 2
				elif (x + y) % 4 == 0:
					tile_id = 3
				elif dx % 6 == 0 and dy % 6 == 0:
					tile_id = 1
			elif floor_style == 3:
				# 高空強襲輸送艦甲板：中央寬闊飛行跑道 + 兩側護欄警示帶
				if x == 16 or x == COLS - 17:
					tile_id = 2
				elif x < 16 or x > COLS - 17:
					tile_id = 1
				elif x >= 35 and x <= 36 and (y % 4 != 0):
					tile_id = 3
			else:
				if (x >= 34 and x <= 37) or (y >= 26 and y <= 29):
					# 中央十字戰術通道
					tile_id = 3 if (x + y) % 2 == 0 else 0
				elif (x % 12 >= 4 and x % 12 <= 5) and (y % 10 >= 3 and y % 10 <= 4):
					tile_id = 1  # 規律基地散熱格柵
				elif (x * 7 + y * 13) % 29 == 0:
					tile_id = 3  # 零星維修蓋板
			set_cell(Vector2i(x, y), tile_id, Vector2i.ZERO)


func _draw() -> void:
	var c := WORLD_RECT.get_center()
	if floor_style == 0:
		# 前線補給基地：中央大型機甲整備坪圓環 + 導引線 + H 停機標記
		draw_arc(c, 74.0, 0.0, TAU, 36, S2, 3.0)
		draw_arc(c, 64.0, 0.0, TAU, 36, S3, 1.5)
		for i in 4:
			var d := Vector2.from_angle(float(i) * PI * 0.5)
			draw_line(c + d * 78.0, c + d * 136.0, S2, 2.0)
		draw_line(c + Vector2(-14, -18), c + Vector2(-14, 18), S2, 3.0)
		draw_line(c + Vector2(14, -18), c + Vector2(14, 18), S2, 3.0)
		draw_line(c + Vector2(-14, 0), c + Vector2(14, 0), S2, 3.0)
	elif floor_style == 1:
		# 焦土工業廢墟：上下輸送軌道槽 + 斜紋警示帶 + 焦黑彈坑裂縫
		for rail_y in [224.0, 672.0]:
			draw_rect(Rect2(32.0, rail_y - 16.0, WORLD_RECT.size.x - 64.0, 32.0), Color(0.0, 0.0, 0.0, 0.22))
			draw_line(Vector2(32.0, rail_y - 16.0), Vector2(WORLD_RECT.size.x - 32.0, rail_y - 16.0), S3, 2.0)
			draw_line(Vector2(32.0, rail_y + 16.0), Vector2(WORLD_RECT.size.x - 32.0, rail_y + 16.0), S3, 2.0)
			for sx in range(48, int(WORLD_RECT.size.x) - 48, 32):
				draw_line(Vector2(sx, rail_y - 14.0), Vector2(sx + 14.0, rail_y + 14.0), S2, 2.0)
		for crater in [Vector2(220, 448), Vector2(932, 448), Vector2(576, 150), Vector2(576, 746), Vector2(360, 310), Vector2(790, 586)]:
			draw_circle(crater, 22.0, Color(0.0, 0.0, 0.0, 0.25))
			draw_arc(crater, 22.0, 0.0, TAU, 16, S3, 1.5)
			for k in 5:
				var a := float(k) * (TAU / 5.0) + 0.3
				draw_line(crater + Vector2.from_angle(a) * 10.0, crater + Vector2.from_angle(a) * 34.0, S3, 1.5)
	elif floor_style == 2:
		# 軌道要塞核心：中央反應爐大型同心陣列 + 八向能量導管
		draw_circle(c, 118.0, Color(0.0, 0.0, 0.0, 0.24))
		draw_arc(c, 118.0, 0.0, TAU, 48, S3, 3.0)
		draw_arc(c, 96.0, 0.0, TAU, 40, S1, 1.5)
		draw_arc(c, 52.0, 0.0, TAU, 32, S0, 2.0)
		draw_arc(c, 26.0, 0.0, TAU, 24, S2, 2.0)
		for i in 8:
			var ang := float(i) * (TAU / 8.0)
			var dir := Vector2.from_angle(ang)
			draw_line(c + dir * 54.0, c + dir * 240.0, S3, 4.0)
			draw_line(c + dir * 54.0, c + dir * 240.0, S1, 1.0)

	elif floor_style == 3:
		# 高空強襲甲板：全幅向下高速捲動的鋼板接縫、中央跑道虛線、雲影塊與氣流速度線
		var cx := c.x
		var oy := _scroll_offset.y
		for lane_x in [cx - 180.0, cx + 180.0]:
			draw_line(Vector2(lane_x, 0.0), Vector2(lane_x, WORLD_RECT.size.y), S3, 3.0)
		var y_start := -128.0 + oy
		while y_start < WORLD_RECT.size.y + 128.0:
			# 全幅橫向甲板接縫（無論飛到地圖哪一側都能感受高速推進）
			draw_line(Vector2(24.0, y_start), Vector2(WORLD_RECT.size.x - 24.0, y_start), S2, 2.0)
			draw_line(Vector2(24.0, y_start + 64.0), Vector2(WORLD_RECT.size.x - 24.0, y_start + 64.0), S2, 1.0)
			# 中央高速推進雙箭頭 (^^)
			draw_line(Vector2(cx - 28.0, y_start + 22.0), Vector2(cx, y_start + 4.0), S1, 2.5)
			draw_line(Vector2(cx, y_start + 4.0), Vector2(cx + 28.0, y_start + 22.0), S1, 2.5)
			draw_rect(Rect2(cx - 3.0, y_start + 72.0, 6.0, 26.0), S0)
			# 兩側高空雲影塊與密集氣流速度線
			draw_rect(Rect2(60.0, y_start + 12.0, 74.0, 22.0), Color(0.0, 0.0, 0.0, 0.28))
			draw_rect(Rect2(WORLD_RECT.size.x - 134.0, y_start + 52.0, 74.0, 22.0), Color(0.0, 0.0, 0.0, 0.28))
			for wx in [42.0, 110.0, 196.0, 280.0, 872.0, 956.0, 1042.0, 1110.0]:
				draw_line(Vector2(wx, y_start), Vector2(wx, y_start + 42.0), S0, 1.5)
				draw_line(Vector2(wx + 18.0, y_start + 64.0), Vector2(wx + 18.0, y_start + 96.0), S1, 1.0)
			y_start += 128.0
		# 甲板固定設施：彈射軌導槽、攔截索與兩側主引擎排氣格柵
		for rail_x in [cx - 46.0, cx + 46.0]:
			draw_line(Vector2(rail_x, 40.0), Vector2(rail_x, WORLD_RECT.size.y - 40.0), S3, 3.0)
			draw_line(Vector2(rail_x, 40.0), Vector2(rail_x, WORLD_RECT.size.y - 40.0), S1, 1.0)
		for cable_y in [280.0, 616.0]:
			draw_line(Vector2(cx - 176.0, cable_y), Vector2(cx + 176.0, cable_y), S3, 3.0)
		for eng_pos in [Vector2(128, 224), Vector2(1024, 224), Vector2(128, 448), Vector2(1024, 448), Vector2(128, 672), Vector2(1024, 672)]:
			var er := Rect2(eng_pos - Vector2(22, 22), Vector2(44, 44))
			draw_rect(er, S3)
			draw_rect(er.grow(-3.0), S2, false, 1.5)
			for k in range(-14, 15, 7):
				draw_line(eng_pos + Vector2(-14, k), eng_pos + Vector2(14, k), S1, 1.5)
			draw_circle(eng_pos + Vector2(0, -18), 2.0, S0)

	# 戰場最外圍 4px 基地裝甲圍牆邊框
	draw_rect(Rect2(Vector2.ZERO, WORLD_RECT.size), S3, false, 6.0)
	draw_rect(Rect2(Vector2(4, 4), WORLD_RECT.size - Vector2(8, 8)), S2, false, 2.0)
