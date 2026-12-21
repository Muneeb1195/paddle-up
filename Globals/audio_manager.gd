extends Node

class_name Audio

const SAMPLE_RATE : float = 22050.0
const MUSIC_SAMPLE_RATE : float = 11025.0
const POOL_SIZE : int = 5
const TRACK_DURATION_SEC : float = 120.0
const TRACK_GAP_SEC : float = 10.0
const MUSIC_VOLUME_DB : float = -17.0

const TRACKS : Array[Dictionary] = [
	{"step": 0.65, "timbre": 0, "bass": [130.81, 146.83, 164.81, 130.81], "melody": [261.63, 196.00, 220.00, 196.00, 293.66, 220.00, 261.63, 196.00]},
	{"step": 0.50, "timbre": 1, "bass": [110.00, 130.81, 146.83, 110.00], "melody": [220.00, 261.63, 329.63, 261.63, 293.66, 246.94, 220.00, 196.00]},
	{"step": 0.44, "timbre": 2, "bass": [174.61, 164.81, 146.83, 130.81], "melody": [349.23, 293.66, 261.63, 329.63, 293.66, 261.63, 220.00, 261.63]},
	{"step": 0.72, "timbre": 1, "bass": [98.00, 110.00, 123.47, 98.00], "melody": [196.00, 246.94, 293.66, 246.94, 220.00, 261.63, 293.66, 246.94]},
	{"step": 0.38, "timbre": 2, "bass": [146.83, 174.61, 196.00, 146.83], "melody": [293.66, 349.23, 440.00, 349.23, 392.00, 329.63, 293.66, 261.63]},
	{"step": 0.60, "timbre": 0, "bass": [164.81, 146.83, 130.81, 123.47], "melody": [329.63, 293.66, 261.63, 246.94, 220.00, 246.94, 261.63, 293.66]},
	{"step": 0.42, "timbre": 1, "bass": [130.81, 164.81, 196.00, 164.81], "melody": [261.63, 329.63, 392.00, 329.63, 440.00, 392.00, 329.63, 293.66]},
	{"step": 0.68, "timbre": 2, "bass": [123.47, 110.00, 98.00, 110.00], "melody": [246.94, 293.66, 220.00, 261.63, 196.00, 246.94, 220.00, 196.00]},
	{"step": 0.36, "timbre": 0, "bass": [110.00, 146.83, 164.81, 130.81], "melody": [220.00, 293.66, 329.63, 261.63, 392.00, 329.63, 293.66, 220.00]},
	{"step": 0.54, "timbre": 1, "bass": [146.83, 130.81, 110.00, 130.81], "melody": [293.66, 261.63, 220.00, 261.63, 329.63, 293.66, 261.63, 220.00]},
]

@onready var ball_spawn: AudioStreamPlayer = $BallSpawn
@onready var button_press: AudioStreamPlayer = $ButtonPress

var _sfx_pool : Array[AudioStreamPlayer] = []
var _pool_idx : int = 0
var _last_hit_ms : int = 0
var _last_brick_ms : int = 0
var _last_break_ms : int = 0

var _wav_paddle : AudioStreamWAV
var _wav_brick : AudioStreamWAV
var _wav_break : AudioStreamWAV
var _wav_bonus : AudioStreamWAV
var _wav_level_up : AudioStreamWAV
var _wav_buy : AudioStreamWAV
var _wav_deny : AudioStreamWAV

var _music_player : AudioStreamPlayer = null
var _music_timer : Timer = null
var _music_tween : Tween = null
var _music_in_gap : bool = false
var _track_idx : int = 0
var _sfx_enabled : bool = true
var _music_enabled : bool = true
var _ad_muted : bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_enabled = SaveManager.sfx_enabled
	_music_enabled = SaveManager.music_enabled
	_track_idx = randi() % TRACKS.size()

	for _i : int in POOL_SIZE:
		var p : AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -9.0
		add_child(p)
		_sfx_pool.append(p)

	_wav_paddle = _bake_wav([195.0], 0.05, 0.30)
	_wav_brick = _bake_wav([220.0], 0.035, 0.24)
	_wav_break = _bake_wav([250.0, 315.0], 0.05, 0.28)
	_wav_bonus = _bake_wav([330.0, 415.0], 0.065, 0.30)
	_wav_level_up = _bake_wav([261.63, 329.63, 392.00], 0.12, 0.32)
	_wav_buy = _bake_wav([329.63, 440.00], 0.08, 0.28)
	_wav_deny = _bake_wav([170.0, 145.0], 0.06, 0.26)
	ball_spawn.stream = _bake_swoosh_wav()
	button_press.stream = _bake_tick_wav()

	_setup_music()
	set_sfx_enabled(_sfx_enabled)
	set_music_enabled(_music_enabled)

