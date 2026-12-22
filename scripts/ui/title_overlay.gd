extends Control
## 標題畫面（階段 4 改版）：分段選擇（機體/模式/色盤/語言）、機體能力卡與固定操作按鈕。

signal start_requested
signal continue_requested

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var player: Node
var _continue_btn: Button
var _lang_btns: Array[Button] = []
var _mecha_btns: Array[Button] = []
var _mode_btns: Array[Button] = []
var _pal_btns: Array[Button] = []

var _preview_tex: TextureRect
var _card_name_lbl: Label
var _card_desc_lbl: Label
var _stat_bars: Control
var _spd_lv: int = 3
var _arm_lv: int = 3
var _fpw_lv: int = 3

var _splash: ColorRect
var _splash_lbl: Label
var _splash_age: float = 0.0
static var _splash_seen: bool = false

@onready var start_btn: Button = $Panel/StartBtn
@onready var record_label: Label = $Panel/Record
@onready var sub_title_label: Label = $Panel/SubTitle
@onready var hint_label: Label = $Panel/Hint


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_build_controls()
	PixelFontHelper.apply_to_tree(self)
	start_btn.pressed.connect(_on_start_pressed)

	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_signal("palette_changed"):
		pal.palette_changed.connect(func(_i: int) -> void: _refresh())
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void: _refresh())


func _build_controls() -> void:
	var panel := $Panel

	# 右上角語言分段鈕：[中文] [EN]
	for i in 2:
		var lb := _make_seg_btn(Vector2(254.0 + float(i) * 41.0, 7.0), Vector2(39.0, 18.0), 10)
		var target_lang := "zh" if i == 0 else "en"
		lb.text = "中文" if i == 0 else "EN"
		lb.pressed.connect(func() -> void:
			if L10n:
				L10n.set_language(target_lang)
		)
		panel.add_child(lb)
		_lang_btns.append(lb)

	# 機體分段鈕（2 選）
	for i in 2:
		var mb := _make_seg_btn(Vector2(16.0 + float(i) * 159.0, 64.0), Vector2(153.0, 22.0), 11)
		var idx := i
		mb.pressed.connect(func() -> void: _select_mecha(idx))
		panel.add_child(mb)
		_mecha_btns.append(mb)

	# 機體能力卡（預覽圖 + 名稱 + 定位一句 + 速度/裝甲/火力三條能力條）
	var card := ColorRect.new()
	card.position = Vector2(16.0, 90.0)
	card.size = Vector2(312.0, 76.0)
	card.color = S1
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(card)

	var card_inner := ColorRect.new()
	card_inner.position = Vector2(2.0, 2.0)
	card_inner.size = Vector2(308.0, 72.0)
	card_inner.color = S3
	card_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(card_inner)

	var pbox := ColorRect.new()
	pbox.position = Vector2(8.0, 8.0)
	pbox.size = Vector2(60.0, 60.0)
	pbox.color = S2
	pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pbox)

	_preview_tex = TextureRect.new()
	_preview_tex.position = Vector2(8.0, 8.0)
	_preview_tex.size = Vector2(44.0, 44.0)
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pbox.add_child(_preview_tex)

	_card_name_lbl = Label.new()
	_card_name_lbl.position = Vector2(76.0, 5.0)
	_card_name_lbl.size = Vector2(228.0, 16.0)
	_card_name_lbl.clip_text = true
	_card_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_card_name_lbl.add_theme_font_size_override("font_size", 12)
	_card_name_lbl.add_theme_color_override("font_color", S0)
	card.add_child(_card_name_lbl)

	_card_desc_lbl = Label.new()
	_card_desc_lbl.position = Vector2(76.0, 21.0)
	_card_desc_lbl.size = Vector2(228.0, 14.0)
	_card_desc_lbl.clip_text = true
	_card_desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_card_desc_lbl.add_theme_font_size_override("font_size", 10)
	_card_desc_lbl.add_theme_color_override("font_color", S1)
	card.add_child(_card_desc_lbl)

	_stat_bars = Control.new()
	_stat_bars.position = Vector2(76.0, 36.0)
	_stat_bars.size = Vector2(228.0, 34.0)
	_stat_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_bars.draw.connect(_draw_stat_bars)
	card.add_child(_stat_bars)

	# 模式分段鈕（戰役 / 無盡）
	for i in 2:
		var md := _make_seg_btn(Vector2(16.0 + float(i) * 159.0, 172.0), Vector2(153.0, 22.0), 11)
		var is_camp := (i == 0)
		md.pressed.connect(func() -> void: _select_mode(is_camp))
		panel.add_child(md)
		_mode_btns.append(md)

	# 色盤分段鈕（3 選）
	for i in 3:
		var pb := _make_seg_btn(Vector2(16.0 + float(i) * 105.0, 198.0), Vector2(102.0, 22.0), 10)
		var idx := i
		pb.pressed.connect(func() -> void: _select_palette(idx))
		panel.add_child(pb)
		_pal_btns.append(pb)

	# 固定左側繼續按鈕（有無存檔都不跳動）
	_continue_btn = Button.new()
	_continue_btn.position = Vector2(16.0, 226.0)
	_continue_btn.size = Vector2(153.0, 30.0)
	_continue_btn.clip_text = true
	_continue_btn.add_theme_font_size_override("font_size", 11)
	_continue_btn.pressed.connect(_on_continue_pressed)
	panel.add_child(_continue_btn)

	# 首頁像素 LOGO 啟動頁（點擊或按任意鍵進入選單）
	_splash = ColorRect.new()
	_splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash.color = S3
	_splash.mouse_filter = Control.MOUSE_FILTER_STOP
	_splash.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_dismiss_splash()
	)
	add_child(_splash)

	var logo_tex := TextureRect.new()
	logo_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo_tex.texture = load("res://art/ui/title_logo.png") as Texture2D
	logo_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash.add_child(logo_tex)

	_splash_lbl = Label.new()
	_splash_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_splash_lbl.offset_top = -36.0
	_splash_lbl.offset_bottom = -14.0
	_splash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_splash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_splash_lbl.add_theme_font_size_override("font_size", 12)
	_splash_lbl.add_theme_color_override("font_color", S0)
	_splash.add_child(_splash_lbl)


