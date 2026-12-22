extends Control
## 升級三選一面板（暫停遊戲，嚴格 4 色階 UI）
## 支援鍵盤 (W/S + Space/J/Enter 或 1/2/3)、手把與滑鼠點擊。
## 文字預算規範：font 12 時卡片說明 <= 26 全形字（最多 2 行，autowrap_mode = WORD）；按鈕／標題文字 <= 容器寬 85%。

const POOL: Array[UpgradeData] = [
	preload("res://data/upgrades/rapid_pea_gun.tres"),
	preload("res://data/upgrades/heavy_pellets.tres"),
	preload("res://data/upgrades/pod_salvo.tres"),
	preload("res://data/upgrades/auto_loader.tres"),
	preload("res://data/upgrades/vernier_tuning.tres"),
	preload("res://data/upgrades/armor_repair.tres"),
	preload("res://data/upgrades/pierce_ammo.tres"),
	preload("res://data/upgrades/funnel_bit.tres"),
	preload("res://data/upgrades/emp_pulse.tres"),
	preload("res://data/upgrades/barrage_overdrive.tres"),
	preload("res://data/upgrades/ammo_expand.tres"),
]

const SPECIAL_POOL: Array[Dictionary] = [
	{"id": &"twin_pea", "tag": "upgrade.special.twin_pea.tag", "title": "upgrade.special.twin_pea.title", "desc": "upgrade.special.twin_pea.desc"},
	{"id": &"overdrive_dmg", "tag": "upgrade.special.overdrive_dmg.tag", "title": "upgrade.special.overdrive_dmg.title", "desc": "upgrade.special.overdrive_dmg.desc"},
	{"id": &"reactor_core", "tag": "upgrade.special.reactor_core.tag", "title": "upgrade.special.reactor_core.title", "desc": "upgrade.special.reactor_core.desc"},
]

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node
var _choices: Array[UpgradeData] = []
var _special_choices: Array[Dictionary] = []
var _is_boss_mode: bool = false
var _selected: int = -1
var _pending: int = 0
var _pending_boss: int = 0
var _input_lock_timer: float = 0.0
var _confirm_timer: float = 0.0
var _display_level: int = 1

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
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void:
			if visible:
				_refresh_header()
				_refresh_cards()
		)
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


func queue_boss_reward() -> void:
	_pending_boss += 1
	if not visible:
		_open_boss_reward()


func _open_next(display_level: int) -> void:
	_is_boss_mode = false
	_display_level = display_level
	_choices = _roll_choices(3)
	_selected = 0
	_input_lock_timer = 0.15
	_confirm_timer = 0.0
	_refresh_header()
	_refresh_cards()
	visible = true
	get_tree().paused = true
	_animate_open_cards()


func _open_boss_reward() -> void:
	_is_boss_mode = true
	_special_choices = SPECIAL_POOL.duplicate()
	_selected = 0
	_input_lock_timer = 0.15
	_confirm_timer = 0.0
	_refresh_header()
	_refresh_cards()
	visible = true
	get_tree().paused = true
	_animate_open_cards()


func _animate_open_cards() -> void:
	PixelFontHelper.animate_open($Panel)
	for i in cards.size():
		if not cards[i].visible:
			continue
		var c := cards[i]
		var target_x := 12.0
		c.position.x = target_x + 10.0
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(float(i) * 0.06)
		tw.set_parallel(true)
		tw.tween_property(c, "position:x", target_x, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.12)


func _refresh_header() -> void:
	header_label.text = L10n.t("ui.levelup.header_boss") if _is_boss_mode else L10n.t("ui.levelup.header_normal", {"lv": _display_level})


