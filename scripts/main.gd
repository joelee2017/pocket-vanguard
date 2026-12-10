extends Node2D
## 主場景：固定單一畫面戰場（384x320，頂部 24px 為 HUD）。

const SCREEN_SIZE := Vector2(384, 320)
const HUD_HEIGHT := 24
const BATTLEFIELD := Rect2(0, HUD_HEIGHT, 384, 320 - HUD_HEIGHT)
const EXP_GEM_SCENE: PackedScene = preload("res://scenes/drops/exp_gem.tscn")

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


func _enter_tree() -> void:
	if not get_tree().root.has_node("Game") and not get_tree().get_first_node_in_group("game_state"):
		var g: Node = load("res://autoload/game.gd").new()
		g.name = "Game"
		add_child(g)


func _ready() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.reset()
		if not game.enemy_killed.is_connected(_on_enemy_killed):
			game.enemy_killed.connect(_on_enemy_killed)
		if not game.level_up_requested.is_connected(_on_level_up_requested):
			game.level_up_requested.connect(_on_level_up_requested)
	player.global_position = BATTLEFIELD.get_center()
	player.setup_combat(lock_on, projectiles, vfx, BATTLEFIELD)
	player.died.connect(_on_player_died)
	level_up_overlay.player = player

	lock_on.player = player
	lock_on.battlefield = BATTLEFIELD
	reticle.lock_on = lock_on

	wave_director.player = player
	wave_director.enemies_container = enemies
	wave_director.projectile_container = projectiles
	wave_director.battlefield = BATTLEFIELD


func _on_enemy_killed(pos: Vector2, drop_count: int, exp_per_drop: int) -> void:
	for i in drop_count:
		var gem := EXP_GEM_SCENE.instantiate()
		gem.global_position = pos
		drops.add_child(gem)
		gem.setup(player, exp_per_drop, BATTLEFIELD)


func _on_level_up_requested(new_level: int) -> void:
	level_up_overlay.queue_level_up(new_level)


func _on_player_died() -> void:
	# 階段 2 暫時在死亡後重置戰局（階段 5 加入正式 GameOver 畫面）
	get_tree().reload_current_scene()