func _setup_music() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = MUSIC_VOLUME_DB
	add_child(_music_player)
	_music_timer = Timer.new()
	_music_timer.one_shot = true
	_music_timer.timeout.connect(_on_music_timer_timeout)
	add_child(_music_timer)
	if _music_enabled:
		_start_current_track()

func _start_current_track() -> void:
	if _music_player == null or _music_timer == null:
		return
	_music_in_gap = false
	_music_player.stream = _bake_music_loop(TRACKS[_track_idx])
	_music_player.volume_db = -55.0
	_music_player.play()
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", MUSIC_VOLUME_DB, 2.0)
	_music_timer.start(maxf(1.0, TRACK_DURATION_SEC - 2.0))

func _on_music_timer_timeout() -> void:
	if not _music_enabled or _music_player == null:
		return
	if not _music_in_gap:
		_music_in_gap = true
		if _music_tween != null and _music_tween.is_valid():
			_music_tween.kill()
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -55.0, 2.0)
		_music_tween.tween_callback(func() -> void:
			if _music_player != null:
				_music_player.stop()
			if _music_enabled and _music_timer != null:
				_music_timer.start(TRACK_GAP_SEC)
		)
	else:
		_track_idx = (_track_idx + 1) % TRACKS.size()
		_start_current_track()

func _bake_music_loop(track : Dictionary) -> AudioStreamWAV:
	var step_dur : float = float(track["step"])
	var timbre : int = int(track["timbre"])
	var bass_notes : Array = track["bass"] as Array
	var mel_notes : Array = track["melody"] as Array
	var steps_count : int = 16
	var total_samples : int = int(round(float(steps_count) * step_dur * MUSIC_SAMPLE_RATE))
	var data : PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)
	var dt : float = 1.0 / MUSIC_SAMPLE_RATE
	var mel_phase : float = 0.0
	var bass_phase : float = 0.0
	var fade_samples : float = MUSIC_SAMPLE_RATE * 0.02
	for idx : int in total_samples:
		var t : float = float(idx) * dt
		var step_time : float = fposmod(t, step_dur)
		var note_idx : int = int(t / step_dur)
		var mel_freq : float = float(mel_notes[note_idx % mel_notes.size()])
		var bass_freq : float = float(bass_notes[int(float(note_idx) / 4.0) % bass_notes.size()])
		mel_phase = fposmod(mel_phase + mel_freq * dt, 1.0)
		bass_phase = fposmod(bass_phase + bass_freq * dt, 1.0)
		var mel_wave : float = sin(TAU * mel_phase)
		if timbre == 1:
			mel_wave = mel_wave * 0.75 + sin(TAU * mel_phase * 2.0) * 0.25
		elif timbre == 2:
			mel_wave = 1.0 - 4.0 * absf(mel_phase - 0.5)
		var mel_env : float = minf(1.0, step_time / 0.03) * exp(-3.2 * step_time)
		var bass_wave : float = sin(TAU * bass_phase) * 0.45
		var loop_env : float = minf(1.0, float(idx) / fade_samples) * minf(1.0, float(total_samples - 1 - idx) / fade_samples)
		var sample : float = (mel_wave * mel_env * 0.18 + bass_wave * 0.14) * loop_env
		data.encode_s16(idx * 2, clampi(int(sample * 32767.0), -32767, 32767))
	var wav : AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(MUSIC_SAMPLE_RATE)
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.data = data
	wav.loop_end = maxi(1, total_samples - 2)
	return wav

func set_sfx_enabled(enabled : bool) -> void:
	_sfx_enabled = enabled
	ball_spawn.volume_db = -4.0 if enabled else -80.0
	button_press.volume_db = 0.0 if enabled else -80.0

func set_music_enabled(enabled : bool) -> void:
	_music_enabled = enabled
	if _music_player == null:
		return
	if enabled:
		if not _music_player.playing and not _music_in_gap:
			_start_current_track()
	else:
		if _music_tween != null and _music_tween.is_valid():
			_music_tween.kill()
		if _music_timer != null:
			_music_timer.stop()
		_music_in_gap = false
		_music_player.stop()

func set_ad_muted(muted : bool) -> void:
	if _ad_muted == muted:
		return
	_ad_muted = muted
	AudioServer.set_bus_mute(0, muted)
	if _music_player != null:
		_music_player.stream_paused = muted

func _exit_tree() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if _music_timer != null:
		_music_timer.stop()
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null

