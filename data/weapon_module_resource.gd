class_name WeaponModuleResource
extends Resource
## 武裝模組資料（Resource）：將主武裝與背包武裝數值資料化，方便後續擴充新武器。

enum SlotType { PRIMARY, BACKPACK }

@export var id: StringName = &"pea_gun"
@export var display_name: String = "PEA-GUN"
@export var slot_type: SlotType = SlotType.PRIMARY
@export var cooldown: float = 0.133
@export var min_cooldown: float = 0.0667
@export var damage: int = 1
@export var projectile_speed: float = 348.0
@export var salvo_count: int = 1
@export var explosion_radius: float = 0.0
