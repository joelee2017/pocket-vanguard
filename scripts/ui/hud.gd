extends Control
## 戰術 HUD（頂部 24px）：顯示 HP 格、波次、分數與快捷鍵提示。

@onready var title_label: Label = $Bar/Title
@onready var info_label: Label = $Bar/Info
@onready var exp_fill: ColorRect = $Bar/ExpBarBg/ExpBarFill

var _player: Node
var _hp: int = 5
var _max_hp: int = 5
var _pod_ratio: float = -1.0


func _ready() -> void:
	PixelFontHelper.apply_to_tree(self)
	var palette := get_node_or_null("/root/Palette")
	if palette:
		palette.palette_changed.connect(_on_any_changed)
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.score_changed.connect(_on_any_changed)
		game.wave_changed.connect(_on_any_changed)
		game.exp_changed.connect(_on_exp_changed)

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


func _refresh() -> void:
	var hp_bar := ""
	for i in _max_hp:
		hp_bar += "#" if i < _hp else "-"
	var game := get_tree().get_first_node_in_group("game_state")
	var wave_num: int = game.wave if game else 1
	var score_num: int = game.score if game else 0
	var lv_num: int = game.level if game else 1
	var exp_num: int = game.exp if game else 0
	var exp_next: int = game.exp_to_next if game else 10
	var pod_str := "未裝" if _pod_ratio < 0.0 else ("%d%%" % int(_pod_ratio * 100.0))
	title_label.text = "血:%s L%d 彈:%s W%d %d" % [hp_bar, lv_num, pod_str, wave_num, score_num]
	if exp_fill:
		var exp_ratio := clampf(float(exp_num) / maxf(1.0, float(exp_next)), 0.0, 1.0)
		exp_fill.size.x = roundf(384.0 * exp_ratio)

	var pal_name := ""
	var palette := get_node_or_null("/root/Palette")
	if palette:
		var idx: int = palette.current_index
		pal_name = ["綠", "灰", "琥珀"][idx] if idx < 3 else "色"
	var mecha_name := "機甲"
	if is_instance_valid(_player) and _player.has_method("get_mecha_short_name"):
		mecha_name = "狗" if _player.get_mecha_short_name() == "DOG" else "重砲"
	var is_touch := DisplayServer.is_touchscreen_available()
	if not is_touch and is_instance_valid(_player) and "touch_controls" in _player and is_instance_valid(_player.touch_controls) and "_touch_enabled" in _player.touch_controls:
		is_touch = bool(_player.touch_controls._touch_enabled)
	info_label.text = "" if is_touch else ("F1:%s F2:%s" % [pal_name, mecha_name])
