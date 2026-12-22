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
var best_clear_time: float = 0.0
var is_new_best_clear: bool = false
var stage_grades: Dictionary = {}
var run_stage_grades: Dictionary = {}
var wave: int = 1
var level: int = 1
var exp: int = 0
var exp_to_next: int = 10
var ult_charge: int = 18
var ult_max: int = 18
var ult_cooldown: float = 18.0
var ult_cooldown_left: float = 0.0
var skip_title_once: bool = false
var selected_mecha_index: int = 1
var campaign_mode: bool = true
var stage_index: int = 0
var stage_count: int = 4
var stage_kills: int = 0
var stage_hits: int = 0
var stage_time: float = 0.0
var stage_retry_count: int = 0
var stage_snapshot: Dictionary = {}
var resume_campaign_pending: bool = false
var retry_stage_pending: bool = false


func _enter_tree() -> void:
	add_to_group("game_state")
	load_high_score()


func reset() -> void:
	score = 0
	is_new_record = false
	elapsed_time = 0.0
	is_new_best_time = false
	is_new_best_clear = false
	wave = 1
	level = 1
	exp = 0
	exp_to_next = 10
	ult_cooldown = 18.0
	ult_cooldown_left = 0.0
	ult_charge = ult_max
	stage_index = 0
	stage_kills = 0
	stage_hits = 0
	stage_time = 0.0
	stage_retry_count = 0
	run_stage_grades.clear()
	score_changed.emit(score)
	wave_changed.emit(wave)
	exp_changed.emit(exp, exp_to_next, level)
	ult_changed.emit(ult_charge, ult_max)


func load_high_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		high_score = int(cfg.get_value("records", "high_score", 0))
		best_time = float(cfg.get_value("records", "best_time", 0.0))
		best_clear_time = float(cfg.get_value("records", "best_clear_time", 0.0))
		var g = cfg.get_value("records", "stage_grades", {})
		if g is Dictionary:
			stage_grades = g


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
		cfg.load(SAVE_PATH)
		cfg.set_value("records", "high_score", high_score)
		cfg.set_value("records", "best_time", best_time)
		cfg.save(SAVE_PATH)


func record_stage_grade(stage_num: int, grade: String) -> void:
	run_stage_grades[stage_num] = grade
	var rank := {"S": 3, "A": 2, "B": 1}
	var prev: String = str(stage_grades.get(stage_num, ""))
	if int(rank.get(grade, 0)) > int(rank.get(prev, 0)):
		stage_grades[stage_num] = grade
		var cfg := ConfigFile.new()
		cfg.load(SAVE_PATH)
		cfg.set_value("records", "stage_grades", stage_grades)
		cfg.save(SAVE_PATH)


func commit_campaign_clear() -> void:
	commit_high_score()
	if best_clear_time <= 0.0 or elapsed_time < best_clear_time:
		best_clear_time = elapsed_time
		is_new_best_clear = true
		var cfg := ConfigFile.new()
		cfg.load(SAVE_PATH)
		cfg.set_value("records", "best_clear_time", best_clear_time)
		cfg.save(SAVE_PATH)


func reset_stage_stats() -> void:
	stage_kills = 0
	stage_hits = 0
	stage_time = 0.0


func capture_player_snapshot(p_stage_idx: int, player: Node) -> Dictionary:
	var snap: Dictionary = {
		"stage_index": p_stage_idx,
		"score": score,
		"elapsed_time": elapsed_time,
		"wave": wave,
		"level": level,
		"exp": exp,
		"exp_to_next": exp_to_next,
		"mecha_index": selected_mecha_index,
		"ult_cooldown": ult_cooldown,
		"run_stage_grades": run_stage_grades.duplicate(),
	}
	if is_instance_valid(player):
		snap["hp"] = player.hp
		snap["max_hp"] = player.max_hp
		snap["move_speed"] = player.move_speed
		snap["pickup_radius"] = player.pickup_radius
		snap["fire_cooldown"] = player.fire_cooldown
		snap["bullet_damage"] = player.bullet_damage
		snap["bullet_pierce"] = player.bullet_pierce
		snap["multi_shot"] = player.multi_shot
		snap["mag_size"] = player.mag_size
		snap["reload_time"] = player.reload_time
		snap["ult_duration"] = player.ult_duration
		snap["ult_missile_damage"] = player.ult_missile_damage
		var pod := player.get_node_or_null("MissilePod")
		if pod:
			snap["pod_unlocked"] = pod.unlocked
			snap["pod_salvo"] = pod.salvo_count
			snap["pod_reload"] = pod.reload_time
			snap["pod_dmg"] = pod.missile_damage
		if "_weapons" in player and player._weapons:
			var w: Node = player._weapons
			if "funnel_bit" in w and w.funnel_bit:
				snap["funnel_count"] = w.funnel_bit.bit_count
				snap["funnel_dmg"] = w.funnel_bit.damage
				snap["funnel_shots"] = w.funnel_bit.shots_per_fire
			if "emp_emitter" in w and w.emp_emitter and "level" in w.emp_emitter:
				snap["emp_level"] = w.emp_emitter.level
	stage_snapshot = snap
	return snap


