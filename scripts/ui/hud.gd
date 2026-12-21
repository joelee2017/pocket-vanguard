extends Control
## 戰術 HUD（頂部 24px）：顯示 HP 格、波次、分數與快捷鍵提示。

@onready var bar: ColorRect = $Bar
@onready var title_label: Label = $Bar/Title
@onready var info_label: Label = $Bar/Info
@onready var exp_fill: ColorRect = $Bar/ExpBarBg/ExpBarFill

var _hp_icons: Control
var _player: Node
var _hp: int = 5
var _max_hp: int = 5
var _pod_ratio: float = -1.0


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

	_player = get_tree().get_first_node_in_group("player")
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
	var pod_str := L10n.t("ui.hud.pod_unarmed") if _pod_ratio < 0.0 else ("%d%%" % int(_pod_ratio * 100.0))
	title_label.position.x = 4.0 + hp_w
	title_label.size.x = maxf(80.0, bar.size.x - title_label.position.x - 126.0)
	title_label.text = L10n.t("ui.hud.bar", {"lv": lv_num, "pod": pod_str, "wave": wave_num, "score": score_num})
	if exp_fill:
		var bar_w: float = bar.size.x if bar else get_viewport_rect().size.x
		var exp_ratio := clampf(float(exp_num) / maxf(1.0, float(exp_next)), 0.0, 1.0)
		exp_fill.size.x = roundf(bar_w * exp_ratio)

	var pal_name := ""
	var palette := get_node_or_null("/root/Palette")
	if palette:
		var idx: int = palette.current_index
		var pal_keys := ["ui.hud.pal_green", "ui.hud.pal_gray", "ui.hud.pal_amber"]
		pal_name = L10n.t(pal_keys[idx]) if idx < 3 else L10n.t("ui.hud.pal_other")
	var mecha_name := ""
	if is_instance_valid(_player) and _player.has_method("get_mecha_short_name"):
		mecha_name = L10n.t(_player.get_mecha_short_name())
	var is_touch := DisplayServer.is_touchscreen_available()
	if not is_touch and is_instance_valid(_player) and "touch_controls" in _player and is_instance_valid(_player.touch_controls) and "_touch_enabled" in _player.touch_controls:
		is_touch = bool(_player.touch_controls._touch_enabled)
	info_label.text = "" if is_touch else ("F1:%s F2:%s" % [pal_name, mecha_name])
