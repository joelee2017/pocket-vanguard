extends Node2D
## 戰場動態事件：空投補給佔領圈（停留累計 3.5 秒即可領取隨機補給）

const S0 := Color(1.0, 1.0, 1.0)
const S1 := Color(0.66, 0.66, 0.66)
const S2 := Color(0.33, 0.33, 0.33)
const S3 := Color(0.0, 0.0, 0.0)

var radius: float = 48.0
var capture_duration: float = 3.5
var progress: float = 0.0

var player: Node2D
var drops_container: Node2D
var world_rect: Rect2 = Rect2(0, 0, 1152, 896)
var exp_gem_scene: PackedScene

var _age: float = 0.0
var _inside: bool = false
var _captured: bool = false
var _banner_timer: float = 0.0
var _reward_text: String = ""


func _ready() -> void:
	add_to_group("supply_drops")


func _process(delta: float) -> void:
	_age += delta
	if _captured:
		_banner_timer -= delta
		queue_redraw()
		if _banner_timer <= 0.0:
			queue_free()
		return

	if is_instance_valid(player):
		_inside = global_position.distance_to(player.global_position) <= radius
		if _inside:
			progress += delta
			if progress >= capture_duration:
				_complete_capture()
	else:
		_inside = false
	queue_redraw()


func _complete_capture() -> void:
	_captured = true
	_banner_timer = 1.6
	remove_from_group("supply_drops")

	var game := get_tree().get_first_node_in_group("game_state")
	var roll := randi() % 3
	match roll:
		0:
			if is_instance_valid(player) and player.hp < player.max_hp:
				player.hp = mini(player.max_hp, player.hp + 2)
				player.hp_changed.emit(player.hp, player.max_hp)
				_reward_text = "ui.supply.armor"
			elif game and game.has_method("add_ult_charge"):
				game.add_ult_charge(5)
				_reward_text = "ui.supply.ult"
			else:
				_reward_text = "ui.supply.done"
		1:
			if is_instance_valid(player) and player.has_method("trigger_overdrive"):
				player.trigger_overdrive(8.0)
			_reward_text = "ui.supply.overdrive"
		_:
			if exp_gem_scene and is_instance_valid(drops_container) and is_instance_valid(player):
				for i in 8:
					var gem := exp_gem_scene.instantiate()
					var ang := (TAU / 8.0) * float(i)
					gem.global_position = global_position + Vector2.from_angle(ang) * 14.0
					drops_container.add_child(gem)
					gem.setup(player, 2, world_rect)
			if game and game.has_method("add_ult_charge"):
				game.add_ult_charge(4)
			_reward_text = "ui.supply.exp_ult"


func _draw() -> void:
	var font := PixelFontHelper.get_crisp_font()
	if _captured:
		var lift := (1.6 - _banner_timer) * 16.0
		var ring_r := radius + (1.6 - _banner_timer) * 28.0
		if _banner_timer > 1.2:
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, S0, 2.0)
		draw_string(font, Vector2(-80, -14 - lift), L10n.t(_reward_text), HORIZONTAL_ALIGNMENT_CENTER, 160.0, 12, S0)
		return

	var blink := int(_age * 6.0) % 2 == 0
	var ring_col := S0 if _inside else (S1 if blink else S2)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, ring_col, 1.5)

	if progress > 0.01:
		var ratio := clampf(progress / capture_duration, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius - 3.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, S0, 3.0)

	# 中央空投箱圖示
	draw_rect(Rect2(-7, -7, 14, 14), S3)
	draw_rect(Rect2(-7, -7, 14, 14), S0 if (_inside or blink) else S1, false, 1.0)
	draw_line(Vector2(-4, 0), Vector2(4, 0), S0, 1.5)
	draw_line(Vector2(0, -4), Vector2(0, 4), S0, 1.5)

	var label_str := L10n.t("ui.supply.capturing", {"pct": int((progress / capture_duration) * 100.0)}) if _inside else L10n.t("ui.supply.label")
	draw_string(font, Vector2(-50, -14), label_str, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 11, S0 if _inside else S1)
