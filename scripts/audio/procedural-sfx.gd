class_name ProceduralSfx
extends Node

## Lightweight AudioStreamGenerator SFX synthesizer; auto-disables safely in headless mode.

const MIX_RATE: float = 22050.0

var _is_headless: bool = false
var _muted: bool = false
var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	if _is_headless:
		return
	_player = AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = MIX_RATE
	stream.buffer_length = 0.45
	_player.stream = stream
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_muted(muted: bool) -> void:
	_muted = muted
	if _player != null:
		_player.volume_db = -80.0 if _muted else 0.0


func is_muted() -> bool:
	return _muted


func is_headless_safe() -> bool:
	return _is_headless


func play_slash_snap() -> void:
	_push_tone(620.0, 260.0, 0.09, 0.28, true)


func play_place_piece(is_second_or_uncut: bool = false) -> void:
	var p: float = 1.08 if is_second_or_uncut else 1.0
	_push_tone(185.0 * p, 92.0 * p, 0.075, 0.28, false)


static func compute_endless_clear_pitch(combo_streak: int) -> float:
	return minf(1.65, 1.0 + 0.06 * float(maxi(0, combo_streak - 1)))


func play_line_clear(combo_streak: int) -> void:
	var pitch_scale: float = minf(1.0 + float(maxi(0, combo_streak - 1)) * 0.12, 2.0)
	_push_tone(440.0 * pitch_scale, 760.0 * pitch_scale, 0.18, 0.26, false)


func play_endless_line_clear(combo_streak: int) -> void:
	var pitch_scale: float = compute_endless_clear_pitch(combo_streak)
	_push_tone(460.0 * pitch_scale, 820.0 * pitch_scale, 0.19, 0.28, false)


func play_combo_reset() -> void:
	_push_tone(220.0, 130.0, 0.18, 0.18, false)


func play_boss_hit() -> void:
	_push_tone(140.0, 52.0, 0.24, 0.36, true)


func play_bomb_blast() -> void:
	_push_tone(185.0, 48.0, 0.28, 0.40, true)


func play_bomb_explosion(chain_index: int = 0) -> void:
	var pitch: float = minf(1.45, 1.0 + 0.08 * float(maxi(0, chain_index)))
	_push_tone(175.0 * pitch, 42.0 * pitch, 0.30, 0.42, true)


func play_freeze_chime() -> void:
	_push_tone(920.0, 1280.0, 0.22, 0.22, false)


func play_victory() -> void:
	_push_tone(523.25, 1046.5, 0.32, 0.28, false)


func play_defeat() -> void:
	_push_tone(280.0, 95.0, 0.36, 0.30, false)


func _push_tone(start_hz: float, end_hz: float, duration_sec: float, gain: float, add_noise: bool) -> void:
	if _is_headless or _muted or _playback == null:
		return
	var total_frames: int = mini(int(MIX_RATE * duration_sec), _playback.get_frames_available())
	if total_frames <= 0:
		return
	var phase: float = 0.0
	var inv_total: float = 1.0 / float(maxi(1, total_frames))
	for i in range(total_frames):
		var t: float = float(i) * inv_total
		var freq: float = lerpf(start_hz, end_hz, t)
		phase += TAU * freq / MIX_RATE
		var env: float = minf(1.0, t * 18.0) * pow(1.0 - t, 1.35)
		var sample: float = sin(phase)
		if add_noise:
			sample = lerpf(sample, randf_range(-1.0, 1.0), 0.35 * (1.0 - t))
		var v: float = sample * env * gain
		_playback.push_frame(Vector2(v, v))
