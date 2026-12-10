extends Node
## 分層黏滯鎖定系統（Sticky Tiered Lock-On）
## 優先級：近距離警戒圈 (< 75px) > 中距離交戰圈 (75~165px) > 遠距離狙擊圈 (> 165px)
## 未按射擊鍵時即時預瞄；按下射擊瞬間死鎖目標，按住期間不跳目標，直到擊毀或離開戰場才順延下一個。

signal target_changed(target: Node2D, is_locked: bool)

const TIER_NEAR_RADIUS: float = 75.0
const TIER_MID_RADIUS: float = 165.0

var player: Node2D
var battlefield: Rect2 = Rect2(0, 24, 384, 296)

var current_target: Node2D = null
var is_locked: bool = false
var current_tier: int = 0  ## 0=近, 1=中, 2=遠


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return

	var shooting := Input.is_action_pressed("shoot")
	var just_pressed := Input.is_action_just_pressed("shoot")

	if not shooting:
		# 放開射擊：解除死鎖，每幀即時預瞄最高優先級目標
		is_locked = false
		_pick_and_set(false)
		return

	if just_pressed:
		# 按下瞬間：若目前有有效目標則死鎖，否則重新索敵並死鎖
		if _is_target_valid(current_target):
			_set_target(current_target, true)
		else:
			_pick_and_set(true)
		return

	# 按住連射期間：目標仍存活且在戰場內就死鎖不跳；否則自動順延下一個
	if not _is_target_valid(current_target):
		_pick_and_set(true)
	else:
		current_tier = _get_tier(player.global_position.distance_to(current_target.global_position))


func _pick_and_set(locked: bool) -> void:
	var next := _find_best_target()
	_set_target(next, locked and is_instance_valid(next))


func _set_target(target: Node2D, locked: bool) -> void:
	var changed := (target != current_target) or (locked != is_locked)
	current_target = target
	is_locked = locked
	if is_instance_valid(current_target):
		current_tier = _get_tier(player.global_position.distance_to(current_target.global_position))
	if changed:
		target_changed.emit(current_target, is_locked)


func _is_target_valid(target: Node2D) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	if target.has_method("is_alive") and not target.is_alive():
		return false
	return battlefield.has_point(target.global_position)


func _get_tier(dist: float) -> int:
	if dist < TIER_NEAR_RADIUS:
		return 0
	if dist <= TIER_MID_RADIUS:
		return 1
	return 2


func _find_best_target() -> Node2D:
	var best: Node2D = null
	var best_tier: int = 99
	var best_dist: float = INF
	var origin := player.global_position

	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if not _is_target_valid(enemy):
			continue
		var dist := origin.distance_to(enemy.global_position)
		var tier := _get_tier(dist)
		if tier < best_tier or (tier == best_tier and dist < best_dist):
			best = enemy
			best_tier = tier
			best_dist = dist
	return best
