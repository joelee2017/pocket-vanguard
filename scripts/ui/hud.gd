extends Control
## 戰術 HUD（頂部 24px）：顯示 HP 格、波次、分數與快捷鍵提示。

@onready var bar: ColorRect = $Bar
@onready var title_label: Label = $Bar/Title
@onready var info_label: Label = $Bar/Info
@onready var exp_fill: ColorRect = $Bar/ExpBarBg/ExpBarFill

var _hp_icons: Control
var _boost_bar: Control
var _weapon_bars: Control
var _boss_warn: Control
var _sector_lbl: Label
var _sector_timer: float = 0.0
var _boss_warn_rem: int = -1
var _boss_warn_sfx_played: bool = false
var _player: Node
var _wave_dir: Node
var _hp: int = 5
var _max_hp: int = 5
var _pod_ratio: float = -1.0
var _tick_acc: float = 0.0


func _ready() -> void:
	PixelFontHelper.apply_to_tree(self)
	var palette := get_node_or_null("/root/Palette")
	if palette:
		palette.palette_changed.connect(_on_any_changed)
	if L10n and L10n.has_signal("language_changed"):
		L10n.language_changed.connect(_on_any_changed)
	var game := get_tree().get_first_node_in_group("game_state")
	if game:
		game.score_changed.connect(_on_any_changed)
		game.wave_changed.connect(_on_any_changed)
		game.exp_changed.connect(_on_exp_changed)

	_hp_icons = Control.new()
	_hp_icons.position = Vector2(4.0, 5.0)
	_hp_icons.size = Vector2(88.0, 11.0)
	_hp_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_icons.draw.connect(_draw_hp_icons)
	bar.add_child(_hp_icons)
	bar.resized.connect(_refresh)

	_boost_bar = Control.new()
	_boost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_bar.draw.connect(_draw_boost_bar)
	add_child(_boost_bar)

	_weapon_bars = Control.new()
	_weapon_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_bars.draw.connect(_draw_weapon_bars)
	add_child(_weapon_bars)

	_boss_warn = Control.new()
	_boss_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_warn.draw.connect(_draw_boss_warn)
	add_child(_boss_warn)

	_sector_lbl = Label.new()
	_sector_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_sector_lbl.offset_left = -160.0
	_sector_lbl.offset_top = -18.0
	_sector_lbl.offset_right = 160.0
	_sector_lbl.offset_bottom = 18.0
	_sector_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sector_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sector_lbl.add_theme_font_size_override("font_size", 16)
	_sector_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_sector_lbl.visible = false
	_sector_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sector_lbl)
	PixelFontHelper.apply_to_tree(_sector_lbl)

	_player = get_tree().get_first_node_in_group("player")
	_wave_dir = get_tree().get_first_node_in_group("wave_director")
	if _player:
		if _player.has_signal("mecha_changed"):
			_player.mecha_changed.connect(_on_any_changed)
		if _player.has_signal("hp_changed"):
			_player.hp_changed.connect(_on_hp_changed)
		var pod := _player.get_node_or_null("MissilePod")
		if pod and pod.has_signal("reload_progress"):
			pod.reload_progress.connect(_on_pod_progress)
		if "hp" in _player and "max_hp" in _player:
			_hp = _player.hp
			_max_hp = _player.max_hp
	_refresh()


func _on_any_changed(_arg = null) -> void:
	_refresh()


func _on_hp_changed(new_hp: int, new_max: int) -> void:
	_hp = new_hp
	_max_hp = new_max
	_refresh()


func _on_pod_progress(ratio: float) -> void:
	_pod_ratio = ratio
	_refresh()


func _on_exp_changed(_exp: int, _next: int, _lv: int) -> void:
	_refresh()


func show_sector_banner(stage_num: int) -> void:
	if not _sector_lbl:
		return
	_sector_lbl.text = L10n.t("ui.sector.start", {"num": "%02d" % stage_num})
	_sector_lbl.visible = true
	_sector_timer = 0.75


func _process(delta: float) -> void:
	if _sector_timer > 0.0:
		_sector_timer = maxf(0.0, _sector_timer - delta)
		if _sector_lbl:
			_sector_lbl.modulate.a = clampf(_sector_timer / 0.25, 0.0, 1.0)
			if _sector_timer <= 0.0:
				_sector_lbl.visible = false
	_tick_acc += delta
	if _tick_acc >= 0.08:
		_tick_acc = 0.0
		_refresh()
		var vp := get_viewport_rect().size
		if _boost_bar:
			var bw := minf(136.0, vp.x * 0.42)
			_boost_bar.position = Vector2((vp.x - bw) * 0.5, minf(vp.y - 14.0, 306.0))
			_boost_bar.size = Vector2(bw, 8.0)
			_boost_bar.queue_redraw()
		if _weapon_bars:
			_weapon_bars.position = Vector2(vp.x - 74.0, minf(vp.y - 98.0, 222.0))
			_weapon_bars.size = Vector2(68.0, 80.0)
			_weapon_bars.queue_redraw()
		_update_boss_warn(vp)


