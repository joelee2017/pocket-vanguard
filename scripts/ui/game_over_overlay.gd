extends Control
## 遊戲結束畫面：顯示本局戰績、是否破最高紀錄，提供再次出擊與返回標題。

signal retry_requested
signal retry_stage_requested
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
		var g := get_tree().get_first_node_in_group("game_state")
		if g and "campaign_mode" in g and g.campaign_mode:
			retry_stage_requested.emit()
		else:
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
		retry_btn.text = "重打本關" if ("campaign_mode" in game and game.campaign_mode) else "再次出擊"
		game.commit_high_score()
		var t_total := maxi(0, int(game.elapsed_time))
		var t_best := maxi(0, int(game.best_time))
		var t_str := "%02d:%02d" % [int(t_total / 60), t_total % 60]
		var b_str := "%02d:%02d" % [int(t_best / 60), t_best % 60]
		stats_label.text = "第 %d 波  LV.%d  時間:%s\n本局分數：%05d" % [game.wave, game.level, t_str, game.score]
		if game.is_new_record:
			record_label.text = "[新紀錄] %05d (最長 %s)" % [game.high_score, b_str]
		else:
			record_label.text = "最高分：%05d (最長 %s)" % [game.high_score, b_str]
	visible = true
	get_tree().paused = true
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx:
		if sfx.has_method("stop_bgm"):
			sfx.stop_bgm()
		if sfx.has_method("play"):
			sfx.play(&"game_over", 1.0, 200)
