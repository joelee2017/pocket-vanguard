extends Control
## 遊戲結束畫面：顯示本局戰績、是否破最高紀錄，提供再次出擊與返回標題。

signal retry_requested
signal return_to_title_requested

@onready var stats_label: Label = $Panel/Stats
@onready var record_label: Label = $Panel/Record
@onready var retry_btn: Button = $Panel/RetryBtn
@onready var title_btn: Button = $Panel/TitleBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	PixelFontHelper.apply_to_tree(self)
	retry_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		retry_requested.emit()
	)
	title_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		return_to_title_requested.emit()
	)


func open() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.commit_high_score()
		stats_label.text = "生存波次：第 %d 波   最終等級：LV.%d\n本局分數：%05d" % [game.wave, game.level, game.score]
		if game.is_new_record:
			record_label.text = "★ 刷新最高紀錄：%05d ★" % game.high_score
		else:
			record_label.text = "最高紀錄：%05d" % game.high_score
	visible = true
	get_tree().paused = true
