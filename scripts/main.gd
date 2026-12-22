extends Node2D
## 主場景：固定單一畫面戰場（384x320，頂部 24px 為 HUD）。

const SCREEN_SIZE := Vector2(384, 320)
const HUD_HEIGHT := 24
const WORLD_RECT := Rect2(0, 0, 1152, 896)
const EXP_GEM_SCENE: PackedScene = preload("res://scenes/drops/exp_gem.tscn")
const SPECIAL_CRATE_SCENE: PackedScene = preload("res://scenes/drops/special_crate.tscn")
const EXPLOSION_SCRIPT := preload("res://scripts/vfx/pixel_explosion.gd")
const COVER_SCRIPT := preload("res://scripts/obstacle_cover.gd")
const STAGE_EXIT_SCRIPT := preload("res://scripts/drops/stage_exit.gd")
const RADIO_BRIEFING_SCRIPT := preload("res://scripts/ui/radio_briefing.gd")
const VICTORY_OVERLAY_SCRIPT := preload("res://scripts/ui/victory_overlay.gd")
const MISSION_CLEAR_SCRIPT := preload("res://scripts/ui/mission_clear_overlay.gd")
const HANDHELD_DECK_SCRIPT := preload("res://scripts/ui/handheld_deck.gd")
const WIND_STREAKS_SCRIPT := preload("res://scripts/vfx/wind_streaks.gd")
const BOOST_PAD_SCRIPT := preload("res://scripts/drops/boost_pad.gd")
const STAGES: Array[StageData] = [
	preload("res://data/stages/stage_01_outpost.tres"),
	preload("res://data/stages/stage_02_foundry.tres"),
	preload("res://data/stages/stage_03_sky_convoy.tres"),
	preload("res://data/stages/stage_04_citadel.tres"),
]

@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $EntityContainer
@onready var player: CharacterBody2D = $EntityContainer/PlayerMecha
@onready var enemies: Node2D = $EntityContainer/Enemies
@onready var drops: Node2D = $EntityContainer/Drops
@onready var projectiles: Node2D = $ProjectileContainer
@onready var vfx: Node2D = $VFXContainer
@onready var lock_on: Node = $LockOnSystem
@onready var reticle: Node2D = $LockOnReticle
@onready var wave_director: Node = $WaveDirector
@onready var level_up_overlay: Control = $UILayer/LevelUpOverlay
@onready var title_overlay: Control = $UILayer/TitleOverlay
@onready var pause_overlay: Control = $UILayer/PauseOverlay
@onready var game_over_overlay: Control = $UILayer/GameOverOverlay
@onready var touch_controls: Control = $UILayer/TouchControls
@onready var boss_bar: Control = $UILayer/BossBar
@onready var minimap: Control = $UILayer/Minimap
@onready var battlefield_layer: TileMapLayer = $Battlefield

var _obstacle_rects: Array[Rect2] = []
var _cover_nodes: Array[Node] = []
var _stage_idx: int = 0
var _radio_briefing: Control
var _victory_overlay: Control
var _mission_clear: Control
var _wind_streaks: Control


func _enter_tree() -> void:
	if not get_tree().root.has_node("Game") and not get_tree().get_first_node_in_group("game_state"):
		var g: Node = load("res://autoload/game.gd").new()
		g.name = "Game"
		add_child(g)
	if not get_tree().root.has_node("Sfx") and not get_tree().get_first_node_in_group("sfx_player"):
		var s: Node = load("res://autoload/sfx.gd").new()
		s.name = "Sfx"
		add_child(s)


