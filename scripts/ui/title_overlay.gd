extends Control
## 標題畫面（4 色階復古風格）：支援出擊機體選擇、色盤切換、顯示最高分。

signal start_requested
signal continue_requested

var player: Node
var _continue_btn: Button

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


func open() -> void:
	visible = true
	get_tree().paused = true
	_refresh()


func _refresh() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var hs: int = game.high_score if game else 0
	record_label.text = "最高紀錄：%05d" % hs

	if is_instance_valid(player):
		var m_name := "雙肩軌道砲" if player.get_mecha_short_name() != "DOG" else "重裝眼鏡狗"
		var idx: int = player.mecha_index
		var trait_str := ""
		if idx >= 0 and idx < player.mechas.size() and player.mechas[idx]:
			preview_tex.texture = player.mechas[idx].tex_idle_0
			trait_str = player.mechas[idx].weapon_desc
		mecha_btn.text = "機體：%s (%s)" % [m_name, trait_str] if not trait_str.is_empty() else ("機體：%s" % m_name)

	var pal := get_node_or_null("/root/Palette")
	if pal:
		var idx: int = pal.current_index
		var p_names := ["DMG綠", "冷白灰", "琥珀棕"]
		var p_str: String = p_names[idx] if idx < p_names.size() else pal.get_palette_name()
		palette_btn.text = "色盤：%s" % p_str
	if game and "campaign_mode" in game:
		var sc_cnt: int = game.stage_count if "stage_count" in game else 4
		mode_btn.text = ("模式：戰役%d關" % sc_cnt) if game.campaign_mode else "模式：無盡生存"
	var has_save: bool = game != null and game.has_method("has_campaign_checkpoint") and game.has_campaign_checkpoint()
	if _continue_btn:
		_continue_btn.visible = has_save
		if has_save:
			var snap: Dictionary = game.load_campaign_checkpoint()
			var sv_stage := int(snap.get("stage_index", 0)) + 1
			_continue_btn.text = "繼續(第%d關)" % sv_stage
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
