extends Node2D
## 三階段像素爆炸（3-Stage Explosion）
## 階段 1 (0~35%): 核心白光十字閃爆
## 階段 2 (15~90%): 多團深框亮芯濃煙擴散
## 階段 3 (全程): 殘骸像素碎片外飛

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var scale_factor: float = 1.0
var duration: float = 0.48
var _age: float = 0.0
var _puffs: Array[Dictionary] = []
var _debris: Array[Dictionary] = []


func _ready() -> void:
	for i in 5:
		var ang := (float(i) / 5.0) * TAU + randf_range(-0.35, 0.35)
		_puffs.append({
			"dir": Vector2.from_angle(ang),
			"dist": randf_range(6.0, 13.0) * scale_factor,
			"r": randf_range(3.5, 5.5) * scale_factor,
		})
	for i in 6:
		var ang := randf() * TAU
		_debris.append({
			"vel": Vector2.from_angle(ang) * randf_range(32.0, 68.0) * scale_factor,
			"size": 2.0 if i % 2 == 0 else 1.5,
		})


func _process(delta: float) -> void:
	_age += delta
	if _age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / duration

	# 階段 1 (0~35%): 核心白光十字閃爆
	if t < 0.35:
		var k := t / 0.35
		var core_r := lerpf(5.0, 9.5, k) * scale_factor
		draw_circle(Vector2.ZERO, core_r + 1.5, S3)
		draw_circle(Vector2.ZERO, core_r, S0)
		var ray := lerpf(8.0, 15.0, k) * scale_factor
		draw_line(Vector2(-ray, 0), Vector2(ray, 0), S0, 2.0)
		draw_line(Vector2(0, -ray), Vector2(0, ray), S0, 2.0)

	# 階段 2 (15~90%): 多團深框亮芯濃煙擴散
	if t >= 0.15 and t <= 0.92:
		var k := (t - 0.15) / 0.77
		for p in _puffs:
			var center: Vector2 = p["dir"] * float(p["dist"]) * k
			var r: float = float(p["r"]) * (1.0 - k * 0.45)
			if r > 1.2:
				draw_circle(center, r + 1.0, S3)
				draw_circle(center, r, S1 if k < 0.5 else S2)

	# 階段 3 (全程): 殘骸像素碎片外飛
	for d in _debris:
		var pos: Vector2 = d["vel"] * _age
		var sz: float = float(d["size"])
		draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), S3 if t > 0.6 else S2)
