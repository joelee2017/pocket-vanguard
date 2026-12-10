@tool
extends RefCounted
## 佔位像素美術產生器（程式繪製、嚴格 4 階灰階）。
## 在編輯器中執行：load("res://tools/placeholder_art.gd").generate_all()
## 之後正式美術完成時，直接用同名 PNG 覆蓋 res://art/placeholder/ 即可。

const OUT_DIR := "res://art/placeholder/"

const S0 := Color(1.0, 1.0, 1.0)     # 最亮：白裝甲、護目鏡發光、彈頭
const S1 := Color(0.66, 0.66, 0.66)  # 次亮：地板底色、受光面
const S2 := Color(0.33, 0.33, 0.33)  # 中暗：網格線、骨架、敵兵裝甲
const S3 := Color(0.0, 0.0, 0.0)     # 最深：外輪廓、刻線


static func generate_all() -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var saved := PackedStringArray()
	# 主角機甲 44x44
	saved.append(_save(_player(0, 0), "player_idle_0"))
	saved.append(_save(_player(-1, 0), "player_idle_1"))
	saved.append(_save(_player(0, 1), "player_dash_0"))
	saved.append(_save(_player(0, 0, 1), "player_fire_0"))
	# 敵兵
	for f in 2:
		saved.append(_save(_scout(f), "scout_%d" % f))
		saved.append(_save(_trooper(f), "trooper_%d" % f))
		saved.append(_save(_tank(f), "tank_%d" % f))
	saved.append(_save(_tank_barrel(), "tank_barrel"))
	# 彈丸與地板
	saved.append(_save(_pea(), "pea"))
	saved.append(_save(_floor_tile(), "floor_tile"))
	return saved


# ---------- 繪圖工具 ----------

static func _new(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
				img.set_pixel(xx, yy, c)


static func _circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for yy in range(int(cy - r) - 1, int(cy + r) + 2):
		for xx in range(int(cx - r) - 1, int(cx + r) + 2):
			if Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length() <= r:
				_rect(img, xx, yy, 1, 1, c)


## 在所有不透明像素外圍加上 1px Shade 3 外輪廓
static func _outline(img: Image) -> Image:
	var out := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and img.get_pixel(n.x, n.y).a > 0.0:
					out.set_pixel(x, y, S3)
					break
	return out


static func _save(img: Image, file_name: String) -> String:
	var path := OUT_DIR + file_name + ".png"
	var err := img.save_png(path)
	return path if err == OK else "ERROR %d: %s" % [err, path]


# ---------- 各單位 ----------

const PLAYER_PXMAP: PackedStringArray = [
	"............................................",
	"............................................",
	"............................................",
	"............................................",
	"...........33333333.........................",
	"..........31112233333.......................",
	"..........312223003033......................",
	"..........31222300303333....................",
	"..........32222333331100333.................",
	"...........3222300303111000033..............",
	"...........333333333111111110033............",
	"..........3110000111113333111103............",
	".......33333111111112211111111113...........",
	".....33000031111112233333331111123..........",
	"....30001111311112332222222331122333........",
	"...3001111113111232233322303231223113.......",
	"..301111111223123223000323332312231123......",
	"..311113111313123223000322222322231223......",
	"..311111111223223223333222303322232223......",
	"..31122222222322233222222233323233223.......",
	"...322222222311222233333333222333223........",
	"....3333333310112222222222223333333.........",
	".....3333113311111333333333333..............",
	"....310131011311232111111122333333333.......",
	"....3123211111322311222222222222222223......",
	".....33111111113232222333222233332222333....",
	"......31111111113322222222222222222231223...",
	".......322222222333222222333333333331123....",
	"........333333333322232223........33333.....",
	".........31100112222232223..................",
	"........300111112233332233333...............",
	"........3111111122322233110013..............",
	".......311112222232222231111123.............",
	".......322222333331122231122223.............",
	".......3111223...3111223222233..............",
	"......31111223...31122232223................",
	"......3222222333..3222332223333.............",
	".....3311132221133322231100111133...........",
	"....311221311111113223311111111123..........",
	"....312321311112223333222222222223..........",
	"....3222223222222223..333333333333..........",
	".....33333333333333.........................",
	"............................................",
	"............................................",
]


## 主角機甲（面向右，Metal Slug × VOTOMS 日系手繪像素）
static func _player(bob: int, lean: int, recoil: int = 0) -> Image:
	var img := _new(44, 44)
	var palette := [S0, S1, S2, S3]
	# 先畫下半身（y >= 29），衝刺時往後滑 1px
	for y in range(29, 44):
		var row := PLAYER_PXMAP[y]
		for x in 44:
			var ch := row[x]
			if ch == ".":
				continue
			var dx := x - lean
			if dx >= 0 and dx < 44:
				_rect(img, dx, y, 1, 1, palette[int(ch)])
	# 再畫上半身（y <= 28），依 bob/lean 微調位置；槍臂依 recoil 後座
	for y in range(0, 29):
		var row := PLAYER_PXMAP[y]
		for x in 44:
			var ch := row[x]
			if ch == ".":
				continue
			var dx := x + lean
			var dy := y + bob + lean
			if recoil != 0 and y >= 23 and y <= 28 and x >= 15:
				dx -= recoil
			if dx >= 0 and dx < 44 and dy >= 0 and dy < 44:
				_rect(img, dx, dy, 1, 1, palette[int(ch)])
	return img

static func _gun_box(img: Image, x: int, y: int, w: int, h: int) -> void:
	_rect(img, x - 1, y - 1, w + 2, h + 2, S3)
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			var c := S1 if yy == y else S2
			_rect(img, xx, yy, 1, 1, c)


## 帶 1px 外框的立體方塊：頂/左受光、底/右陰影。dark = 遠側部件整體暗一階
static func _box(img: Image, x: int, y: int, w: int, h: int, dark: bool = false) -> void:
	_rect(img, x - 1, y - 1, w + 2, h + 2, S3)
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			var level := 1
			if yy == y or (xx == x and h > 2):
				level = 0
			elif yy == y + h - 1 or xx == x + w - 1:
				level = 2
			_rect(img, xx, yy, 1, 1, _shade(level, dark))


## 帶 1px 外框的立體橢圓：光源來自左上
static func _blob(img: Image, cx: float, cy: float, rx: float, ry: float, dark: bool = false) -> void:
	_ellipse(img, cx, cy, rx + 1.0, ry + 1.0, func(_n: Vector2) -> Color: return S3)
	_ellipse(img, cx, cy, rx, ry, func(n: Vector2) -> Color:
		var light := -0.55 * n.x - 0.85 * n.y
		var level := 0 if light > 0.45 else (1 if light > -0.35 else 2)
		return _shade(level, dark))


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color_of: Callable) -> void:
	for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var n := Vector2((xx + 0.5 - cx) / rx, (yy + 0.5 - cy) / ry)
			if n.length_squared() <= 1.0:
				_rect(img, xx, yy, 1, 1, color_of.call(n))


