extends TileMapLayer
## 大型基地戰場（1152x896 = 72x56 格 16px 地磚）：自動配置鋼板、維修板、散熱格柵、警示邊帶與基地圍牆線。

const COLS: int = 72
const ROWS: int = 56
const TILE_PX: int = 16
const WORLD_RECT := Rect2(0, 0, COLS * TILE_PX, ROWS * TILE_PX)

const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)


func _ready() -> void:
	position = Vector2.ZERO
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
			elif (x >= 34 and x <= 37) or (y >= 26 and y <= 29):
				# 中央十字戰術通道
				tile_id = 3 if (x + y) % 2 == 0 else 0
			elif (x % 12 >= 4 and x % 12 <= 5) and (y % 10 >= 3 and y % 10 <= 4):
				tile_id = 1  # 規律基地散熱格柵
			elif (x * 7 + y * 13) % 29 == 0:
				tile_id = 3  # 零星維修蓋板
			set_cell(Vector2i(x, y), tile_id, Vector2i.ZERO)


func _draw() -> void:
	# 戰場最外圍 4px 基地裝甲圍牆邊框
	draw_rect(Rect2(Vector2.ZERO, WORLD_RECT.size), S3, false, 6.0)
	draw_rect(Rect2(Vector2(4, 4), WORLD_RECT.size - Vector2(8, 8)), S2, false, 2.0)