func _ready() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var show_title := true
	if game:
		game.reset()
		if "stage_count" in game:
			game.stage_count = STAGES.size()
		if game.skip_title_once:
			show_title = false
			game.skip_title_once = false
		if not game.enemy_killed.is_connected(_on_enemy_killed):
			game.enemy_killed.connect(_on_enemy_killed)
		if not game.level_up_requested.is_connected(_on_level_up_requested):
			game.level_up_requested.connect(_on_level_up_requested)
		if not game.boss_killed.is_connected(_on_boss_killed):
			game.boss_killed.connect(_on_boss_killed)

	player.global_position = WORLD_RECT.get_center()
	player.setup_combat(lock_on, projectiles, vfx, WORLD_RECT)
	player.touch_controls = touch_controls
	player.died.connect(_on_player_died)

	camera.global_position = player.global_position
	camera.reset_smoothing()

	var vis := get_visible_battlefield()
	lock_on.player = player
	lock_on.battlefield = vis
	reticle.lock_on = lock_on

	_apply_stage(0)

	wave_director.player = player
	wave_director.enemies_container = enemies
	wave_director.drops_container = drops
	wave_director.projectile_container = projectiles
	wave_director.battlefield = WORLD_RECT
	wave_director.view_rect = vis
	wave_director.obstacle_rects = _obstacle_rects
	wave_director.boss_spawned.connect(boss_bar.bind_boss)
	wave_director.boss_spawned.connect(func(_b: Node2D) -> void:
		var sfx := get_tree().get_first_node_in_group("sfx_player")
		if sfx and sfx.has_method("play_bgm"):
			sfx.play_bgm(&"boss")
	)
	var is_campaign: bool = game.campaign_mode if (game and "campaign_mode" in game) else true
	wave_director.configure_stage(STAGES[0], is_campaign, true)

	minimap.player = player
	minimap.enemies_container = enemies
	minimap.drops_container = drops
	minimap.obstacle_rects = _obstacle_rects
	minimap.view_rect = vis
	minimap.wave_director = wave_director
	_wind_streaks = Control.new()
	_wind_streaks.set_script(WIND_STREAKS_SCRIPT)
	$UILayer.add_child(_wind_streaks)
	$UILayer.move_child(_wind_streaks, 0)

	var deck := Control.new()
	deck.set_script(HANDHELD_DECK_SCRIPT)
	$UILayer.add_child(deck)
	$UILayer.move_child(deck, 0)

	_radio_briefing = Control.new()
	_radio_briefing.set_script(RADIO_BRIEFING_SCRIPT)
	$UILayer.add_child(_radio_briefing)

	_victory_overlay = Control.new()
	_victory_overlay.set_script(VICTORY_OVERLAY_SCRIPT)
	$UILayer.add_child(_victory_overlay)
	_victory_overlay.loop_requested.connect(func() -> void: _advance_to_stage(0, false))
	_victory_overlay.return_to_title_requested.connect(_return_to_title)

	_mission_clear = Control.new()
	_mission_clear.set_script(MISSION_CLEAR_SCRIPT)
	$UILayer.add_child(_mission_clear)
	_mission_clear.continue_requested.connect(func() -> void:
		_advance_to_stage(_stage_idx + 1, true)
	)

	minimap.block_display = func() -> bool:
		return title_overlay.visible or level_up_overlay.visible or pause_overlay.visible or game_over_overlay.visible or _radio_briefing.visible or _victory_overlay.visible or _mission_clear.visible

	level_up_overlay.player = player
	title_overlay.player = player
	if title_overlay.has_signal("start_requested"):
		title_overlay.start_requested.connect(_on_title_start)
	if title_overlay.has_signal("continue_requested"):
		title_overlay.continue_requested.connect(_on_title_continue)
	pause_overlay.block_toggle = func() -> bool:
		return title_overlay.visible or level_up_overlay.visible or game_over_overlay.visible or _radio_briefing.visible or _victory_overlay.visible or _mission_clear.visible
	touch_controls.block_controls = func() -> bool:
		return title_overlay.visible or level_up_overlay.visible or pause_overlay.visible or game_over_overlay.visible or _radio_briefing.visible or _victory_overlay.visible or _mission_clear.visible
	pause_overlay.return_to_title_requested.connect(_return_to_title)
	game_over_overlay.retry_requested.connect(_retry_game)
	if game_over_overlay.has_signal("retry_stage_requested"):
		game_over_overlay.retry_stage_requested.connect(_retry_current_stage)
	game_over_overlay.return_to_title_requested.connect(_return_to_title)

	if show_title:
		title_overlay.open()
		var sfx := get_tree().get_first_node_in_group("sfx_player")
		if sfx and sfx.has_method("play_bgm"):
			sfx.play_bgm(&"title")
	else:
		title_overlay.visible = false
		get_tree().paused = false
		if is_campaign:
			_show_stage_briefing(0)
		else:
			var sfx := get_tree().get_first_node_in_group("sfx_player")
			if sfx and sfx.has_method("play_bgm"):
				sfx.play_bgm(&"battle")


