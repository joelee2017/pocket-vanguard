extends Control
## 暫停選單：按 Esc / P 切換，提供繼續作戰、切換色盤與返回標題。

signal return_to_title_requested

var block_toggle: Callable  ## 外部回呼：若正在標題/升級/結算畫面則禁止暫停

@onready var status_label: Label = $Panel/Status
@onready var resume_btn: Button = $Panel/ResumeBtn
@onready var palette_btn: Button = $Panel/PaletteBtn
@onready var title_btn: Button = $Panel/TitleBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	PixelFontHelper.apply_to_tree(self)
	resume_btn.pressed.connect(_resume)
	palette_btn.pressed.connect(_cycle_palette)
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


func _cycle_palette() -> void:
	var pal := get_node_or_null("/root/Palette")
	if pal:
		pal.apply_palette((pal.current_index + 1) % pal.PALETTES.size())
		_refresh()


func _refresh() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var w: int = game.wave if game else 1
	var lv: int = game.level if game else 1
	var sc: int = game.score if game else 0
	status_label.text = "第 %d 波  LV.%d  分數:%d" % [w, lv, sc]

	var pal := get_node_or_null("/root/Palette")
	if pal:
		var idx: int = pal.current_index
		var p_names := ["DMG 經典綠", "掌機冷白灰", "琥珀戰術"]
		var p_str: String = p_names[idx] if idx < p_names.size() else pal.get_palette_name()
		palette_btn.text = "切換色盤：%s" % p_str