func _process(delta: float) -> void:
	if not visible:
		return
	if _input_lock_timer > 0.0:
		_input_lock_timer = maxf(_input_lock_timer - delta, 0.0)
	if _confirm_timer > 0.0:
		_confirm_timer = maxf(_confirm_timer - delta, 0.0)
		if _selected >= 0 and _selected < cards.size():
			cards[_selected].color = S0 if int(_confirm_timer * 24.0) % 2 == 0 else S2
		if _confirm_timer <= 0.0:
			_finish_confirm()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_lock_timer > 0.0 or _confirm_timer > 0.0:
		return
	var count := _special_choices.size() if _is_boss_mode else _choices.size()
	if count <= 0:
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
			KEY_W, KEY_UP:
				_selected = (_selected - 1 + count) % count
				_refresh_cards()
				var sfx := get_tree().get_first_node_in_group("sfx_player")
				if sfx and sfx.has_method("play"):
					sfx.play(&"ui_move", -4.0, 45)
				get_viewport().set_input_as_handled()
				return
			KEY_S, KEY_DOWN:
				_selected = (_selected + 1) % count
				_refresh_cards()
				var sfx := get_tree().get_first_node_in_group("sfx_player")
				if sfx and sfx.has_method("play"):
					sfx.play(&"ui_move", -4.0, 45)
				get_viewport().set_input_as_handled()
				return
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
				pick = maxi(0, _selected)
		if pick >= 0 and pick < count:
			_selected = pick
			_confirm_selection()
			get_viewport().set_input_as_handled()


func _confirm_selection() -> void:
	if _confirm_timer > 0.0:
		return
	_confirm_timer = 0.22
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"ui_confirm", -1.0, 60)


func _finish_confirm() -> void:
	if _is_boss_mode:
		if _selected >= 0 and _selected < _special_choices.size() and is_instance_valid(player) and player.has_method("grant_special"):
			player.grant_special(_special_choices[_selected]["id"])
		_pending_boss = maxi(0, _pending_boss - 1)
	else:
		if _selected >= 0 and _selected < _choices.size():
			_choices[_selected].apply(player)
		_pending = maxi(0, _pending - 1)

	if _pending_boss > 0:
		_open_boss_reward()
	elif _pending > 0:
		var game := get_tree().get_first_node_in_group("game_state")
		var lv: int = game.level if game else 2
		_open_next(lv)
	else:
		visible = false
		get_tree().paused = false
		if is_instance_valid(player) and player.has_method("grant_grace_invuln"):
			player.grant_grace_invuln(0.3)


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
	var count := _special_choices.size() if _is_boss_mode else _choices.size()
	for i in cards.size():
		var card := cards[i]
		var title_lbl: Label = card.get_node("Title")
		var desc_lbl: Label = card.get_node("Desc")
		var border: ColorRect = card.get_node("Border")
		if i >= count:
			card.visible = false
			continue
		card.visible = true
		var is_sel := (i == _selected)
		border.color = S0 if is_sel else S2
		card.color = S2 if is_sel else S3
		var tag_str := ""
		var title_str := ""
		var desc_str := ""
		if _is_boss_mode:
			var sp := _special_choices[i]
			tag_str = L10n.t(sp["tag"])
			title_str = L10n.t(sp["title"])
			desc_str = L10n.t(sp["desc"])
		else:
			var item := _choices[i]
			var pod := player.get_node_or_null("MissilePod") if is_instance_valid(player) else null
			tag_str = L10n.t(item.tag)
			title_str = L10n.t(item.title)
			desc_str = L10n.t(item.description)
			if item.upgrade_id == UpgradeData.UpgradeId.POD_SALVO and pod and not pod.unlocked:
				title_str = L10n.t("ui.levelup.pod_unlock_title")
				desc_str = L10n.t("ui.levelup.pod_unlock_desc")
		title_lbl.text = "[%d] [%s] %s" % [i + 1, tag_str, title_str]
		title_lbl.add_theme_color_override("font_color", S0 if is_sel else S1)
		desc_lbl.text = desc_str
		desc_lbl.add_theme_color_override("font_color", S0 if is_sel else S1)
