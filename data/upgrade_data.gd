class_name UpgradeData
extends Resource
## Roguelite 三選一強化模組資料（Resource）

enum UpgradeId {
	RAPID_PEA_GUN,
	HEAVY_PELLETS,
	POD_SALVO,
	AUTO_LOADER,
	VERNIER_TUNING,
	ARMOR_REPAIR,
	PIERCE_AMMO,
	FUNNEL_BIT,
	EMP_PULSE,
	BARRAGE_EXT,
	AMMO_EXPAND,
}

@export var upgrade_id: UpgradeId = UpgradeId.RAPID_PEA_GUN
@export var title: String = "RAPID PEA-GUN"
@export var description: String = "FIRE COOLDOWN -2F (MIN 4F)"
@export var tag: String = "GUN"


func can_offer(player: Node) -> bool:
	if not is_instance_valid(player):
		return true
	match upgrade_id:
		UpgradeId.RAPID_PEA_GUN:
			return player.fire_cooldown > 0.125
		UpgradeId.HEAVY_PELLETS:
			var max_dmg: int = 8 if player.is_rail_beam else 3
			return player.bullet_damage < max_dmg
		UpgradeId.AUTO_LOADER:
			var pod := player.get_node_or_null("MissilePod")
			return pod != null and pod.unlocked and pod.reload_time > pod.min_reload_time + 0.01
		UpgradeId.PIERCE_AMMO:
			return player.bullet_pierce < 3
		UpgradeId.BARRAGE_EXT:
			return "ult_duration" in player and player.ult_duration < 3.55
		UpgradeId.AMMO_EXPAND:
			var max_cap: int = 14 if player.is_rail_beam else 42
			return "mag_size" in player and player.mag_size < max_cap
		_:
			return true


func apply(player: Node) -> void:
	if not is_instance_valid(player):
		return
	var pod := player.get_node_or_null("MissilePod")
	match upgrade_id:
		UpgradeId.RAPID_PEA_GUN:
			# 等比例縮短射擊冷卻 14%，最低 0.12s（約每秒 8.3 發）
			player.fire_cooldown = maxf(0.12, player.fire_cooldown * 0.86)
		UpgradeId.HEAVY_PELLETS:
			player.bullet_damage += 2 if player.is_rail_beam else 1
		UpgradeId.POD_SALVO:
			if pod and pod.has_method("unlock_or_add_salvo"):
				pod.unlock_or_add_salvo(2)
			elif pod:
				pod.salvo_count += 2
		UpgradeId.AUTO_LOADER:
			if pod:
				pod.reload_time = maxf(pod.min_reload_time, pod.reload_time * 0.75)
				pod.turn_rate_per_frame = minf(0.12, pod.turn_rate_per_frame + 0.015)
		UpgradeId.VERNIER_TUNING:
			player.move_speed += 15.0
			player.pickup_radius += 14.0
		UpgradeId.ARMOR_REPAIR:
			if player.hp >= player.max_hp:
				player.max_hp += 1
				player.hp = player.max_hp
			else:
				player.hp = mini(player.max_hp, player.hp + 2)
			player.hp_changed.emit(player.hp, player.max_hp)
		UpgradeId.PIERCE_AMMO:
			player.bullet_pierce += 1
		UpgradeId.FUNNEL_BIT:
			if player.has_method("grant_special"):
				player.grant_special(&"funnel_bit")
		UpgradeId.EMP_PULSE:
			if player.has_method("grant_special"):
				player.grant_special(&"emp_pulse")
		UpgradeId.BARRAGE_EXT:
			if "ult_duration" in player:
				player.ult_duration = minf(3.5, player.ult_duration + 0.5)
			if "ult_missile_damage" in player:
				player.ult_missile_damage = mini(3, player.ult_missile_damage + 1)
			var game := player.get_tree().get_first_node_in_group("game_state") if player.is_inside_tree() else null
			if game and "ult_cooldown" in game:
				game.ult_cooldown = minf(25.0, game.ult_cooldown + 2.5)
		UpgradeId.AMMO_EXPAND:
			if "mag_size" in player:
				player.mag_size += 2 if player.is_rail_beam else 6
				player.ammo_in_mag = player.mag_size
				player.reload_left = 0.0
			if pod and pod.unlocked:
				pod.salvo_count += 1
			if "_weapons" in player and player._weapons and "funnel_bit" in player._weapons:
				var fb: Node = player._weapons.funnel_bit
				if is_instance_valid(fb) and fb.bit_count > 0:
					fb.shots_per_fire += 1