func apply_player_snapshot(snap: Dictionary, player: Node) -> void:
	if snap.is_empty():
		return
	score = int(snap.get("score", 0))
	elapsed_time = float(snap.get("elapsed_time", 0.0))
	wave = int(snap.get("wave", 1))
	level = int(snap.get("level", 1))
	exp = int(snap.get("exp", 0))
	exp_to_next = int(snap.get("exp_to_next", 10))
	selected_mecha_index = int(snap.get("mecha_index", 1))
	ult_cooldown = float(snap.get("ult_cooldown", 15.0))
	ult_cooldown_left = minf(ult_cooldown_left, ult_cooldown)
	run_stage_grades.clear()
	var saved_grades = snap.get("run_stage_grades", {})
	if saved_grades is Dictionary:
		for k in saved_grades:
			run_stage_grades[int(k)] = str(saved_grades[k])
	score_changed.emit(score)
	wave_changed.emit(wave)
	exp_changed.emit(exp, exp_to_next, level)
	if is_instance_valid(player):
		player.max_hp = int(snap.get("max_hp", player.max_hp))
		player.hp = mini(player.max_hp, maxi(1, int(snap.get("hp", player.max_hp))))
		player.move_speed = float(snap.get("move_speed", player.move_speed))
		player.pickup_radius = float(snap.get("pickup_radius", player.pickup_radius))
		player.fire_cooldown = float(snap.get("fire_cooldown", player.fire_cooldown))
		player.bullet_damage = int(snap.get("bullet_damage", player.bullet_damage))
		player.bullet_pierce = int(snap.get("bullet_pierce", player.bullet_pierce))
		player.multi_shot = int(snap.get("multi_shot", player.multi_shot))
		player.mag_size = int(snap.get("mag_size", player.mag_size))
		player.ammo_in_mag = player.mag_size
		player.reload_time = float(snap.get("reload_time", player.reload_time))
		player.reload_left = 0.0
		player.ult_duration = float(snap.get("ult_duration", player.ult_duration))
		player.ult_missile_damage = int(snap.get("ult_missile_damage", player.ult_missile_damage))
		player.hp_changed.emit(player.hp, player.max_hp)
		var pod := player.get_node_or_null("MissilePod")
		if pod:
			pod.unlocked = bool(snap.get("pod_unlocked", false))
			pod.salvo_count = int(snap.get("pod_salvo", 1))
			pod.reload_time = float(snap.get("pod_reload", 3.5))
			pod.missile_damage = int(snap.get("pod_dmg", 1))
		if "_weapons" in player and player._weapons:
			var w: Node = player._weapons
			if "funnel_bit" in w and w.funnel_bit:
				w.funnel_bit.bit_count = int(snap.get("funnel_count", 0))
				w.funnel_bit.damage = int(snap.get("funnel_dmg", 1))
				w.funnel_bit.shots_per_fire = int(snap.get("funnel_shots", 1))
			var emp_lv := int(snap.get("emp_level", 0))
			if emp_lv > 0 and "emp_emitter" in w and w.emp_emitter and w.emp_emitter.has_method("activate_or_upgrade"):
				for _i in emp_lv:
					w.emp_emitter.activate_or_upgrade()


func save_campaign_checkpoint(p_stage_idx: int, player: Node) -> void:
	var snap := capture_player_snapshot(p_stage_idx, player)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("campaign", "has_save", true)
	cfg.set_value("campaign", "snapshot", snap)
	cfg.save(SAVE_PATH)


func has_campaign_checkpoint() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	return bool(cfg.get_value("campaign", "has_save", false))


func load_campaign_checkpoint() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	if not bool(cfg.get_value("campaign", "has_save", false)):
		return {}
	var snap = cfg.get_value("campaign", "snapshot", {})
	return snap if snap is Dictionary else {}


func clear_campaign_checkpoint() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("campaign", "has_save", false)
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


func _process(delta: float) -> void:
	if ult_cooldown_left > 0.0:
		ult_cooldown_left = maxf(0.0, ult_cooldown_left - delta)
		var next_charge := ult_max - int(ceilf(ult_cooldown_left))
		if ult_cooldown_left <= 0.0:
			next_charge = ult_max
		if next_charge != ult_charge:
			ult_charge = next_charge
			ult_changed.emit(ult_charge, ult_max)


func add_ult_charge(amount: int) -> void:
	if ult_cooldown_left <= 0.0 or amount <= 0:
		return
	ult_cooldown_left = maxf(0.0, ult_cooldown_left - float(amount) * 0.8)
	var next_charge := ult_max if ult_cooldown_left <= 0.0 else (ult_max - int(ceilf(ult_cooldown_left)))
	if next_charge != ult_charge:
		ult_charge = next_charge
		ult_changed.emit(ult_charge, ult_max)


func notify_enemy_killed(pos: Vector2, score_value: int, drop_count: int, exp_per_drop: int, is_boss: bool = false) -> void:
	stage_kills += 1
	add_score(score_value)
	enemy_killed.emit(pos, drop_count, exp_per_drop)
	if ult_cooldown_left > 0.0:
		ult_cooldown_left = maxf(0.0, ult_cooldown_left - (3.0 if is_boss else 0.25))
		var next_charge := ult_max if ult_cooldown_left <= 0.0 else (ult_max - int(ceilf(ult_cooldown_left)))
		if next_charge != ult_charge:
			ult_charge = next_charge
			ult_changed.emit(ult_charge, ult_max)
	if is_boss:
		boss_killed.emit(pos)


func consume_ult() -> bool:
	if ult_cooldown_left > 0.0:
		return false
	ult_cooldown_left = ult_cooldown
	ult_charge = 0
	ult_changed.emit(ult_charge, ult_max)
	return true
