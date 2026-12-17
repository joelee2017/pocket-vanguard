extends Node
## 全域遊戲狀態（Autoload: Game）

signal score_changed(new_score: int)
signal wave_changed(new_wave: int)
signal exp_changed(exp: int, exp_to_next: int, level: int)
signal level_up_requested(new_level: int)
signal enemy_killed(pos: Vector2, drop_count: int, exp_per_drop: int)
signal boss_killed(pos: Vector2)
signal ult_changed(charge: int, max_charge: int)

const SAVE_PATH := "user://save.cfg"

var score: int = 0
var high_score: int = 0
var is_new_record: bool = false
var elapsed_time: float = 0.0
var best_time: float = 0.0
var is_new_best_time: bool = false
var wave: int = 1
var level: int = 1
var exp: int = 0
var exp_to_next: int = 10
var ult_charge: int = 0
var ult_max: int = 20
var skip_title_once: bool = false
var selected_mecha_index: int = 1
var campaign_mode: bool = true
var stage_index: int = 0
var stage_count: int = 4


func _enter_tree() -> void:
	add_to_group("game_state")
	load_high_score()


func reset() -> void:
	score = 0
	is_new_record = false
	elapsed_time = 0.0
	is_new_best_time = false
	wave = 1
	level = 1
	exp = 0
	exp_to_next = 10
	ult_charge = 0
	stage_index = 0
	score_changed.emit(score)
	wave_changed.emit(wave)
	exp_changed.emit(exp, exp_to_next, level)
	ult_changed.emit(ult_charge, ult_max)


func load_high_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		high_score = int(cfg.get_value("records", "high_score", 0))
		best_time = float(cfg.get_value("records", "best_time", 0.0))


func commit_high_score() -> void:
	var changed := false
	if score > high_score:
		high_score = score
		is_new_record = true
		changed = true
	if elapsed_time > best_time:
		best_time = elapsed_time
		is_new_best_time = true
		changed = true
	if changed:
		var cfg := ConfigFile.new()
		cfg.set_value("records", "high_score", high_score)
		cfg.set_value("records", "best_time", best_time)
		cfg.save(SAVE_PATH)


static func format_time(sec: float) -> String:
	var total := maxi(0, int(sec))
	return "%02d:%02d" % [int(total / 60), total % 60]


func add_exp(amount: int) -> void:
	exp += amount
	while exp >= exp_to_next:
		exp -= exp_to_next
		level += 1
		exp_to_next = roundi(float(exp_to_next) * 1.45)
		level_up_requested.emit(level)
	exp_changed.emit(exp, exp_to_next, level)


func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


func set_wave(new_wave: int) -> void:
	if wave != new_wave:
		wave = new_wave
		wave_changed.emit(wave)


func notify_enemy_killed(pos: Vector2, score_value: int, drop_count: int, exp_per_drop: int, is_boss: bool = false) -> void:
	add_score(score_value)
	enemy_killed.emit(pos, drop_count, exp_per_drop)
	if ult_charge < ult_max:
		ult_charge = mini(ult_max, ult_charge + (5 if is_boss else 1))
		ult_changed.emit(ult_charge, ult_max)
	if is_boss:
		boss_killed.emit(pos)


func consume_ult() -> bool:
	if ult_charge < ult_max:
		return false
	ult_charge = 0
	ult_changed.emit(ult_charge, ult_max)
	return true
