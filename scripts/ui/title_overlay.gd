extends Control
## 標題畫面（4 色階復古風格）：支援出擊機體選擇、色盤切換、顯示最高分。

signal start_requested
signal continue_requested

var player: Node
var _continue_btn: Button
var _lang_btn: Button
var _mecha_title_lbl: Label
var _mecha_desc_lbl: Label
@onready var sub_title_label: Label = $Panel/SubTitle
@onready var hint_label: Label = $Panel/Hint

@onready var preview_tex: TextureRect = $Panel/PreviewBox/Sprite
@onready var mecha_btn: Button = $Panel/MechaBtn
@onready var mode_btn: Button = $Panel/ModeBtn
@onready var palette_btn: Button = $Panel/PaletteBtn
@onready var start_btn: Button = $Panel/StartBtn
@onready var record_label: Label = $Panel/Record


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	PixelFontHelper.apply_to_tree(self)
	start_btn.pressed.connect(_on_start_pressed)
	mecha_btn.pressed.connect(_on_mecha_pressed)
	mode_btn.pressed.connect(_on_mode_pressed)
	palette_btn.pressed.connect(_on_palette_pressed)

	# 機體按鈕改兩行（第一行機體名、第二行定位說明，文字預算 <= 容器寬 85%）
	mecha_btn.text = ""
	_mecha_title_lbl = Label.new()
	_mecha_title_lbl.position = Vector2(6.0, 2.0)
	_mecha_title_lbl.size = Vector2(248.0, 16.0)
	_mecha_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mecha_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mecha_title_lbl.clip_text = true
	_mecha_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mecha_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mecha_title_lbl.add_theme_font_size_override("font_size", 12)
	_mecha_title_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	mecha_btn.add_child(_mecha_title_lbl)

	_mecha_desc_lbl = Label.new()
	_mecha_desc_lbl.position = Vector2(6.0, 18.0)
	_mecha_desc_lbl.size = Vector2(248.0, 15.0)
	_mecha_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mecha_desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mecha_desc_lbl.clip_text = true
	_mecha_desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mecha_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mecha_desc_lbl.add_theme_font_size_override("font_size", 10)
	_mecha_desc_lbl.add_theme_color_override("font_color", Color(0.66, 0.66, 0.66))
	mecha_btn.add_child(_mecha_desc_lbl)
	PixelFontHelper.apply_to_tree(mecha_btn)

	_continue_btn = Button.new()
	_continue_btn.position = Vector2(42.0, 226.0)
	_continue_btn.size = Vector2(126.0, 30.0)
	_continue_btn.add_theme_font_size_override("font_size", 11)
	_continue_btn.pressed.connect(_on_continue_pressed)
	$Panel.add_child(_continue_btn)
	PixelFontHelper.style_button(_continue_btn)
	_continue_btn.add_theme_font_override("font", PixelFontHelper.get_crisp_font())

	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_signal("palette_changed"):
		pal.palette_changed.connect(func(_i: int) -> void: _refresh())

	_lang_btn = Button.new()
	_lang_btn.position = Vector2(278.0, 8.0)
	_lang_btn.size = Vector2(58.0, 22.0)
	_lang_btn.add_theme_font_size_override("font_size", 10)
	_lang_btn.pressed.connect(func() -> void:
		if L10n:
			L10n.toggle_language()
	)
	$Panel.add_child(_lang_btn)
	PixelFontHelper.style_button(_lang_btn)
	_lang_btn.add_theme_font_override("font", PixelFontHelper.get_crisp_font())
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void: _refresh())


func open() -> void:
	visible = true
	get_tree().paused = true
	_refresh()


func _refresh() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var hs: int = game.high_score if game else 0
	record_label.text = L10n.t("ui.title.record", {"score": "%05d" % hs})
	if sub_title_label:
		sub_title_label.text = L10n.t("ui.title.subtitle")
	if hint_label:
		hint_label.text = L10n.t("ui.title.hint")
	if _lang_btn:
		_lang_btn.text = "中文/EN" if L10n.lang == "zh" else "EN/中文"

	if is_instance_valid(player):
		var idx: int = player.mecha_index
		var m_name := L10n.t("mecha.ranger.name")
		var trait_str := ""
		if idx >= 0 and idx < player.mechas.size() and player.mechas[idx]:
			preview_tex.texture = player.mechas[idx].tex_idle_0
			m_name = L10n.t(player.mechas[idx].display_name)
			trait_str = L10n.t(player.mechas[idx].weapon_desc)
		if _mecha_title_lbl:
			_mecha_title_lbl.text = L10n.t("ui.title.mecha_line", {"name": m_name})
		if _mecha_desc_lbl:
			_mecha_desc_lbl.text = trait_str

	var pal := get_node_or_null("/root/Palette")
	if pal:
		var idx: int = pal.current_index
		var p_keys := ["ui.palette.green", "ui.palette.gray", "ui.palette.amber"]
		var p_str: String = L10n.t(p_keys[idx]) if idx < p_keys.size() else pal.get_palette_name()
		palette_btn.text = L10n.t("ui.title.palette_line", {"name": p_str})
	if game and "campaign_mode" in game:
		var sc_cnt: int = game.stage_count if "stage_count" in game else 4
		mode_btn.text = L10n.t("ui.title.mode_campaign", {"count": sc_cnt}) if game.campaign_mode else L10n.t("ui.title.mode_endless")
	start_btn.text = L10n.t("ui.title.start")
	var has_save: bool = game != null and game.has_method("has_campaign_checkpoint") and game.has_campaign_checkpoint()
	if _continue_btn:
		_continue_btn.visible = has_save
		if has_save:
			var snap: Dictionary = game.load_campaign_checkpoint()
			var sv_stage := int(snap.get("stage_index", 0)) + 1
			_continue_btn.text = L10n.t("ui.title.continue", {"stage": sv_stage})
			start_btn.position = Vector2(176.0, 226.0)
			start_btn.size = Vector2(126.0, 30.0)
		else:
			start_btn.position = Vector2(72.0, 226.0)
			start_btn.size = Vector2(200.0, 30.0)


func _on_mecha_pressed() -> void:
	if is_instance_valid(player) and player.has_method("_apply_mecha") and not player.mechas.is_empty():
		player._apply_mecha((player.mecha_index + 1) % player.mechas.size())
		_refresh()


func _on_mode_pressed() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "campaign_mode" in game:
		game.campaign_mode = not game.campaign_mode
		_refresh()


func _on_palette_pressed() -> void:
	var pal := get_node_or_null("/root/Palette")
	if pal:
		pal.apply_palette((pal.current_index + 1) % pal.PALETTES.size())
		_refresh()


func _on_continue_pressed() -> void:
	visible = false
	get_tree().paused = false
	continue_requested.emit()


func _on_start_pressed() -> void:
	visible = false
	get_tree().paused = false
	start_requested.emit()