func _update_boss_warn(vp: Vector2) -> void:
	if not _boss_warn:
		return
	_boss_warn_rem = -1
	var boss_alive := not get_tree().get_nodes_in_group("bosses").is_empty()
	if not boss_alive and is_instance_valid(_wave_dir) and _wave_dir.has_method("is_next_wave_boss") and _wave_dir.is_next_wave_boss():
		var rem: int = ceili(float(_wave_dir.get_time_to_next_wave()))
		if rem > 0 and rem <= 20:
			_boss_warn_rem = rem
			if rem <= 5 and not _boss_warn_sfx_played:
				_boss_warn_sfx_played = true
				var sfx := get_tree().get_first_node_in_group("sfx_player")
				if sfx and sfx.has_method("play"):
					sfx.play(&"warning", 0.5, 250)
	if _boss_warn_rem <= 0 or _boss_warn_rem > 5:
		_boss_warn_sfx_played = false
	_boss_warn.visible = _boss_warn_rem > 0
	if _boss_warn.visible:
		var bw := minf(260.0, vp.x - 40.0)
		_boss_warn.position = Vector2((vp.x - bw) * 0.5, 32.0)
		_boss_warn.size = Vector2(bw, 26.0)
		_boss_warn.queue_redraw()


func _draw_boss_warn() -> void:
	if not _boss_warn or _boss_warn_rem <= 0:
		return
	var font := PixelFontHelper.get_crisp_font()
	var w := _boss_warn.size.x
	var near := _boss_warn_rem <= 5
	var blink := int(Time.get_ticks_msec() / (140 if near else 320)) % 2 == 0
	if near:
		_boss_warn.draw_rect(Rect2(0.0, 0.0, w, 24.0), Color(0.0, 0.0, 0.0, 0.9))
		_boss_warn.draw_rect(Rect2(0.0, 0.0, w, 24.0), Color(1.0, 1.0, 1.0) if blink else Color(0.66, 0.66, 0.66), false, 2.0)
		var txt := L10n.t("ui.boss.countdown_near", {"sec": _boss_warn_rem})
		_boss_warn.draw_string(font, Vector2(0.0, 17.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(1.0, 1.0, 1.0) if blink else Color(0.66, 0.66, 0.66))
	else:
		_boss_warn.draw_rect(Rect2(12.0, 2.0, w - 24.0, 18.0), Color(0.0, 0.0, 0.0, 0.72))
		_boss_warn.draw_rect(Rect2(12.0, 2.0, w - 24.0, 18.0), Color(0.66, 0.66, 0.66), false, 1.0)
		var txt := L10n.t("ui.boss.countdown_far", {"sec": _boss_warn_rem})
		_boss_warn.draw_string(font, Vector2(12.0, 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 24.0, 10, Color(1.0, 1.0, 1.0) if blink else Color(0.66, 0.66, 0.66))


func _draw_boost_bar() -> void:
	if not _boost_bar or not is_instance_valid(_player):
		return
	var en: float = _player.boost_en if "boost_en" in _player else 100.0
	var max_en: float = _player.boost_max_en if "boost_max_en" in _player else 100.0
	var overheated: bool = ("_boost_overheat_timer" in _player and _player._boost_overheat_timer > 0.0)
	var boosting: bool = ("is_boosting" in _player and _player.is_boosting)
	var ratio := clampf(en / maxf(1.0, max_en), 0.0, 1.0)
	var w := _boost_bar.size.x
	var h := _boost_bar.size.y
	_boost_bar.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 0.42))
	var fill_w := roundf((w - 2.0) * ratio)
	if fill_w > 0.0:
		var fcol := Color(0.66, 0.66, 0.66, 0.55) if overheated else (Color(1.0, 1.0, 1.0, 0.92) if boosting else Color(1.0, 1.0, 1.0, 0.72))
		_boost_bar.draw_rect(Rect2(1.0, 1.0, fill_w, h - 2.0), fcol)
	_boost_bar.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.66, 0.66, 0.66, 0.65), false, 1.0)


