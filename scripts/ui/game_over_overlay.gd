extends Control
## 遊戲結束畫面：顯示本局戰績、是否破最高紀錄，提供再次出擊與返回標題。

signal retry_requested
signal retry_stage_requested
signal return_to_title_requested

@onready var header_label: Label = $Panel/Header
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
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(func(_l: String) -> void:
			if visible:
				_refresh()
		)


func open() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.commit_high_score()
	_refresh()
	visible = true
	get_tree().paused = true
	PixelFontHelper.animate_open($Panel)
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx:
		if sfx.has_method("stop_bgm"):
			sfx.stop_bgm()
		if sfx.has_method("play"):
			sfx.play(&"game_over", 1.0, 200)


func _refresh() -> void:
	header_label.text = L10n.t("ui.gameover.header")
	title_btn.text = L10n.t("ui.gameover.title")
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		var is_camp: bool = "campaign_mode" in game and game.campaign_mode
		var st_num: int = (game.stage_index + 1) if "stage_index" in game else 1
		retry_btn.text = L10n.t("ui.gameover.retry_stage", {"stage": st_num}) if is_camp else L10n.t("ui.gameover.retry_all")
		var t_total := maxi(0, int(game.elapsed_time))
		var t_best := maxi(0, int(game.best_time))
		var t_str := "%02d:%02d" % [int(t_total / 60), t_total % 60]
		var b_str := "%02d:%02d" % [int(t_best / 60), t_best % 60]
		var tag := L10n.t("ui.gameover.new_best") if game.is_new_record else ""
		stats_label.text = L10n.t("ui.gameover.stats", {"wave": game.wave, "lv": game.level, "score": "%05d" % game.score, "time": t_str, "tag": tag})
		record_label.text = L10n.t("ui.gameover.record", {"score": "%05d" % game.high_score, "time": b_str})
