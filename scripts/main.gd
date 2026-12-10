extends Node2D
## 主場景：固定單一畫面戰場（384x320，頂部 24px 為 HUD）。

const SCREEN_SIZE := Vector2(384, 320)
const HUD_HEIGHT := 24
const BATTLEFIELD := Rect2(0, HUD_HEIGHT, 384, 320 - HUD_HEIGHT)

@onready var entities: Node2D = $EntityContainer
@onready var player: CharacterBody2D = $EntityContainer/PlayerMecha
@onready var enemies: Node2D = $EntityContainer/Enemies
@onready var projectiles: Node2D = $ProjectileContainer
@onready var vfx: Node2D = $VFXContainer
@onready var lock_on: Node = $LockOnSystem
@onready var reticle: Node2D = $LockOnReticle
@onready var wave_director: Node = $WaveDirector


func _enter_tree() -> void:
	if not get_tree().root.has_node("Game") and not get_tree().get_first_node_in_group("game_state"):
		var g: Node = load("res://autoload/game.gd").new()
		g.name = "Game"
		add_child(g)


func _ready() -> void:
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.reset()
	player.bounds = BATTLEFIELD
	player.global_position = BATTLEFIELD.get_center()
	player.lock_on = lock_on
	player.projectile_container = projectiles
	player.died.connect(_on_player_died)

	lock_on.player = player
	lock_on.battlefield = BATTLEFIELD
	reticle.lock_on = lock_on

	wave_director.player = player
	wave_director.enemies_container = enemies
	wave_director.projectile_container = projectiles
	wave_director.battlefield = BATTLEFIELD


func _on_player_died() -> void:
	# 階段 2 暫時在死亡後重置戰局（階段 5 加入正式 GameOver 畫面）
	get_tree().reload_current_scene()