func _process(delta: float) -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game and "elapsed_time" in game:
		game.elapsed_time += delta
	if game and "stage_time" in game:
		game.stage_time += delta
	var vp := get_viewport_rect().size
	if vp.y > 340.0:
		camera.offset = Vector2(0.0, (vp.y - 320.0) * 0.5 - 12.0)
		camera.limit_bottom = int(WORLD_RECT.end.y) + maxi(0, int(vp.y - 320.0))
	else:
		camera.offset = Vector2(0.0, -12.0)
		camera.limit_bottom = int(WORLD_RECT.end.y)
	if is_instance_valid(player):
		camera.global_position = player.global_position
	var vis := get_visible_battlefield()
	lock_on.battlefield = vis
	wave_director.view_rect = vis
	minimap.view_rect = vis
	if is_instance_valid(player) and player.missile_pod:
		player.missile_pod.battlefield = vis


func _unhandled_input(event: InputEvent) -> void:
	if (OS.has_feature("editor") or OS.is_debug_build()) and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		var next_idx := (_stage_idx + 1) % STAGES.size()
		_advance_to_stage(next_idx, false, false)
		var target_wave := 1 + next_idx * 3
		wave_director._wave = target_wave
		var game := get_tree().get_first_node_in_group("game_state")
		if game and game.has_method("set_wave"):
			game.set_wave(target_wave)


func _apply_stage(idx: int) -> void:
	_stage_idx = clampi(idx, 0, STAGES.size() - 1)
	var stage: StageData = STAGES[_stage_idx]
	if is_instance_valid(battlefield_layer) and battlefield_layer.has_method("set_floor_style"):
		battlefield_layer.set_floor_style(stage.floor_style, stage.scroll_speed)
	if is_instance_valid(player) and "stage_drift" in player:
		player.stage_drift = Vector2(0.0, 18.0) if stage.scroll_speed.y > 0.0 else Vector2.ZERO
	if is_instance_valid(_wind_streaks) and _wind_streaks.has_method("set_active"):
		_wind_streaks.set_active(stage.scroll_speed != Vector2.ZERO)
	var pal := get_node_or_null("/root/Palette")
	if pal and pal.has_method("apply_palette"):
		pal.apply_palette(stage.palette_index)
	var cover_style: int = 4 if stage.floor_style == 3 else stage.floor_style
	_spawn_covers(stage.obstacle_rects, cover_style)
	for bp in get_tree().get_nodes_in_group("boost_pads"):
		if is_instance_valid(bp):
			bp.queue_free()
	if stage.floor_style == 3:
		for pad_pos in [Vector2(576.0, 300.0), Vector2(576.0, 596.0)]:
			var pad := Node2D.new()
			pad.set_script(BOOST_PAD_SCRIPT)
			pad.global_position = pad_pos
			pad.player = player
			drops.add_child(pad)


func _spawn_covers(rects: Array[Rect2] = [], cover_style: int = 0) -> void:
	for c in _cover_nodes:
		if is_instance_valid(c):
			c.queue_free()
	for sc in get_tree().get_nodes_in_group("scrolling_cargos"):
		if is_instance_valid(sc):
			sc.queue_free()
	_cover_nodes.clear()
	_obstacle_rects.clear()
	var source_rects: Array[Rect2] = rects
	if source_rects.is_empty():
		source_rects = STAGES[0].obstacle_rects
	for rect in source_rects:
		var cover := AnimatableBody2D.new()
		cover.set_script(COVER_SCRIPT)
		cover.sync_to_physics = false
		entities.add_child(cover)
		cover.setup(rect.position, rect.size, cover_style)
		_cover_nodes.append(cover)
		_obstacle_rects.append(cover.world_rect)


