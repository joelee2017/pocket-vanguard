extends Control
## 暫停選單：按 Esc / P 切換，提供繼續作戰、切換色盤與返回標題。

signal return_to_title_requested

var block_toggle: Callable  ## 外部回呼：若正在標題/升級/結算畫面則禁止暫停

@onready var header_label: Label = $Panel/Header
@onready var status_label: Label = $Panel/Status
@onready var resume_btn: Button = $Panel/ResumeBtn
@onready var palette_btn: Button = $Panel/PaletteBtn
@onready var title_btn: Button = $Panel/TitleBtn

var _sfx_btn: Button
var _bgm_btn: Button
var _lang_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	PixelFontHelper.apply_to_tree(self)
	resume_btn.pressed.connect(_resume)
	palette_btn.pressed.connect(_cycle_palette)
	_sfx_btn = Button.new()
	_sfx_btn.position = Vector2(15.0, 106.0)
	_sfx_btn.size = Vector2(58.0, 30.0)
	_sfx_btn.clip_text = true
	_sfx_btn.add_theme_font_size_override("font_size", 10)
	_sfx_btn.pressed.connect(_toggle_sfx)
	$Panel.add_child(_sfx_btn)
	PixelFontHelper.style_button(_sfx_btn)
	_sfx_btn.add_theme_font_override("font", PixelFontHelper.get_crisp_font())

	_bgm_btn = Button.new()
	_bgm_btn.position = Vector2(76.0, 106.0)
	_bgm_btn.size = Vector2(58.0, 30.0)
	_bgm_btn.clip_text = true
	_bgm_btn.add_theme_font_size_override("font_size", 10)
	_bgm_btn.pressed.connect(_toggle_bgm)
	$Panel.add_child(_bgm_btn)
	PixelFontHelper.style_button(_bgm_btn)
	_bgm_btn.add_theme_font_override("font", PixelFontHelper.get_crisp_font())

	palette_btn.clip_text = true
	palette_btn.custom_minimum_size = Vector2.ZERO
	palette_btn.position = Vector2(137.0, 106.0)
	palette_btn.size = Vector2(58.0, 30.0)
	palette_btn.add_theme_font_size_override("font_size", 10)

	_lang_btn = Button.new()
	_lang_btn.position = Vector2(198.0, 106.0)
	_lang_btn.size = Vector2(58.0, 30.0)
	_lang_btn.clip_text = true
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
	title_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		return_to_title_requested.emit()
	)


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


func _resume() -> void:
	visible = false
	get_tree().paused = false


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
