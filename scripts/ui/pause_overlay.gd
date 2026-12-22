extends Control
## 暫停選單（雙欄版）：左側控制與設定、右側即時武裝／技能等級與說明。

signal return_to_title_requested

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var block_toggle: Callable  ## 外部回呼：若正在標題/升級/結算畫面則禁止暫停

@onready var panel: ColorRect = $Panel
@onready var header_label: Label = $Panel/Header
@onready var status_label: Label = $Panel/Status
@onready var resume_btn: Button = $Panel/ResumeBtn
@onready var palette_btn: Button = $Panel/PaletteBtn
@onready var title_btn: Button = $Panel/TitleBtn

var _sfx_btn: Button
var _bgm_btn: Button
var _lang_btn: Button

var _loadout_hdr: Label
var _loadout_btns: Array[Button] = []
var _loadout_descs: Array[String] = []
var _desc_lbl: Label
var _sel_idx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_side_panels()
	PixelFontHelper.apply_to_tree(self)
	resume_btn.pressed.connect(_resume)
	palette_btn.pressed.connect(_cycle_palette)
	title_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		return_to_title_requested.emit()
	)
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void:
			if visible:
				_refresh()
		)


func _build_side_panels() -> void:
	# 左欄 2x2 設定按鈕（音效 / 音樂 / 色盤 / 語系）
	_sfx_btn = _make_btn(Vector2(14.0, 92.0), Vector2(75.0, 26.0), 10)
	_sfx_btn.pressed.connect(_toggle_sfx)
	panel.add_child(_sfx_btn)

	_bgm_btn = _make_btn(Vector2(93.0, 92.0), Vector2(75.0, 26.0), 10)
	_bgm_btn.pressed.connect(_toggle_bgm)
	panel.add_child(_bgm_btn)

	palette_btn.custom_minimum_size = Vector2.ZERO
	palette_btn.position = Vector2(14.0, 122.0)
	palette_btn.size = Vector2(75.0, 26.0)

	_lang_btn = _make_btn(Vector2(93.0, 122.0), Vector2(75.0, 26.0), 10)
	_lang_btn.pressed.connect(func() -> void:
		if L10n:
			L10n.toggle_language()
	)
	panel.add_child(_lang_btn)

	# 中央分隔線
	var div := ColorRect.new()
	div.position = Vector2(175.0, 10.0)
	div.size = Vector2(2.0, 214.0)
	div.color = S2
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(div)

	# 右欄：武裝／技能清單與說明框
	_loadout_hdr = Label.new()
	_loadout_hdr.position = Vector2(182.0, 10.0)
	_loadout_hdr.size = Vector2(162.0, 18.0)
	_loadout_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loadout_hdr.clip_text = true
	_loadout_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_loadout_hdr.add_theme_font_size_override("font_size", 11)
	_loadout_hdr.add_theme_color_override("font_color", S0)
	panel.add_child(_loadout_hdr)

	for i in 7:
		var idx := i
		var lb := _make_btn(Vector2(184.0, 28.0 + float(i) * 20.0), Vector2(158.0, 18.0), 9)
		lb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.pressed.connect(func() -> void:
			_sel_idx = idx
			_refresh_loadout_detail()
		)
		lb.mouse_entered.connect(func() -> void:
			_sel_idx = idx
			_refresh_loadout_detail()
		)
		panel.add_child(lb)
		_loadout_btns.append(lb)

	var desc_box := ColorRect.new()
	desc_box.position = Vector2(184.0, 171.0)
	desc_box.size = Vector2(158.0, 52.0)
	desc_box.color = S2
	desc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(desc_box)

	var desc_inner := ColorRect.new()
	desc_inner.position = Vector2(1.0, 1.0)
	desc_inner.size = Vector2(156.0, 50.0)
	desc_inner.color = S3
	desc_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_box.add_child(desc_inner)

	_desc_lbl = Label.new()
	_desc_lbl.position = Vector2(4.0, 3.0)
	_desc_lbl.size = Vector2(150.0, 46.0)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_desc_lbl.clip_text = true
	_desc_lbl.add_theme_font_size_override("font_size", 10)
	_desc_lbl.add_theme_color_override("font_color", S0)
	desc_box.add_child(_desc_lbl)