func get_visible_battlefield() -> Rect2:
	var c := camera.get_screen_center_position()
	var vp := get_viewport_rect().size
	var play_h: float = 296.0 if vp.y > 340.0 else maxf(64.0, vp.y - 24.0)
	return Rect2(c.x - vp.x * 0.5, c.y - vp.y * 0.5 + 24.0, vp.x, play_h)


func _on_enemy_killed(pos: Vector2, drop_count: int, exp_per_drop: int) -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"explosion", -2.0, 55)
	var boom := Node2D.new()
	boom.set_script(EXPLOSION_SCRIPT)
	boom.scale_factor = 0.85 if drop_count <= 1 else (1.0 if drop_count == 2 else 1.25)
	boom.global_position = pos
	vfx.add_child(boom)

	for i in drop_count:
		var gem := EXP_GEM_SCENE.instantiate()
		gem.global_position = pos
		drops.add_child(gem)
		gem.setup(player, exp_per_drop, WORLD_RECT)


func _on_level_up_requested(new_level: int) -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"level_up", 0.0, 120)
	level_up_overlay.queue_level_up(new_level)


func _on_boss_killed(pos: Vector2) -> void:
	var sfx := get_tree().get_first_node_in_group("sfx_player")
	if sfx and sfx.has_method("play"):
		sfx.play(&"big_explosion", 2.0, 200)
	get_tree().call_group("exp_gems", "magnetize")

	var boom := Node2D.new()
	boom.set_script(EXPLOSION_SCRIPT)
	boom.scale_factor = 2.0
	boom.duration = 0.72
	boom.global_position = pos
	vfx.add_child(boom)

	if sfx and sfx.has_method("play_bgm"):
		sfx.play_bgm(&"battle")
	var crate := SPECIAL_CRATE_SCENE.instantiate()
	crate.global_position = pos.clamp(WORLD_RECT.position + Vector2(20, 20), WORLD_RECT.end - Vector2(20, 20))
	crate.player = player
	if crate.has_method("magnetize"):
		crate.magnetize()
	crate.collected.connect(func() -> void:
		level_up_overlay.queue_boss_reward()
		var g := get_tree().get_first_node_in_group("game_state")
		if g and "campaign_mode" in g and g.campaign_mode:
			_spawn_stage_exit(pos)
	)
	drops.add_child(crate)


func _on_title_start() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var is_campaign: bool = game.campaign_mode if (game and "campaign_mode" in game) else true
	if game and game.has_method("reset_stage_stats"):
		game.reset_stage_stats()
	if game and "stage_retry_count" in game:
		game.stage_retry_count = 0
	if game and is_campaign and game.has_method("capture_player_snapshot"):
		game.capture_player_snapshot(0, player)
	wave_director.configure_stage(STAGES[_stage_idx], is_campaign, true)
	if is_campaign:
		_show_stage_briefing(_stage_idx)
	else:
		var sfx := get_tree().get_first_node_in_group("sfx_player")
		if sfx and sfx.has_method("play_bgm"):
			sfx.play_bgm(&"battle")


func _on_title_continue() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if not game or not game.has_method("load_campaign_checkpoint"):
		_on_title_start()
		return
	var snap: Dictionary = game.load_campaign_checkpoint()
	if snap.is_empty():
		_on_title_start()
		return
	game.campaign_mode = true
	var idx := clampi(int(snap.get("stage_index", 0)), 0, STAGES.size() - 1)
	if is_instance_valid(player) and player.has_method("_apply_mecha"):
		player._apply_mecha(int(snap.get("mecha_index", 1)))
	game.apply_player_snapshot(snap, player)
	game.stage_snapshot = snap
	game.stage_retry_count = 0
	_advance_to_stage(idx, true, false)


func _retry_current_stage() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if not game or not ("stage_snapshot" in game) or game.stage_snapshot.is_empty():
		_retry_game()
		return
	game.stage_retry_count += 1
	game.apply_player_snapshot(game.stage_snapshot, player)
	_advance_to_stage(_stage_idx, true, false)