func _draw_weapon_bars() -> void:
	if not _weapon_bars or not is_instance_valid(_player):
		return
	var game := get_tree().get_first_node_in_group("game_state")
	var blink := int(Time.get_ticks_msec() / 220) % 2 == 0

	var ult_cd: float = game.ult_cooldown_left if (game and "ult_cooldown_left" in game) else 0.0
	var ult_max: float = game.ult_cooldown if (game and "ult_cooldown" in game) else 15.0
	var ult_ratio := clampf(1.0 - ult_cd / maxf(1.0, ult_max), 0.0, 1.0)

	var mag_sz: int = _player.mag_size if "mag_size" in _player else 24
	var ammo_cur: int = _player.ammo_in_mag if "ammo_in_mag" in _player else mag_sz
	var rel_left: float = _player.reload_left if "reload_left" in _player else 0.0
	var rel_max: float = _player.reload_time if "reload_time" in _player else 0.95
	var reloading := rel_left > 0.0
	var ammo_ratio := clampf(1.0 - rel_left / maxf(0.1, rel_max), 0.0, 1.0) if reloading else clampf(float(ammo_cur) / maxf(1.0, float(mag_sz)), 0.0, 1.0)

	var bars: Array[Dictionary] = [
		{"kind": "ammo", "ratio": ammo_ratio, "ready": not reloading and ammo_cur == mag_sz, "reloading": reloading},
		{"kind": "burst", "ratio": ult_ratio, "ready": ult_cd <= 0.05, "reloading": false},
	]
	if _pod_ratio >= 0.0:
		bars.append({"kind": "missile", "ratio": clampf(_pod_ratio, 0.0, 1.0), "ready": _pod_ratio >= 0.99})

	if "_weapons" in _player and _player._weapons:
		var w: Node = _player._weapons
		if "emp_emitter" in w:
			var emp: Node = w.emp_emitter
			if is_instance_valid(emp) and "level" in emp and emp.level > 0:
				var e_cd: float = emp._timer if "_timer" in emp else 0.0
				var e_max: float = emp.cooldown if "cooldown" in emp else 5.2
				var e_ratio := clampf(1.0 - e_cd / maxf(0.5, e_max), 0.0, 1.0)
				bars.append({"kind": "emp", "ratio": e_ratio, "ready": e_cd <= 0.1, "reloading": false})
		if "funnel_bit" in w:
			var fb: Node = w.funnel_bit
			if is_instance_valid(fb) and "bit_count" in fb and fb.bit_count > 0:
				var f_cd: float = fb._timer if "_timer" in fb else 0.0
				var f_max: float = fb.fire_interval if "fire_interval" in fb else 2.0
				var f_ratio := clampf(1.0 - f_cd / maxf(0.2, f_max), 0.0, 1.0)
				bars.append({"kind": "funnel", "ratio": f_ratio, "ready": f_cd <= 0.1, "reloading": false})

	var total_h := _weapon_bars.size.y
	for i in bars.size():
		var b: Dictionary = bars[i]
		# 由下往上靠右排列（右下角上方）
		var ry := total_h - float(i + 1) * 14.0
		var bar_w := 48.0
		var bar_h := 7.0
		var bx := 6.0
		var ready := bool(b["ready"])
		var ratio := float(b["ratio"])

		_weapon_bars.draw_rect(Rect2(bx, ry + 1.0, bar_w, bar_h), Color(0.0, 0.0, 0.0, 0.52))
		var fw := roundf((bar_w - 2.0) * ratio)
		if fw > 0.0:
			var is_rel := bool(b.get("reloading", false))
			var fcol := Color(0.66, 0.66, 0.66, 0.85 if blink else 0.45) if is_rel else ((Color(1.0, 1.0, 1.0, 0.95) if blink else Color(0.66, 0.66, 0.66, 0.85)) if ready else Color(0.66, 0.66, 0.66, 0.78))
			_weapon_bars.draw_rect(Rect2(bx + 1.0, ry + 2.0, fw, bar_h - 2.0), fcol)
		var bcol := Color(1.0, 1.0, 1.0, 0.9) if (ready and blink) else Color(0.66, 0.66, 0.66, 0.7)
		_weapon_bars.draw_rect(Rect2(bx, ry + 1.0, bar_w, bar_h), bcol, false, 1.0)

		# 右側純像素小圖示（9x9，無文字）
		var ix := 57.0
		var iy := ry
		var icol := Color(1.0, 1.0, 1.0) if (not bool(b.get("reloading", false))) else Color(0.66, 0.66, 0.66)
		match str(b["kind"]):
			"ammo":
				_weapon_bars.draw_rect(Rect2(ix + 1.5, iy + 2.0, 2.0, 6.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 4.5, iy + 2.0, 2.0, 6.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 7.5, iy + 2.0, 1.5, 6.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 2.0, iy + 1.0, 1.0, 1.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 5.0, iy + 1.0, 1.0, 1.0), icol)
			"burst":
				_weapon_bars.draw_rect(Rect2(ix + 4.0, iy + 1.0, 1.5, 6.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 1.0, iy + 3.0, 1.5, 4.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 7.0, iy + 3.0, 1.5, 4.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 2.5, iy + 7.0, 4.5, 1.5), icol)
			"missile":
				_weapon_bars.draw_line(Vector2(ix + 1.5, iy + 7.5), Vector2(ix + 7.5, iy + 1.5), icol, 2.0)
				_weapon_bars.draw_rect(Rect2(ix + 6.0, iy + 1.0, 2.5, 2.5), icol)
				_weapon_bars.draw_rect(Rect2(ix + 1.0, iy + 6.0, 2.0, 2.0), Color(0.66, 0.66, 0.66))
			"emp":
				_weapon_bars.draw_arc(Vector2(ix + 4.5, iy + 4.5), 3.8, 0.0, TAU, 12, icol, 1.2)
				_weapon_bars.draw_rect(Rect2(ix + 3.5, iy + 3.5, 2.0, 2.0), icol)
			"funnel":
				_weapon_bars.draw_rect(Rect2(ix + 3.5, iy + 1.0, 2.0, 2.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 1.0, iy + 4.0, 2.0, 2.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 6.0, iy + 4.0, 2.0, 2.0), icol)
				_weapon_bars.draw_rect(Rect2(ix + 3.5, iy + 6.5, 2.0, 2.0), icol)


