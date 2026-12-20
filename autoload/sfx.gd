extends Node
## Game Boy 風格 8-bit 程式合成音效系統（Autoload: Sfx）
## 啟動時即以純 GDScript 生成 AudioStreamWAV，免外部音檔、支援 Web/HTML5 與桌面版。

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

var enabled: bool = true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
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
	_build_sounds()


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


func set_enabled(v: bool) -> void:
	enabled = v
	if not enabled:
		for p in _players:
			p.stop()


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