func _bake_wav(freqs : Array[float], note_dur : float, amp : float = 0.30) -> AudioStreamWAV:
	var samples_per_note : int = int(SAMPLE_RATE * note_dur)
	var total_samples : int = samples_per_note * freqs.size()
	var data : PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)
	var attack_s : float = SAMPLE_RATE * 0.006
	var release_s : float = SAMPLE_RATE * 0.008
	var idx : int = 0
	for f : float in freqs:
		for i : int in samples_per_note:
			var att : float = minf(1.0, float(i) / attack_s)
			var rel : float = minf(1.0, float(samples_per_note - 1 - i) / release_s)
			var dec : float = exp(-5.0 * float(i) / float(samples_per_note))
			var val : float = sin(TAU * f * float(i) / SAMPLE_RATE) * att * rel * dec * amp
			var s16 : int = clampi(int(val * 32767.0), -32767, 32767)
			data.encode_s16(idx * 2, s16)
			idx += 1
	var wav : AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.stereo = false
	wav.data = data
	return wav

func _bake_swoosh_wav() -> AudioStreamWAV:
	var total_samples : int = int(SAMPLE_RATE * 0.14)
	var data : PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)
	var lp : float = 0.0
	var phase : float = 0.0
	for i : int in total_samples:
		var t : float = float(i) / float(total_samples)
		var env : float = pow(sin(PI * t), 1.5)
		lp = lp + 0.08 * (randf_range(-1.0, 1.0) - lp)
		var freq : float = 140.0 + 120.0 * sin(PI * t)
		phase = fposmod(phase + freq / SAMPLE_RATE, 1.0)
		var val : float = (lp * 0.55 + sin(TAU * phase) * 0.45) * env * 0.28
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32767, 32767))
	var wav : AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.stereo = false
	wav.data = data
	return wav

func _bake_tick_wav() -> AudioStreamWAV:
	var total_samples : int = int(SAMPLE_RATE * 0.042)
	var data : PackedByteArray = PackedByteArray()
	data.resize(total_samples * 2)
	var attack_s : float = SAMPLE_RATE * 0.003
	var release_s : float = SAMPLE_RATE * 0.006
	for i : int in total_samples:
		var t : float = float(i) / float(total_samples)
		var att : float = minf(1.0, float(i) / attack_s)
		var rel : float = minf(1.0, float(total_samples - 1 - i) / release_s)
		var dec : float = exp(-6.5 * t)
		var tone : float = sin(TAU * 320.0 * float(i) / SAMPLE_RATE) * 0.70 + sin(TAU * 520.0 * float(i) / SAMPLE_RATE) * 0.30
		var val : float = tone * att * rel * dec * 0.78
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32767, 32767))
	var wav : AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.stereo = false
	wav.data = data
	return wav

func _play_sfx(wav : AudioStreamWAV, base_pitch : float = 1.0, pitch_jitter : float = 0.08, vol_db : float = -9.0) -> void:
	if not _sfx_enabled or wav == null or _sfx_pool.is_empty():
		return
	var p : AudioStreamPlayer = _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = wav
	p.pitch_scale = base_pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.volume_db = vol_db + randf_range(-1.5, 1.5)
	p.play()

func play_level_up() -> void:
	_play_sfx(_wav_level_up, 1.0, 0.0, -7.0)

func play_coin_buy() -> void:
	_play_sfx(_wav_buy, 1.0, 0.02, -8.0)

func play_hit_pitch(combo : int) -> void:
	var now : int = Time.get_ticks_msec()
	if now - _last_hit_ms < 40:
		return
	_last_hit_ms = now
	var pitch : float = 1.0 + minf(float(combo), 12.0) * 0.055
	_play_sfx(_wav_paddle, pitch, 0.04, -9.0)

func play_paddle_hit() -> void:
	var now : int = Time.get_ticks_msec()
	if now - _last_hit_ms < 40:
		return
	_last_hit_ms = now
	_play_sfx(_wav_paddle, 1.0, 0.08, -9.0)

func play_brick_hit() -> void:
	var now : int = Time.get_ticks_msec()
	if now - _last_brick_ms < 55:
		return
	_last_brick_ms = now
	_play_sfx(_wav_brick, 1.0, 0.09, -11.0)

func play_brick_break() -> void:
	var now : int = Time.get_ticks_msec()
	if now - _last_break_ms < 65:
		return
	_last_break_ms = now
	_play_sfx(_wav_break, 1.0, 0.06, -9.0)

func play_bonus() -> void:
	_play_sfx(_wav_bonus, 1.0, 0.04, -8.0)

func play_soft_deny() -> void:
	_play_sfx(_wav_deny, 1.0, 0.02, -9.0)
