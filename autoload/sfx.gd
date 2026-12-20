extends Node
## Game Boy 風格 8-bit 程式合成音效與動態情境配樂系統（Autoload: Sfx）
## 啟動時以純 GDScript 生成 AudioStreamWAV，免外部音檔、支援 Web/HTML5 與桌面版。

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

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
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -18.0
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
	p.volume_db = -8.0 + db_offset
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
		_bgm_player.volume_db = -14.0 if bgm_name == &"boss" else -18.0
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


func set_bgm_enabled(v: bool) -> void:
	bgm_enabled = v
	if not _bgm_player:
		return
	if not bgm_enabled:
		_bgm_player.stop()
	elif _current_bgm != &"":
		var stream: AudioStreamWAV = _bgm_streams.get(_current_bgm)
		if stream:
			_bgm_player.stream = stream
			_bgm_player.play()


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
	_streams[&"mission_clear"] = _make_notes([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5], 0.09, 0.45)
	_streams[&"victory"] = _make_notes([523.25, 659.25, 783.99, 1046.5, 1174.66, 1318.51, 1567.98], 0.11, 0.48)
	_streams[&"game_over"] = _make_notes([392.0, 349.23, 329.63, 261.63], 0.18, 0.42)


func _build_bgm() -> void:
	# 標題／簡報：深邃外太空環境音（慢拍、大量留白、低頻溫暖正弦波）
	var title_lead := [
		220.0, 0.0, 0.0, 261.63, 0.0, 0.0, 329.63, 0.0,
		293.66, 0.0, 0.0, 0.0, 246.94, 0.0, 220.0, 0.0,
	]
	var title_bass := [
		110.0, 110.0, 0.0, 0.0, 130.81, 130.81, 0.0, 0.0,
		98.0, 98.0, 0.0, 0.0, 110.0, 110.0, 0.0, 0.0,
	]
	_bgm_streams[&"title"] = _make_space_loop(title_lead, title_bass, 0.34, 0.32)

	# 關卡戰鬥：外太空巡航推進（中慢拍、柔和合成波、有呼吸空間不刺耳）
	var battle_lead := [
		220.0, 0.0, 261.63, 0.0, 329.63, 0.0, 0.0, 293.66,
		261.63, 0.0, 0.0, 220.0, 196.0, 0.0, 220.0, 0.0,
		246.94, 0.0, 293.66, 0.0, 349.23, 0.0, 0.0, 329.63,
		293.66, 0.0, 246.94, 0.0, 220.0, 0.0, 0.0, 0.0,
	]
	var battle_bass := [
		110.0, 0.0, 110.0, 0.0, 130.81, 0.0, 130.81, 0.0,
		98.0, 0.0, 98.0, 0.0, 110.0, 0.0, 110.0, 0.0,
		123.47, 0.0, 123.47, 0.0, 146.83, 0.0, 146.83, 0.0,
		110.0, 0.0, 98.0, 0.0, 110.0, 0.0, 0.0, 0.0,
	]
	_bgm_streams[&"battle"] = _make_space_loop(battle_lead, battle_bass, 0.25, 0.34)

	# BOSS 決戰：低沉重壓太空魔王脈動（加入鋸齒/脈衝質感＋加快節拍，與一般探索明顯區隔）
	var boss_lead := [
		220.0, 233.08, 0.0, 261.63, 293.66, 0.0, 233.08, 0.0,
		220.0, 0.0, 261.63, 311.13, 293.66, 0.0, 261.63, 233.08,
		196.0, 220.0, 0.0, 233.08, 261.63, 0.0, 220.0, 0.0,
		196.0, 0.0, 233.08, 220.0, 196.0, 174.61, 196.0, 0.0,
	]
	var boss_bass := [
		82.41, 82.41, 110.0, 87.31, 82.41, 110.0, 98.0, 82.41,
		82.41, 82.41, 110.0, 92.50, 87.31, 110.0, 82.41, 82.41,
		73.42, 73.42, 98.0, 82.41, 87.31, 98.0, 82.41, 73.42,
		73.42, 73.42, 98.0, 87.31, 82.41, 98.0, 73.42, 73.42,
	]
	_bgm_streams[&"boss"] = _make_space_loop(boss_lead, boss_bass, 0.15, 0.45, true)