func _make_seg_btn(pos: Vector2, sz: Vector2, font_sz: int) -> Button:
	var btn := Button.new()
	btn.position = pos
	btn.size = sz
	btn.clip_text = true
	btn.custom_minimum_size = Vector2.ZERO
	btn.add_theme_font_size_override("font_size", font_sz)
	return btn


func _style_segment(btn: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = S2 if active else S3
	sb.border_color = S0 if active else S2
	sb.set_border_width_all(2 if active else 1)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_color_override("font_color", S0 if active else S1)
	btn.add_theme_color_override("font_hover_color", S0)
	btn.add_theme_color_override("font_focus_color", S0)


func _process(delta: float) -> void:
	if _splash and _splash.visible:
		_splash_age += delta
		if _splash_lbl:
			_splash_lbl.modulate = S0 if int(_splash_age * 2.5) % 2 == 0 else S1


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _splash or not _splash.visible:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_dismiss_splash()
		get_viewport().set_input_as_handled()


func _dismiss_splash() -> void:
	if not _splash or not _splash.visible:
		return
	_splash_seen = true
	_splash.visible = false
	$Panel.visible = true
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"radio_open", 0.0, 120)
	_refresh()


func open() -> void:
	visible = true
	get_tree().paused = true
	if _splash and not _splash_seen:
		_splash_age = 0.0
		_splash.visible = true
		$Panel.visible = false
	elif _splash:
		_splash.visible = false
		$Panel.visible = true
	_refresh()


