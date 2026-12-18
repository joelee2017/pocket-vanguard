class_name EnemyData
extends Resource
## 敵兵數值資料（Resource）

enum Behavior { CHASE, TANK, BOSS, TURRET, INTERCEPTOR, SEEK_MINE, GUNSHIP }
enum BossTier { NONE, VANGUARD, CRIMSON, FORTRESS, SKY_DREADNOUGHT }

@export var id: StringName = &"scout"
@export var display_name: String = "Monoeye Scout"
@export var move_speed: float = 59.0
@export var base_hp: int = 1
@export var hp_wave_step: int = 6  ## 每隔幾波 HP +1（0 表示不隨波次成長）
@export var score_value: int = 10
@export var drop_count: int = 1
@export var exp_per_drop: int = 2
@export var hurtbox_radius: float = 7.0
@export var behavior: Behavior = Behavior.CHASE
@export var shoot_interval: float = 2.4
@export var projectile_speed: float = 102.0
@export var is_boss: bool = false
@export var boss_tier: BossTier = BossTier.NONE
@export var ult_bonus: int = 0
@export var tex_frame_0: Texture2D
@export var tex_frame_1: Texture2D
@export var tex_barrel: Texture2D
@export var phase2_hp_ratio: float = 0.55
@export var phase3_hp_ratio: float = 0.0
@export var tex_phase2_0: Texture2D
@export var tex_phase2_1: Texture2D
@export var tex_phase3_0: Texture2D
@export var tex_phase3_1: Texture2D


func get_hp_for_wave(wave: int) -> int:
	if is_boss:
		if boss_tier == BossTier.FORTRESS:
			return base_hp + maxi(0, wave - 9) * 8
		return base_hp
	if hp_wave_step <= 0 or wave <= 1:
		return base_hp
	return base_hp + int((wave - 1) / hp_wave_step)
