extends Control
## 戰術 HUD（頂部 24px）：顯示 HP 格、波次、分數與快捷鍵提示。

@onready var bar: ColorRect = $Bar
@onready var title_label: Label = $Bar/Title
@onready var info_label: Label = $Bar/Info
@onready var exp_fill: ColorRect = $Bar/ExpBarBg/ExpBarFill

var _hp_icons: Control
var _cd_slots: Control
var _player: Node
var _wave_dir: Node
var _hp: int = 5
var _max_hp: int = 5
var _pod_ratio: float = -1.0
var _tick_acc: float = 0.0


func _ready() -> void:
	PixelFontHelper.apply_to_tree(self)
	var palette := get_node_or_null("/root/Palette")
	if palette:
		palette.palette_changed.connect(_on_any_changed)
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(_on_any_changed)
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.score_changed.connect(_on_any_changed)
		game.wave_changed.connect(_on_any_changed)
		game.exp_changed.connect(_on_exp_changed)

	_hp_icons = Control.new()
	_hp_icons.position = Vector2(4.0, 5.0)
	_hp_icons.size = Vector2(88.0, 11.0)
	_hp_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_icons.draw.connect(_draw_hp_icons)
	bar.add_child(_hp_icons)
	bar.resized.connect(_refresh)

	_cd_slots = Control.new()
	_cd_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_slots.draw.connect(_draw_cd_slots)
	add_child(_cd_slots)

	_player = get_tree().get_first_node_in_group("player")
	_wave_dir = get_tree().get_first_node_in_group("wave_director")
	if _player:
		if _player.has_signal("mecha_changed"):
			_player.mecha_changed.connect(_on_any_changed)
		if _player.has_signal("hp_changed"):
			_player.hp_changed.connect(_on_hp_changed)
		var pod := _player.get_node_or_null("MissilePod")
		if pod and pod.has_signal("reload_progress"):
			pod.reload_progress.connect(_on_pod_progress)
		if "hp" in _player and "max_hp" in _player:
			_hp = _player.hp
			_max_hp = _player.max_hp
	_refresh()


func _on_any_changed(_arg = null) -> void:
	_refresh()


func _on_hp_changed(new_hp: int, new_max: int) -> void:
	_hp = new_hp
	_max_hp = new_max
	_refresh()


func _on_pod_progress(ratio: float) -> void:
	_pod_ratio = ratio
	_refresh()


func _on_exp_changed(_exp: int, _next: int, _lv: int) -> void:
	_refresh()


func _process(delta: float) -> void:
	_tick_acc += delta
	if _tick_acc >= 0.12:
		_tick_acc = 0.0
		_refresh()
		if _cd_slots:
			var vp := get_viewport_rect().size
			_cd_slots.position = Vector2(vp.x - 94.0, minf(vp.y - 32.0, 286.0))
			_cd_slots.size = Vector2(90.0, 28.0)
			_cd_slots.queue_redraw()


