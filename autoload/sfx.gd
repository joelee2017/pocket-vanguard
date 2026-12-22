extends Node
## Game Boy 風格 8-bit 程式合成音效與動態情境配樂系統（Autoload: Sfx）
## 啟動時以純 GDScript 生成 AudioStreamWAV，免外部音檔、支援 Web/HTML5 與桌面版。

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8
const SAVE_PATH: String = "user://save_data.cfg"

var enabled: bool = true
var bgm_enabled: bool = true
var _streams: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _current_bgm: StringName = &""
var _pool_idx: int = 0
var _last_play_ms: Dictionary = {}


func _enter_tree() -> void:
	add_to_group("sfx_player")
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_load_settings()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -4.0
	add_child(_bgm_player)
	_build_sounds()
	_build_bgm()


func play(sound_name: StringName, db_offset: float = 0.0, min_gap_ms: int = 35) -> void:
	if not enabled or _players.is_empty():
		return
	var stream: AudioStreamWAV = _streams.get(sound_name)
	if not stream:
		return
	var now := Time.get_ticks_msec()
	var prev: int = int(_last_play_ms.get(sound_name, 0))
	if now - prev < min_gap_ms:
		return
	_last_play_ms[sound_name] = now

	var p := _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = -7.0 + db_offset
	p.play()


func play_bgm(bgm_name: StringName) -> void:
	if _current_bgm == bgm_name and _bgm_player and _bgm_player.playing:
		return
	_current_bgm = bgm_name
	if not bgm_enabled or not _bgm_player:
		return
	var stream: AudioStreamWAV = _bgm_streams.get(bgm_name)
	if stream:
		_bgm_player.stop()
		_bgm_player.volume_db = -3.0 if bgm_name == &"boss" else -4.0
		_bgm_player.stream = stream
		_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = &""
	if _bgm_player:
		_bgm_player.stop()


func set_enabled(v: bool) -> void:
	enabled = v
	if not enabled:
		for p in _players:
			p.stop()
	_save_settings()


func set_bgm_enabled(v: bool) -> void:
	bgm_enabled = v
	_save_settings()
	if not _bgm_player:
		return
	if not bgm_enabled:
		_bgm_player.stop()
	elif _current_bgm != &"":
		var stream: AudioStreamWAV = _bgm_streams.get(_current_bgm)
		if stream:
			_bgm_player.stream = stream
			_bgm_player.play()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		enabled = bool(cfg.get_value("audio", "sfx_enabled", true))
		bgm_enabled = bool(cfg.get_value("audio", "bgm_enabled", true))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("audio", "sfx_enabled", enabled)
	cfg.set_value("audio", "bgm_enabled", bgm_enabled)
	cfg.save(SAVE_PATH)


func _build_sounds() -> void:
	_streams[&"shoot"] = _make_sweep(0.08, 780.0, 260.0, 0.35, false)
	_streams[&"hit"] = _make_sweep(0.05, 320.0, 140.0, 0.30, true)
	_streams[&"explosion"] = _make_noise(0.22, 0.45, 0.9)
	_streams[&"big_explosion"] = _make_noise(0.55, 0.65, 1.4)
	_streams[&"dash"] = _make_noise(0.14, 0.32, 0.5)
	_streams[&"pickup"] = _make_notes([880.0, 1175.0], 0.045, 0.30)
	_streams[&"level_up"] = _make_notes([523.25, 659.25, 783.99, 1046.5], 0.07, 0.42)
	_streams[&"warning"] = _make_notes([620.0, 440.0, 620.0, 440.0], 0.09, 0.45)
	_streams[&"transform"] = _make_sweep(0.45, 220.0, 880.0, 0.45, false)
	_streams[&"ultimate"] = _make_notes([440.0, 660.0, 880.0, 1320.0], 0.06, 0.50)
	# 劇情與情境音效
	_streams[&"radio_open"] = _make_notes([1046.5, 1318.5, 1568.0], 0.045, 0.35)
	_streams[&"type_blip"] = _make_notes([980.0], 0.025, 0.22)
	_streams[&"ui_move"] = _make_notes([760.0], 0.022, 0.16)
	_streams[&"ui_confirm"] = _make_notes([880.0, 1320.0], 0.032, 0.24)
	_streams[&"mission_clear"] = _make_notes([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5], 0.09, 0.45)
	_streams[&"victory"] = _make_notes([523.25, 659.25, 783.99, 1046.5, 1174.66, 1318.51, 1567.98], 0.11, 0.48)
	_streams[&"game_over"] = _make_notes([392.0, 349.23, 329.63, 261.63], 0.18, 0.42)


