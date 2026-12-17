class_name StageData
extends Resource
## 關卡／戰區資料模組（地形掩體、地板風格、色盤、Boss 與無線電簡報）

@export var stage_index: int = 1
@export var stage_id: StringName = &"sector_01"
@export var stage_name: String = "SECTOR 01：前線補給基地"
@export var palette_index: int = 0
@export var floor_style: int = 0  ## 0=基地十字, 1=工業廢墟, 2=要塞核心, 3=高空強襲甲板
@export var scroll_speed: Vector2 = Vector2.ZERO
@export var forward_hazard_interval: float = 0.0
@export var obstacle_rects: Array[Rect2] = []
@export var waves_to_clear: int = 3
@export var boss_tier_override: int = 0  ## 0=VANGUARD, 1=CRIMSON, 2=FORTRESS
@export var turret_base_count: int = 1
@export var enemy_pool: PackedStringArray = PackedStringArray()
@export var enemy_weights: PackedFloat32Array = PackedFloat32Array()
@export var briefing_title: String = "通訊頻道：前線指揮部"
@export var briefing_lines: PackedStringArray = PackedStringArray()