func _show_stage_briefing(idx: int) -> void:
	if idx < 0 or idx >= STAGES.size() or not is_instance_valid(_radio_briefing):
		return
	var st: StageData = STAGES[idx]
	_radio_briefing.open(st.briefing_title, st.briefing_lines, func() -> void:
		var sfx := get_tree().get_first_node_in_group("sfx_player")
		if sfx and sfx.has_method("play_bgm"):
			sfx.play_bgm(&"battle")
		var tactical_hud := get_node_or_null("UILayer/TacticalHUD")
		if tactical_hud and tactical_hud.has_method("show_sector_banner"):
			tactical_hud.show_sector_banner(idx + 1)
		if is_instance_valid(wave_director) and "_spawn_timer" in wave_director:
			wave_director._spawn_timer = maxf(wave_director._spawn_timer, 0.55)
	)


func _spawn_stage_exit(near_pos: Vector2) -> void:
	if not get_tree().get_nodes_in_group("stage_exits").is_empty():
		return
	var exit_node := Node2D.new()
	exit_node.set_script(STAGE_EXIT_SCRIPT)
	var safe_pos := near_pos.clamp(WORLD_RECT.position + Vector2(64, 64), WORLD_RECT.end - Vector2(64, 64))
	for rect in _obstacle_rects:
		if rect.grow(28.0).has_point(safe_pos):
			safe_pos = WORLD_RECT.get_center()
			break
	exit_node.global_position = safe_pos
	exit_node.player = player
	if _stage_idx >= STAGES.size() - 1:
		exit_node.label_text = "ui.exit.final"
	exit_node.exited.connect(_on_stage_exit_entered)
	drops.add_child(exit_node)


func _on_stage_exit_entered() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	var st_hits: int = game.stage_hits if (game and "stage_hits" in game) else 0
	var grade := "S" if st_hits <= 1 else ("A" if st_hits <= 4 else "B")
	if game and game.has_method("record_stage_grade"):
		game.record_stage_grade(_stage_idx + 1, grade)
	if _stage_idx >= STAGES.size() - 1:
		if game and game.has_method("clear_campaign_checkpoint"):
			game.clear_campaign_checkpoint()
		_victory_overlay.open()
	else:
		var cur_st: StageData = STAGES[_stage_idx]
		var next_st: StageData = STAGES[_stage_idx + 1]
		var st_time: float = game.stage_time if (game and "stage_time" in game) else 0.0
		var st_kills: int = game.stage_kills if (game and "stage_kills" in game) else 0
		_mission_clear.open(cur_st.stage_name, next_st.stage_name, st_time, st_kills, st_hits)


func _advance_to_stage(next_idx: int, show_briefing: bool = true, heal_and_save: bool = true) -> void:
	for container in [enemies, drops, projectiles, vfx]:
		if is_instance_valid(container):
			for child in container.get_children():
				child.queue_free()
	if is_instance_valid(player):
		if heal_and_save:
			player.hp = mini(player.max_hp, player.hp + 2)
			player.hp_changed.emit(player.hp, player.max_hp)
		player.global_position = WORLD_RECT.get_center()
	camera.global_position = WORLD_RECT.get_center()
	camera.reset_smoothing()

	_apply_stage(next_idx)
	minimap.obstacle_rects = _obstacle_rects
	wave_director.obstacle_rects = _obstacle_rects
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		if game.has_method("reset_stage_stats"):
			game.reset_stage_stats()
		if "stage_index" in game:
			game.stage_index = next_idx
		if heal_and_save:
			if "stage_retry_count" in game:
				game.stage_retry_count = 0
			if game.has_method("save_campaign_checkpoint"):
				game.save_campaign_checkpoint(next_idx, player)
	var is_campaign: bool = game.campaign_mode if (game and "campaign_mode" in game) else true
	wave_director.configure_stage(STAGES[next_idx], is_campaign, false)
	var target_wave := 1 + next_idx * 3
	wave_director._wave = target_wave
	if game and game.has_method("set_wave"):
		game.set_wave(target_wave)
	if show_briefing and is_campaign:
		_show_stage_briefing(next_idx)


func _on_player_died() -> void:
	game_over_overlay.open()


func _retry_game() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.skip_title_once = true
	get_tree().reload_current_scene()


func _return_to_title() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.skip_title_once = false
	get_tree().reload_current_scene()
