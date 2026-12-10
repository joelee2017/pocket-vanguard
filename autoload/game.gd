extends Node
## 全域遊戲狀態（Autoload: Game）

signal score_changed(new_score: int)
signal wave_changed(new_wave: int)
signal exp_changed(exp: int, exp_to_next: int, level: int)
signal level_up_requested(new_level: int)
signal enemy_killed(pos: Vector2, drop_count: int, exp_per_drop: int)

var score: int = 0
var wave: int = 1
var level: int = 1
var exp: int = 0
var exp_to_next: int = 10


func _enter_tree() -> void:
	add_to_group("game_state")


func reset() -> void:
	score = 0
	wave = 1
	level = 1
	exp = 0
	exp_to_next = 10
	score_changed.emit(score)
	wave_changed.emit(wave)
	exp_changed.emit(exp, exp_to_next, level)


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


func notify_enemy_killed(pos: Vector2, score_value: int, drop_count: int, exp_per_drop: int) -> void:
	add_score(score_value)
	enemy_killed.emit(pos, drop_count, exp_per_drop)