func _make_space_loop(lead_notes: Array, bass_notes: Array, step_sec: float, amp: float, intense: bool = false) -> AudioStreamWAV:
	var per_step := maxi(1, int(step_sec * float(SAMPLE_RATE)))
	var steps := mini(lead_notes.size(), bass_notes.size())
	var total := per_step * steps
	var buf := PackedByteArray()
	buf.resize(total)
	var ph_lead := 0.0
	var ph_bass := 0.0
	for s in steps:
		var fl := float(lead_notes[s])
		var fb := float(bass_notes[s])
		for j in per_step:
			var t := float(j) / float(per_step)
			var env := minf(1.0, t * 10.0) * (1.0 - t * 0.55)
			var val := 0.0
			if fl > 1.0:
				ph_lead += fl / float(SAMPLE_RATE)
				var s_l := sin(ph_lead * TAU) * 0.78 + sin(ph_lead * TAU * 2.0) * 0.22
				if intense:
					var tri := 1.0 - 4.0 * absf(fposmod(ph_lead, 1.0) - 0.5)
					s_l = lerpf(s_l, tri, 0.55)
				val += s_l * 0.55
			if fb > 1.0:
				ph_bass += fb / float(SAMPLE_RATE)
				var s_b := sin(ph_bass * TAU) * 0.85 + sin(ph_bass * TAU * 3.0) * 0.15
				if intense:
					var saw := fposmod(ph_bass, 1.0) * 2.0 - 1.0
					s_b = lerpf(s_b, saw, 0.45)
				val += s_b * 0.55
			var sample := clampi(int(roundf((val * env * amp * 0.5 + 0.5) * 255.0)), 0, 255)
			buf[s * per_step + j] = sample
	var wav := _wrap_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav


func _make_sweep(dur: float, f0: float, f1: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var n := maxi(1, int(dur * float(SAMPLE_RATE)))
	var buf := PackedByteArray()
	buf.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		phase += freq / float(SAMPLE_RATE)
		var sq := 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
		var val := sq
		if add_noise:
			val = lerpf(sq, randf_range(-1.0, 1.0), 0.45)
		var env := (1.0 - t) * amp
		var sample := clampi(int(roundf((val * env * 0.5 + 0.5) * 255.0)), 0, 255)
		buf[i] = sample
	return _wrap_wav(buf)


func _make_noise(dur: float, amp: float, pitch_step: float) -> AudioStreamWAV:
	var n := maxi(1, int(dur * float(SAMPLE_RATE)))
	var buf := PackedByteArray()
	buf.resize(n)
	var hold := 0.0
	var hold_len := maxi(2, int(6.0 * pitch_step))
	for i in n:
		var t := float(i) / float(n)
		if i % hold_len == 0:
			hold = randf_range(-1.0, 1.0)
			if t > 0.4:
				hold_len = maxi(3, int(10.0 * pitch_step))
		var env := pow(1.0 - t, 1.2) * amp
		var sample := clampi(int(roundf((hold * env * 0.5 + 0.5) * 255.0)), 0, 255)
		buf[i] = sample
	return _wrap_wav(buf)


func _make_notes(freqs: Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var per_note := maxi(1, int(note_dur * float(SAMPLE_RATE)))
	var total := per_note * freqs.size()
	var buf := PackedByteArray()
	buf.resize(total)
	var phase := 0.0
	for idx in freqs.size():
		var freq := float(freqs[idx])
		for j in per_note:
			var t := float(j) / float(per_note)
			phase += freq / float(SAMPLE_RATE)
			var sq := 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
			var env := (1.0 - t * 0.65) * amp
			var sample := clampi(int(roundf((sq * env * 0.5 + 0.5) * 255.0)), 0, 255)
			buf[idx * per_note + j] = sample
	return _wrap_wav(buf)


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