func _make_btn(pos: Vector2, sz: Vector2, fsize: int) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.clip_text = true
	b.custom_minimum_size = Vector2.ZERO
	b.add_theme_font_size_override("font_size", fsize)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if visible:
		_resume()
		get_viewport().set_input_as_handled()
	elif not (block_toggle.is_valid() and block_toggle.call()):
		_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_refresh()
	visible = true
	get_tree().paused = true
	PixelFontHelper.animate_open(panel)


func _resume() -> void:
	visible = false
	get_tree().paused = false
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and player.has_method("grant_grace_invuln"):
		player.grant_grace_invuln(0.3)


func _toggle_sfx() -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("set_enabled"):
		sfx.set_enabled(not sfx.enabled)
		_refresh()


func _toggle_bgm() -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("set_bgm_enabled"):
		sfx.set_bgm_enabled(not sfx.bgm_enabled)
		_refresh()


func _cycle_palette() -> void:
	var pal := get_node_or_null("/root/Palette")
	if pal:
		pal.apply_palette((pal.current_index + 1) % pal.PALETTES.size())
		_refresh()


func _refresh() -> void:
	header_label.text = L10n.t("ui.pause.header")
	resume_btn.text = L10n.t("ui.pause.resume")
	title_btn.text = L10n.t("ui.pause.title")
	if _loadout_hdr:
		_loadout_hdr.text = L10n.t("ui.pause.loadout_title")
	if _lang_btn:
		_lang_btn.text = "中文/EN" if L10n.lang == "zh" else "EN/中文"
	var game := get_tree().get_first_node_in_group("game_state")
	var w: int = game.wave if game else 1
	var lv: int = game.level if game else 1
	var sc: int = game.score if game else 0
	status_label.text = L10n.t("ui.pause.status", {"wave": w, "lv": lv, "score": sc})

	var pal := get_node_or_null("/root/Palette")
	if pal:
		var idx: int = pal.current_index
		var p_keys := ["ui.hud.pal_green", "ui.hud.pal_gray", "ui.hud.pal_amber"]
		var p_str: String = L10n.t(p_keys[idx]) if idx < p_keys.size() else pal.get_palette_name()
		palette_btn.text = L10n.t("ui.pause.palette", {"name": p_str})
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if _sfx_btn and sfx and "enabled" in sfx:
		_sfx_btn.text = L10n.t("ui.pause.sfx_on" if sfx.enabled else "ui.pause.sfx_off")
	if _bgm_btn and sfx and "bgm_enabled" in sfx:
		_bgm_btn.text = L10n.t("ui.pause.bgm_on" if sfx.bgm_enabled else "ui.pause.bgm_off")

	_refresh_loadout(game)