func _build_bgm() -> void:
	# 標題／簡報：溫暖太空和弦墊音（Dm9 → Bbmaj7 → Gm7 → Asus4，每個和弦 1.6s）
	var title_chords := [
		[146.83, 293.66, 349.23, 440.0],   # Dm9
		[116.54, 233.08, 293.66, 440.0],   # Bbmaj7
		[98.0, 233.08, 293.66, 392.0],     # Gm7
		[110.0, 220.0, 293.66, 329.63],    # Asus4
	]
	_bgm_streams[&"title"] = _make_chord_loop(title_chords, 1.6, 0.68, false)

	# 關卡戰鬥：舒服流暢的外太空冒險和弦（Am7 → Fmaj7 → Cmaj7 → G6，每個和弦 1.2s）
	var battle_chords := [
		[110.0, 261.63, 329.63, 392.0],    # Am7
		[87.31, 220.0, 261.63, 329.63],    # Fmaj7
		[130.81, 261.63, 329.63, 493.88],  # Cmaj7
		[98.0, 246.94, 329.63, 392.0],     # G6
	]
	_bgm_streams[&"battle"] = _make_chord_loop(battle_chords, 1.2, 0.70, false)

	# BOSS 決戰：高壓迫感 8-bit 戰鼓＋方波重低音＋半音階張力琶音（每拍 0.28s）
	var boss_chords := [
		[82.41, 164.81, 246.94, 329.63],   # Em
		[87.31, 174.61, 261.63, 349.23],   # F (半音壓迫)
		[77.78, 155.56, 233.08, 311.13],   # D#dim
		[82.41, 164.81, 246.94, 329.63],   # Em
		[82.41, 164.81, 246.94, 349.23],   # Em(b6)
		[98.00, 196.00, 293.66, 392.00],   # G5
		[92.50, 185.00, 277.18, 369.99],   # F#5
		[61.74, 123.47, 185.00, 246.94],   # B5
	]
	_bgm_streams[&"boss"] = _make_chord_loop(boss_chords, 0.28, 0.68, true)


