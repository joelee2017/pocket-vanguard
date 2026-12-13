extends Control
## Boss 血條（位於戰場頂部 y=26 置中，Boss 存在時顯示）

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var _boss: Node2D
var _hp: int = 1
var _max_hp: int = 1
var _boss_name: String = ""
var _warn_timer: float = 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind_boss(boss: Node2D) -> void:
	_boss = boss
	var base_name: String = boss.data.display_name if (boss and "data" in boss and boss.data) else "BOSS"
	var loop_lv: int = boss.loop_level if ("loop_level" in boss) else 0
	var prefix := "【超限】" if loop_lv >= 2 else ("【強化】" if loop_lv == 1 else "")
	_boss_name = prefix + base_name
	_hp = boss.hp if "hp" in boss else 1
	_max_hp = boss.max_hp if "max_hp" in boss else 1
	_warn_timer = 1.6
	visible = true
	if boss.has_signal("hp_changed"):
		boss.hp_changed.connect(func(new_hp: int, new_max: int) -> void:
			_hp = new_hp
			_max_hp = new_max
			queue_redraw()
		)
	if boss.has_signal("killed"):
		boss.killed.connect(func(_n: Node2D) -> void:
			visible = false
		)
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_boss):
		visible = false
		return
	if _warn_timer > 0.0:
		_warn_timer = maxf(_warn_timer - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var bar_w := 240.0
	var x := (384.0 - bar_w) * 0.5
	var y := 27.0
	draw_rect(Rect2(x - 2, y - 2, bar_w + 4, 10), S3)
	draw_rect(Rect2(x, y, bar_w, 6), S2)
	var ratio := clampf(float(_hp) / maxf(1.0, float(_max_hp)), 0.0, 1.0)
	var fill_col := S0 if (_warn_timer <= 0.0 or int(_warn_timer * 10.0) % 2 == 0) else S1
	draw_rect(Rect2(x, y, roundf(bar_w * ratio), 6), fill_col)
	var font := PixelFontHelper.get_crisp_font()
	var enraged: bool = is_instance_valid(_boss) and ("is_enraged" in _boss and _boss.is_enraged)
	var tag := " [暴走]" if enraged else ""
	var label := "[!] 強襲機甲來襲！ %s" % _boss_name if _warn_timer > 0.0 else (_boss_name + tag)
	draw_string(font, Vector2(x, y + 20), label, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 11, S0)