func _draw_cd_slots() -> void:
	if not _cd_slots or not is_instance_valid(_player):
		return
	var game := get_tree().get_first_node_in_group("game_state")
	var font := PixelFontHelper.get_crisp_font()
	var blink := int(Time.get_ticks_msec() / 220) % 2 == 0

	var dash_cd: float = _player.dash_cooldown_left if "dash_cooldown_left" in _player else 0.0
	var ult_cd: float = game.ult_cooldown_left if (game and "ult_cooldown_left" in game) else 0.0
	var ult_max_cd: float = game.ult_cooldown if (game and "ult_cooldown" in game) else 15.0
	var pod_unlocked := _pod_ratio >= 0.0

	var slots := [
		{"lbl": L10n.t("ui.touch.dash"), "ratio": clampf(dash_cd / 2.4, 0.0, 1.0), "ready": dash_cd <= 0.05, "sec": dash_cd, "locked": false},
		{"lbl": L10n.t("ui.touch.ult"), "ratio": clampf(ult_cd / maxf(1.0, ult_max_cd), 0.0, 1.0), "ready": ult_cd <= 0.05, "sec": ult_cd, "locked": false},
		{"lbl": "POD" if L10n.lang == "en" else "彈", "ratio": (1.0 - clampf(_pod_ratio, 0.0, 1.0)) if pod_unlocked else 1.0, "ready": pod_unlocked and _pod_ratio >= 0.99, "sec": 0.0, "locked": not pod_unlocked},
	]
	for i in 3:
		var s: Dictionary = slots[i]
		var sx := float(i * 30)
		var rect := Rect2(sx, 0.0, 26.0, 26.0)
		_cd_slots.draw_rect(rect, Color(0.0, 0.0, 0.0, 0.78))
		if not bool(s["locked"]) and float(s["ratio"]) > 0.01:
			var mask_h := roundf(24.0 * float(s["ratio"]))
			_cd_slots.draw_rect(Rect2(sx + 1.0, 1.0 + (24.0 - mask_h), 24.0, mask_h), Color(0.33, 0.33, 0.33, 0.8))
		var b_col := Color(0.33, 0.33, 0.33)
		if not bool(s["locked"]):
			b_col = (Color(1.0, 1.0, 1.0) if blink else Color(0.66, 0.66, 0.66)) if bool(s["ready"]) else Color(0.66, 0.66, 0.66)
		_cd_slots.draw_rect(rect, b_col, false, 1.5 if bool(s["ready"]) else 1.0)
		var txt_col := Color(0.33, 0.33, 0.33) if bool(s["locked"]) else (Color(1.0, 1.0, 1.0) if bool(s["ready"]) else Color(0.66, 0.66, 0.66))
		_cd_slots.draw_string(font, Vector2(sx, 12.0), str(s["lbl"]), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 10, txt_col)
		if not bool(s["locked"]) and not bool(s["ready"]) and float(s["sec"]) > 0.05:
			_cd_slots.draw_string(font, Vector2(sx, 23.0), "%.0f" % ceilf(float(s["sec"])), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 9, Color(1.0, 1.0, 1.0))


func _draw_hp_icons() -> void:
	if not _hp_icons:
		return
	var shown := mini(8, _max_hp)
	for i in shown:
		var rx := float(i * 7)
		if i < _hp:
			_hp_icons.draw_rect(Rect2(rx, 1.0, 5.0, 9.0), Color(1.0, 1.0, 1.0))
		else:
			_hp_icons.draw_rect(Rect2(rx, 1.0, 5.0, 9.0), Color(0.33, 0.33, 0.33), false, 1.0)
	if _max_hp > 8:
		var font := PixelFontHelper.get_crisp_font()
		var extra_col := Color(1.0, 1.0, 1.0) if _hp > 8 else Color(0.66, 0.66, 0.66)
		_hp_icons.draw_string(font, Vector2(float(shown * 7) + 1.0, 9.0), "+%d" % (_max_hp - 8), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, extra_col)


func _refresh() -> void:
	var shown := mini(8, _max_hp)
	var hp_w := float(shown * 7) + (20.0 if _max_hp > 8 else 4.0)
	if _hp_icons:
		_hp_icons.queue_redraw()
	var game := get_tree().get_first_node_in_group("game_state")
	var wave_num: int = game.wave if game else 1
	var score_num: int = game.score if game else 0
	var lv_num: int = game.level if game else 1
	var exp_num: int = game.exp if game else 0
	var exp_next: int = game.exp_to_next if game else 10
	var t_sec: int = maxi(0, int(game.elapsed_time)) if game else 0
	var time_str := "%02d:%02d" % [int(t_sec / 60), t_sec % 60]
	var rem_str := ""
	if not is_instance_valid(_wave_dir):
		_wave_dir = get_tree().get_first_node_in_group("wave_director")
	if is_instance_valid(_wave_dir) and _wave_dir.has_method("get_time_to_next_wave"):
		var rem: int = ceili(float(_wave_dir.get_time_to_next_wave()))
		var is_b: bool = bool(_wave_dir.is_next_wave_boss())
		rem_str = (" BOSS:%ds" % rem) if (is_b and rem <= 6) else (" %ds" % rem)

	title_label.position.x = 4.0 + hp_w
	title_label.size.x = maxf(80.0, bar.size.x - title_label.position.x - 106.0)
	title_label.text = "W%d%s LV%d" % [wave_num, rem_str, lv_num]
	if exp_fill:
		var bar_w: float = bar.size.x if bar else get_viewport_rect().size.x
		var exp_ratio := clampf(float(exp_num) / maxf(1.0, float(exp_next)), 0.0, 1.0)
		exp_fill.size.x = roundf(bar_w * exp_ratio)

	info_label.text = "%s %05d" % [time_str, score_num]