func _draw_hp_icons() -> void:
	if not _hp_icons:
		return
	var shown := mini(8, _max_hp)
	for i in shown:
		var rx := float(i * 7)
		if i < _hp:
			_hp_icons.draw_rect(Rect2(rx, 1.0, 5.0, 9.0), Color(1.0, 1.0, 1.0))
		else:
			_hp_icons.draw_rect(Rect2(rx, 1.0, 5.0, 9.0), Color(0.33, 0.33, 0.33), false, 1.0)
	if _max_hp > 8:
		var font := PixelFontHelper.get_crisp_font()
		var extra_col := Color(1.0, 1.0, 1.0) if _hp > 8 else Color(0.66, 0.66, 0.66)
		_hp_icons.draw_string(font, Vector2(float(shown * 7) + 1.0, 9.0), "+%d" % (_max_hp - 8), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, extra_col)


func _refresh() -> void:
	var shown := mini(8, _max_hp)
	var hp_w := float(shown * 7) + (20.0 if _max_hp > 8 else 4.0)
	if _hp_icons:
		_hp_icons.queue_redraw()
	var game := get_tree().get_first_node_in_group("game_state")
	var wave_num: int = game.wave if game else 1
	var score_num: int = game.score if game else 0
	var lv_num: int = game.level if game else 1
	var exp_num: int = game.exp if game else 0
	var exp_next: int = game.exp_to_next if game else 10
	var t_sec: int = maxi(0, int(game.elapsed_time)) if game else 0
	var time_str := "%02d:%02d" % [int(t_sec / 60), t_sec % 60]
	var rem_str := ""
	if not is_instance_valid(_wave_dir):
		_wave_dir = get_tree().get_first_node_in_group("wave_director")
	if is_instance_valid(_wave_dir) and _wave_dir.has_method("get_time_to_next_wave"):
		var rem: int = ceili(float(_wave_dir.get_time_to_next_wave()))
		var is_b: bool = bool(_wave_dir.is_next_wave_boss())
		rem_str = (" BOSS:%ds" % rem) if (is_b and rem <= 6) else (" %ds" % rem)

	title_label.position.x = 4.0 + hp_w
	title_label.size.x = maxf(80.0, bar.size.x - title_label.position.x - 106.0)
	title_label.text = "W%d%s LV%d" % [wave_num, rem_str, lv_num]
	if exp_fill:
		var bar_w: float = bar.size.x if bar else get_viewport_rect().size.x
		var exp_ratio := clampf(float(exp_num) / maxf(1.0, float(exp_next)), 0.0, 1.0)
		exp_fill.size.x = roundf(bar_w * exp_ratio)

	info_label.text = "%s %05d" % [time_str, score_num]