func _make_chord_loop(chords: Array, chord_sec: float, amp: float, pulse: bool) -> AudioStreamWAV:
	var per_chord := maxi(1, int(chord_sec * float(SAMPLE_RATE)))
	var total := per_chord * chords.size()
	var buf := PackedByteArray()
	buf.resize(total * 2)
	var phases: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var arp_phase := 0.0
	var kick_phase := 0.0
	for c_idx in chords.size():
		var chord: Array = chords[c_idx]
		for j in per_chord:
			var t := float(j) / float(per_chord)
			var env := minf(1.0, t * 12.0) * minf(1.0, (1.0 - t) * 12.0)
			var val := 0.0
			if pulse:
				# BOSS 專用：強拍低音戰鼓 + 方波重低音 + 急促高音張力切分（總振幅控制在 0.98 內防破音）
				var sub_step := int(t * 4.0)
				var sub_t := fposmod(t * 4.0, 1.0)
				var kick := 0.0
				if sub_step == 0 or sub_step == 2:
					if sub_t < 0.01:
						kick_phase = 0.0
					var k_freq := lerpf(140.0, 48.0, minf(1.0, sub_t * 3.5))
					kick_phase = fposmod(kick_phase + k_freq / float(SAMPLE_RATE), 1.0)
					kick = sin(kick_phase * TAU) * maxf(0.0, 1.0 - sub_t * 2.8) * 0.36
				var hihat := 0.0
				if sub_step == 1 or sub_step == 3:
					hihat = randf_range(-1.0, 1.0) * maxf(0.0, 1.0 - sub_t * 6.0) * 0.09
				var bass_gate := 0.35 + 0.65 * (1.0 - sub_t * 0.65)
				for v in mini(3, chord.size()):
					var freq := float(chord[v])
					var ph: float = fposmod(phases[v] + freq / float(SAMPLE_RATE), 1.0)
					phases[v] = ph
					var sq: float = 1.0 if ph < 0.5 else -1.0
					var saw: float = 1.0 - 2.0 * ph
					var s: float = (sq * 0.55 + saw * 0.45) if v == 0 else sin(ph * TAU) * 0.7 + sq * 0.3
					val += s * (0.24 if v == 0 else 0.12) * bass_gate
				var arp_idx: int = (sub_step + c_idx) % chord.size()
				var arp_freq := float(chord[arp_idx]) * 2.0
				arp_phase = fposmod(arp_phase + arp_freq / float(SAMPLE_RATE), 1.0)
				var arp_sq := 1.0 if arp_phase < 0.35 else -1.0
				val += arp_sq * maxf(0.0, 1.0 - sub_t * 1.8) * 0.14 + kick + hihat
			else:
				for v in mini(4, chord.size()):
					var freq := float(chord[v])
					phases[v] = fposmod(phases[v] + freq / float(SAMPLE_RATE), 1.0)
					var s := sin(phases[v] * TAU) * 0.78 + sin(phases[v] * 2.0 * TAU) * 0.22
					val += s * (0.34 if v == 0 else 0.22)
			var sample := clampi(int(roundf(val * env * amp * 32767.0)), -32767, 32767)
			buf.encode_s16((c_idx * per_chord + j) * 2, sample)
	var wav := _wrap_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav


func _make_sweep(dur: float, f0: float, f1: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var n := maxi(1, int(dur * float(SAMPLE_RATE)))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		phase = fposmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var sq := 1.0 if phase < 0.5 else -1.0
		var val := sq
		if add_noise:
			val = lerpf(sq, randf_range(-1.0, 1.0), 0.45)
		var env := (1.0 - t) * amp
		var sample := clampi(int(roundf(val * env * 32767.0)), -32767, 32767)
		buf.encode_s16(i * 2, sample)
	return _wrap_wav(buf)


func _make_noise(dur: float, amp: float, pitch_step: float) -> AudioStreamWAV:
	var n := maxi(1, int(dur * float(SAMPLE_RATE)))
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var hold := 0.0
	var hold_len := maxi(2, int(6.0 * pitch_step))
	for i in n:
		var t := float(i) / float(n)
		if i % hold_len == 0:
			hold = randf_range(-1.0, 1.0)
			if t > 0.4:
				hold_len = maxi(3, int(10.0 * pitch_step))
		var env := pow(1.0 - t, 1.2) * amp
		var sample := clampi(int(roundf(hold * env * 32767.0)), -32767, 32767)
		buf.encode_s16(i * 2, sample)
	return _wrap_wav(buf)


func _make_notes(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var per_note := maxi(1, int(note_dur * float(SAMPLE_RATE)))
	var total := per_note * freqs.size()
	var buf := PackedByteArray()
	buf.resize(total * 2)
	var phase := 0.0
	for idx in freqs.size():
		var freq := float(freqs[idx])
		for j in per_note:
			var t := float(j) / float(per_note)
			phase = fposmod(phase + freq / float(SAMPLE_RATE), 1.0)
			var sq := 1.0 if phase < 0.5 else -1.0
			var env := (1.0 - t * 0.65) * amp
			var sample := clampi(int(roundf(sq * env * 32767.0)), -32767, 32767)
			buf.encode_s16((idx * per_note + j) * 2, sample)
	return _wrap_wav(buf)


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