func _refresh() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if _splash_lbl:
		_splash_lbl.text = L10n.t("ui.title.press_start")
	var hs: int = game.high_score if game else 0
	record_label.text = L10n.t("ui.title.record_short", {"score": "%05d" % hs})
	if sub_title_label:
		sub_title_label.text = L10n.t("ui.title.subtitle")

	# 語言分段高亮
	for i in _lang_btns.size():
		_style_segment(_lang_btns[i], (i == 0 and L10n.lang == "zh") or (i == 1 and L10n.lang == "en"))

	# 機體分段與能力卡
	if is_instance_valid(player):
		var cur_idx: int = player.mecha_index
		for i in _mecha_btns.size():
			var m_lbl := "MECH %d" % (i + 1)
			if i < player.mechas.size() and player.mechas[i]:
				m_lbl = L10n.t(player.mechas[i].display_name)
			_mecha_btns[i].text = m_lbl
			_style_segment(_mecha_btns[i], i == cur_idx)
		if cur_idx >= 0 and cur_idx < player.mechas.size() and player.mechas[cur_idx]:
			var m: MechaData = player.mechas[cur_idx]
			_preview_tex.texture = m.tex_idle_0
			_card_name_lbl.text = L10n.t(m.display_name)
			_card_desc_lbl.text = L10n.t(m.weapon_desc)
			_spd_lv = clampi(roundi((m.move_speed - 50.0) / 15.0), 1, 5)
			_arm_lv = clampi(roundi(float(m.max_hp) / 1.6), 1, 5)
			var dps := float(m.bullet_damage) / maxf(0.05, m.fire_cooldown)
			_fpw_lv = clampi(roundi(dps / 1.8), 1, 5)
			if _stat_bars:
				_stat_bars.queue_redraw()

	# 模式分段
	var is_camp: bool = game.campaign_mode if (game and "campaign_mode" in game) else true
	var sc_cnt: int = game.stage_count if (game and "stage_count" in game) else 4
	if _mode_btns.size() >= 2:
		_mode_btns[0].text = L10n.t("ui.title.mode_camp_short", {"count": sc_cnt})
		_mode_btns[1].text = L10n.t("ui.title.mode_end_short")
		_style_segment(_mode_btns[0], is_camp)
		_style_segment(_mode_btns[1], not is_camp)

	# 色盤分段
	var pal := get_node_or_null("/root/Palette")
	var pal_idx: int = pal.current_index if pal else 0
	var p_keys := ["ui.palette.green", "ui.palette.gray", "ui.palette.amber"]
	for i in _pal_btns.size():
		_pal_btns[i].text = L10n.t(p_keys[i])
		_style_segment(_pal_btns[i], i == pal_idx)

	# 固定位置繼續／開始按鈕
	start_btn.text = L10n.t("ui.title.start")
	var has_save: bool = game != null and game.has_method("has_campaign_checkpoint") and game.has_campaign_checkpoint()
	if _continue_btn:
		_continue_btn.disabled = not has_save
		if has_save:
			var snap: Dictionary = game.load_campaign_checkpoint()
			var sv_stage := int(snap.get("stage_index", 0)) + 1
			_continue_btn.text = L10n.t("ui.title.continue", {"stage": sv_stage})
			_continue_btn.modulate = Color.WHITE
		else:
			_continue_btn.text = L10n.t("ui.title.no_save")
			_continue_btn.modulate = Color(0.6, 0.6, 0.6)

	# 依裝置顯示提示
	var is_touch := DisplayServer.is_touchscreen_available()
	if not is_touch and is_instance_valid(player) and "touch_controls" in player and is_instance_valid(player.touch_controls) and "_touch_enabled" in player.touch_controls:
		is_touch = bool(player.touch_controls._touch_enabled)
	if hint_label:
		hint_label.text = L10n.t("ui.title.hint_touch" if is_touch else "ui.title.hint")


func _draw_stat_bars() -> void:
	if not _stat_bars:
		return
	var font := PixelFontHelper.get_crisp_font()
	var rows := [
		[L10n.t("ui.stat.spd"), _spd_lv],
		[L10n.t("ui.stat.arm"), _arm_lv],
		[L10n.t("ui.stat.fpw"), _fpw_lv],
	]
	for r in rows.size():
		var ry := float(r * 11)
		_stat_bars.draw_string(font, Vector2(0.0, ry + 9.0), str(rows[r][0]), HORIZONTAL_ALIGNMENT_LEFT, 42.0, 10, S1)
		var lv := int(rows[r][1])
		for b in 5:
			var bx := 44.0 + float(b * 20)
			if b < lv:
				_stat_bars.draw_rect(Rect2(bx, ry + 2.0, 16.0, 7.0), S0)
			else:
				_stat_bars.draw_rect(Rect2(bx, ry + 2.0, 16.0, 7.0), S2, false, 1.0)


func _select_mecha(idx: int) -> void:
	if is_instance_valid(player) and player.has_method("_apply_mecha") and idx >= 0 and idx < player.mechas.size():
		player._apply_mecha(idx)
		_refresh()


func _select_mode(is_camp: bool) -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if _splash_lbl:
		_splash_lbl.text = L10n.t("ui.title.press_start")
	if game and "campaign_mode" in game:
		game.campaign_mode = is_camp
		_refresh()


func _select_palette(idx: int) -> void:
	var pal := get_node_or_null("/root/Palette")
	if pal:
		pal.apply_palette(idx)
		_refresh()


func _on_continue_pressed() -> void:
	visible = false
	get_tree().paused = false
	continue_requested.emit()


func _on_start_pressed() -> void:
	visible = false
	get_tree().paused = false
	start_requested.emit()