static func _shade(level: int, dark: bool) -> Color:
	var l := mini(level + (1 if dark else 0), 2)
	return [S0, S1, S2][l]


static func _scout(frame: int) -> Image:
	var img := _new(16, 16)
	var dy := -frame
	_rect(img, 1, 7 + dy, 3, 3, S1)
	_rect(img, 12, 7 + dy, 3, 3, S1)
	_circle(img, 8.0, 8.0 + dy, 5.5, S2)
	_circle(img, 8.0, 8.0 + dy, 2.5, S0)
	_rect(img, 8, 8 + dy, 1, 1, S3)
	return _outline(img)


static func _trooper(frame: int) -> Image:
	var img := _new(24, 24)
	# 腿（2 幀交替踏步）
	if frame == 0:
		_rect(img, 8, 17, 3, 5, S2)
		_rect(img, 13, 17, 3, 4, S2)
	else:
		_rect(img, 8, 17, 3, 4, S2)
		_rect(img, 13, 17, 3, 5, S2)
	# 寬肩與雙臂
	_rect(img, 3, 7, 5, 5, S2)
	_rect(img, 16, 7, 5, 5, S2)
	_rect(img, 3, 7, 5, 1, S1)
	_rect(img, 16, 7, 5, 1, S1)
	_rect(img, 4, 12, 3, 5, S1)
	_rect(img, 17, 12, 3, 5, S1)
	# 躯幹與頭
	_rect(img, 7, 8, 10, 9, S2)
	_rect(img, 9, 3, 6, 5, S2)
	_rect(img, 10, 5, 4, 1, S0)
	return _outline(img)


static func _tank(frame: int) -> Image:
	var img := _new(24, 24)
	# 履帶（2 幀滾動紋路）
	for ty in [3, 16]:
		_rect(img, 2, ty, 20, 5, S2)
		for x in range(2 + frame * 2, 22, 4):
			_rect(img, x, ty + 1, 2, 3, S1)
	# 車體與砲塔底座
	_rect(img, 4, 8, 16, 8, S2)
	_rect(img, 4, 8, 16, 1, S1)
	_circle(img, 12.0, 12.0, 4.0, S1)
	_rect(img, 11, 11, 2, 2, S3)
	return _outline(img)


## 獨立砲管（原點在左側中央，向右）
static func _tank_barrel() -> Image:
	var img := _new(14, 5)
	_rect(img, 1, 1, 11, 3, S2)
	_rect(img, 1, 1, 11, 1, S1)
	return _outline(img)


static func _pea() -> Image:
	var img := _new(6, 6)
	_rect(img, 2, 1, 2, 4, S0)
	_rect(img, 1, 2, 4, 2, S0)
	return _outline(img)


## 16x16 基地鋼板地板（低干擾：只有邊線與鉉釘）
static func _floor_tile() -> Image:
	var img := _new(16, 16)
	_rect(img, 0, 0, 16, 16, S1)
	_rect(img, 0, 0, 16, 1, S2)
	_rect(img, 0, 0, 1, 16, S2)
	_rect(img, 3, 3, 1, 1, S2)
	_rect(img, 12, 12, 1, 1, S2)
	return img
