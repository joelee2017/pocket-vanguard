extends Control
## 升級三選一面板（暫停遊戲，嚴格 4 色階 UI）
## 支援鍵盤 (W/S + Space/J/Enter 或 1/2/3)、手把與滑鼠點擊。

const POOL: Array[UpgradeData] = [
	preload("res://data/upgrades/rapid_pea_gun.tres"),
	preload("res://data/upgrades/heavy_pellets.tres"),
	preload("res://data/upgrades/pod_salvo.tres"),
	preload("res://data/upgrades/auto_loader.tres"),
	preload("res://data/upgrades/vernier_tuning.tres"),
	preload("res://data/upgrades/armor_repair.tres"),
]

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node
var _choices: Array[UpgradeData] = []
var _selected: int = -1
var _pending: int = 0
var _input_lock_timer: float = 0.0

@onready var header_label: Label = $Panel/Header
@onready var cards: Array[ColorRect] = [
	$Panel/Card0,
	$Panel/Card1,
	$Panel/Card2,
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	PixelFontHelper.apply_to_tree(self)
	for i in cards.size():
		var idx := i
		cards[i].mouse_entered.connect(func() -> void:
			if visible:
				_selected = idx
				_refresh_cards()
		)
		cards[i].mouse_exited.connect(func() -> void:
			if visible and _selected == idx:
				_selected = -1
				_refresh_cards()
		)
		cards[i].gui_input.connect(func(ev: InputEvent) -> void:
			if visible and _input_lock_timer <= 0.0 and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_selected = idx
				_confirm_selection()
		)


func queue_level_up(new_level: int) -> void:
	_pending += 1
	if not visible:
		_open_next(new_level)


func _open_next(display_level: int) -> void:
	_choices = _roll_choices(3)
	_selected = -1
	_input_lock_timer = 0.15
	header_label.text = "機體升級！ LV.%d  [滑鼠點擊 / 按 1-3]" % display_level
	_refresh_cards()
	visible = true
	get_tree().paused = true


func _process(delta: float) -> void:
	if visible and _input_lock_timer > 0.0:
		_input_lock_timer = maxf(_input_lock_timer - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_lock_timer > 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var pick := -1
		match event.physical_keycode:
			KEY_1, KEY_KP_1:
				pick = 0
			KEY_2, KEY_KP_2:
				pick = 1
			KEY_3, KEY_KP_3:
				pick = 2
		if pick >= 0 and pick < _choices.size():
			_selected = pick
			_confirm_selection()
			get_viewport().set_input_as_handled()


func _confirm_selection() -> void:
	if _selected >= 0 and _selected < _choices.size():
		_choices[_selected].apply(player)
	_pending = maxi(0, _pending - 1)
	if _pending > 0:
		var game := get_tree().get_first_node_in_group("game_state")
		var lv: int = game.level if game else 2
		_open_next(lv)
	else:
		visible = false
		get_tree().paused = false


func _roll_choices(count: int) -> Array[UpgradeData]:
	var available: Array[UpgradeData] = []
	var fallback: Array[UpgradeData] = []
	for item in POOL:
		if item.can_offer(player):
			available.append(item)
		else:
			fallback.append(item)
	available.shuffle()
	fallback.shuffle()
	var result: Array[UpgradeData] = []
	for item in available:
		if result.size() < count:
			result.append(item)
	for item in fallback:
		if result.size() < count:
			result.append(item)
	return result


func _refresh_cards() -> void:
	for i in cards.size():
		var card := cards[i]
		var title_lbl: Label = card.get_node("Title")
		var desc_lbl: Label = card.get_node("Desc")
		var border: ColorRect = card.get_node("Border")
		if i >= _choices.size():
			card.visible = false
			continue
		card.visible = true
		var item := _choices[i]
		var is_sel := (i == _selected)
		border.color = S0 if is_sel else S2
		card.color = S2 if is_sel else S3
		var pod := player.get_node_or_null("MissilePod") if is_instance_valid(player) else null
		var title_str := item.title
		var desc_str := item.description
		if item.upgrade_id == UpgradeData.UpgradeId.POD_SALVO and pod and not pod.unlocked:
			title_str = "裝備肩部追蹤飛彈"
			desc_str = "解鎖自動追蹤飛彈（每次齊射 1 枚）"
		title_lbl.text = "[%d] [%s] %s" % [i + 1, item.tag, title_str]
		title_lbl.add_theme_color_override("font_color", S0 if is_sel else S1)
		desc_lbl.text = desc_str
		desc_lbl.add_theme_color_override("font_color", S0 if is_sel else S1)