func _refresh_loadout(game: Node) -> void:
	var player := get_tree().get_first_node_in_group("player")
	_loadout_descs.clear()
	var titles: Array[String] = []

	if is_instance_valid(player):
		var lv: int = game.level if game else 1
		var dmg: int = player.bullet_damage if "bullet_damage" in player else 1
		var pierce: int = player.bullet_pierce if "bullet_pierce" in player else 0
		var multi: int = player.multi_shot if "multi_shot" in player else 1
		var ammo: int = player.ammo_in_mag if "ammo_in_mag" in player else 24
		var mag: int = player.mag_size if "mag_size" in player else 24
		var rel: float = player.reload_time if "reload_time" in player else 1.45
		titles.append(L10n.t("ui.pause.item_primary", {"lv": lv, "ammo": ammo, "mag": mag}))
		_loadout_descs.append(L10n.t("ui.pause.desc_primary", {"dmg": dmg, "pierce": pierce, "multi": multi, "rel": "%.2f" % rel}))

		var spd: int = roundi(player.move_speed) if "move_speed" in player else 100
		var pick: int = roundi(player.pickup_radius) if "pickup_radius" in player else 36
		titles.append(L10n.t("ui.pause.item_mobility", {"spd": spd}))
		_loadout_descs.append(L10n.t("ui.pause.desc_mobility", {"spd": spd, "pick": pick}))

		var hp_cur: int = player.hp if "hp" in player else 4
		var hp_max: int = player.max_hp if "max_hp" in player else 4
		var u_dur: float = player.ult_duration if "ult_duration" in player else 2.0
		var u_dmg: int = player.ult_missile_damage if "ult_missile_damage" in player else 2
		var u_cd: float = game.ult_cooldown if (game and "ult_cooldown" in game) else 18.0
		titles.append(L10n.t("ui.pause.item_armor", {"hp": hp_cur, "max": hp_max}))
		_loadout_descs.append(L10n.t("ui.pause.desc_armor", {"hp": hp_cur, "max": hp_max, "dur": "%.1f" % u_dur, "udmg": u_dmg}))

		titles.append(L10n.t("ui.pause.item_burst", {"cd": "%.0f" % u_cd}))
		_loadout_descs.append(L10n.t("ui.pause.desc_burst", {"dur": "%.1f" % u_dur, "dmg": u_dmg, "cd": "%.0f" % u_cd}))

		var pod := player.get_node_or_null("MissilePod")
		if pod and pod.unlocked:
			var m_lv := maxi(1, int(pod.salvo_count / 2))
			titles.append(L10n.t("ui.pause.item_missile", {"lv": m_lv}))
			_loadout_descs.append(L10n.t("ui.pause.desc_missile", {"count": pod.salvo_count, "dmg": pod.missile_damage, "cd": "%.1f" % pod.reload_time}))
		else:
			titles.append(L10n.t("ui.pause.locked_name"))
			_loadout_descs.append(L10n.t("ui.pause.locked_desc"))

		var w: Node = player._weapons if ("_weapons" in player and player._weapons) else null
		var fb: Node = w.funnel_bit if (w and "funnel_bit" in w) else null
		if is_instance_valid(fb) and fb.bit_count > 0:
			var f_shots: int = fb.shots_per_fire if "shots_per_fire" in fb else 1
			titles.append(L10n.t("ui.pause.item_funnel", {"count": fb.bit_count}))
			_loadout_descs.append(L10n.t("ui.pause.desc_funnel", {"dmg": fb.damage, "shots": f_shots, "cd": "%.1f" % fb.fire_interval}))
		else:
			titles.append(L10n.t("ui.pause.locked_name"))
			_loadout_descs.append(L10n.t("ui.pause.locked_desc"))

		var emp: Node = w.emp_emitter if (w and "emp_emitter" in w) else null
		if is_instance_valid(emp) and emp.level > 0:
			titles.append(L10n.t("ui.pause.item_emp", {"lv": emp.level}))
			_loadout_descs.append(L10n.t("ui.pause.desc_emp", {"rad": int(emp.radius), "dmg": emp.damage, "cd": "%.1f" % emp.cooldown}))
		else:
			titles.append(L10n.t("ui.pause.locked_name"))
			_loadout_descs.append(L10n.t("ui.pause.locked_desc"))

	for i in _loadout_btns.size():
		if i < titles.size():
			_loadout_btns[i].visible = true
			_loadout_btns[i].text = titles[i]
		else:
			_loadout_btns[i].visible = false
	_refresh_loadout_detail()


func _refresh_loadout_detail() -> void:
	if _desc_lbl and _sel_idx >= 0 and _sel_idx < _loadout_descs.size():
		_desc_lbl.text = _loadout_descs[_sel_idx]
