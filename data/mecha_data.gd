class_name MechaData
extends Resource
## 主角機甲資料（Resource）：新增機體時建立一份 .tres 即可，無須修改程式。

@export var id: StringName = &"scopedog"
@export var display_name: String = "SCOPEDOG"
@export var short_name: String = "DOG"
@export var move_speed: float = 98.0
@export var max_hp: int = 5
@export var muzzle_offset: Vector2 = Vector2(15.0, 2.0)

@export_group("Primary Weapon")
@export var fire_cooldown: float = 0.20
@export var bullet_damage: int = 1
@export var bullet_speed: float = 348.0
@export var bullet_pierce: int = 0
@export var is_rail_beam: bool = false
@export var mag_size: int = 24
@export var reload_time: float = 0.95
@export var weapon_desc: String = "高射速豆豆機槍"

@export_group("Sprites (44x44 4-Shade)")
@export var tex_idle_0: Texture2D
@export var tex_idle_1: Texture2D
@export var tex_dash_0: Texture2D
@export var tex_fire_0: Texture2D


func build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.rename_animation(&"default", &"idle")
	sf.set_animation_speed(&"idle", 3.0)
	sf.set_animation_loop(&"idle", true)
	if tex_idle_0:
		sf.add_frame(&"idle", tex_idle_0)
	if tex_idle_1:
		sf.add_frame(&"idle", tex_idle_1)

	sf.add_animation(&"dash")
	sf.set_animation_speed(&"dash", 1.0)
	sf.set_animation_loop(&"dash", true)
	if tex_dash_0:
		sf.add_frame(&"dash", tex_dash_0)

	sf.add_animation(&"fire")
	sf.set_animation_speed(&"fire", 8.0)
	sf.set_animation_loop(&"fire", false)
	if tex_fire_0:
		sf.add_frame(&"fire", tex_fire_0)
	return sf
