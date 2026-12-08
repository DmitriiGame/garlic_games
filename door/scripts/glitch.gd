extends ColorRect
## Кинескоп поверх интерфейса. Слой для титра, карточки, боя или аномалии.
## Шейдер — res://shaders/glitch.gdshader, копия экрана без своего вьюпорта.
## Узел не ловит мышь: mouse_filter = IGNORE.
##
## Доступность. ACCESSIBILITY_SCALE — код по умолчанию (1 — как задумано, 0 — тишина).
## Ключ access/glitch в user://settings.cfg (0…1) перекрывает масштаб.
## Game.reduce_motion («тихо» в бою) оставляет только слабое зерно: без волны и вспышек.
## strength_mul — множитель панели отладки. «Тихо» и масштаб доступности его перекрывают.
## Ниже 0.5 короткий провал сигнала не включается.

signal overlay_settled

const SHADER := preload("res://shaders/glitch.gdshader")
const ACCESSIBILITY_SCALE := 1.0
const SETTINGS_PATH := "user://settings.cfg"

@export var enabled: bool = true
@export_range(0.0, 1.0, 0.01) var idle_strength: float = 0.22
@export var burst_interval_min: float = 1.5
@export var burst_interval_max: float = 7.0
@export var burst_duration_min: float = 0.06
@export var burst_duration_max: float = 0.40
@export_range(0.0, 1.0, 0.01) var max_intensity: float = 0.72
@export var press_burst: bool = true
@export_range(0.0, 1.0, 0.05) var accessibility_scale: float = ACCESSIBILITY_SCALE
@export_range(0.0, 1.0, 0.01) var barrel: float = 0.4
@export_range(0.0, 1.0, 0.01) var glow: float = 0.32

var live: bool = false
var strength_mul: float = 1.0

var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _wait := 1.0
var _burst_left := 0.0
var _burst_len := 1.0
var _intensity := 0.0
var _wave := 0.0
var _sync := 0.0
var _rgb := 0.0
var _ghost := 0.0
var _grain_boost := 0.0
var _scan := 0.0
var _roll := 0.0
var _slip := 0.0
var _flicker := 0.0
var _snow := 0.0
var _seed := 1.0
var _scale := 1.0
var _flash_kind := 0
var _flash_frames := 0
var _fade_left := 0.0
var _flash_pending := false
var _flash_at := 0.0
var _frozen := false
var _hold := false
var _burst_t := 0.0
var _roll_phase := 0.28
var _trans := false
var _trans_mul := 1.0
var _notify_settle := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	_rng.randomize()
	_scale = _resolved_scale()
	_seed = _rng.randf_range(1.0, 50.0)
	_roll_phase = _rng.randf()
	_wait = _interval()
	_apply(0.0)
	visible = false
	set_process(false)


func set_live(on: bool) -> void:
	live = on
	if not on:
		_trans = false
		_notify_settle = false
		_end_burst()
		_frozen = false
		_hold = false
		_apply(0.0)
		visible = false
		set_process(false)
		return
	if _frozen:
		visible = true
		set_process(false)
		return
	var run := _running()
	visible = run
	set_process(run)
	if run:
		_apply(0.0 if _burst_left <= 0.0 else 1.0)


func poke() -> void:
	if _trans or not _running() or not press_burst or _frozen or _calm():
		return
	_clear_layers()
	_seed = _rng.randf_range(1.0, 999.0)
	_scan = 0.3
	_grain_boost = 0.4
	_wave = _rng.randf_range(0.35, 0.7)
	if _rng.randf() < 0.5:
		_sync = _rng.randf_range(0.25, 0.6)
	else:
		_ghost = _rng.randf_range(0.3, 0.65)
		_rgb = _rng.randf_range(0.2, 0.5)
	_intensity = _rng.randf_range(0.25, 0.45) * max_intensity
	var cap := maxf(burst_duration_max, 0.016)
	_burst_len = clampf(_rng.randf_range(0.06, 0.13), 0.016, cap)
	_burst_left = _burst_len
	_burst_t = 0.0


func burst() -> void:
	if not _running() or _frozen or _calm():
		return
	_begin_burst()


func tune(idle_value: float, imin: float, imax: float, intensity: float, mul: float) -> void:
	idle_strength = clampf(idle_value, 0.0, 1.0)
	burst_interval_min = maxf(0.2, imin)
	burst_interval_max = maxf(burst_interval_min, imax)
	max_intensity = clampf(intensity, 0.0, 1.0)
	strength_mul = clampf(mul, 0.0, 4.0)
	if _burst_left <= 0.0 and not _frozen:
		_wait = minf(_wait, maxf(burst_interval_min, burst_interval_max))
		if live:
			_apply(0.0)


func in_transition() -> bool:
	return _trans and _burst_left > 0.0


## Смена карточки: сильный срыв синхронизации на время out+in. false — «тихо» или нулевой масштаб.
func play_transition(duration: float, mul: float) -> bool:
	if _calm() or _scale <= 0.001 or not enabled or duration < 0.02:
		return false
	_frozen = false
	_hold = false
	set_live(true)
	if not _running():
		return false
	_trans = true
	_trans_mul = clampf(mul, 0.0, 4.0)
	_notify_settle = true
	_clear_layers()
	_seed = _rng.randf_range(1.0, 999.0)
	_intensity = max_intensity
	_wave = 1.0
	_sync = 1.0
	_roll = 1.0
	_grain_boost = 1.0
	_scan = 0.65
	_snow = 1.0
	_rgb = 0.4
	_ghost = 0.3
	_slip = 0.35
	_burst_len = duration
	_burst_left = duration
	_burst_t = 0.0
	_flash_kind = 0
	_flash_frames = 0
	_fade_left = 0.0
	_flash_pending = false
	_flicker = 0.0
	visible = true
	set_process(true)
	_apply(1.0)
	return true


func preview() -> void:
	if _calm() or _scale <= 0.001 or not enabled or _frozen:
		return
	_trans = false
	_notify_settle = true
	set_live(true)
	burst()
	if _burst_left <= 0.0:
		_notify_settle = false
		overlay_settled.emit()


## Удерживает кадр для снимка: "idle", "wave", "roll" или "ghost". Таймер не идёт.
func debug_hold(profile: String) -> void:
	enabled = true
	_scale = 1.0
	_frozen = true
	_hold = true
	live = true
	visible = true
	set_process(false)
	_clear_layers()
	_burst_t = 0.4
	_intensity = max_intensity
	match profile:
		"wave", "lines":
			_seed = 2.25
			_wave = 1.0
			_sync = 0.9
			_scan = 0.45
			_grain_boost = 0.55
			_roll_phase = 0.72
			_apply(1.0)
		"roll":
			_seed = 5.5
			_roll = 1.0
			_slip = 0.85
			_wave = 0.28
			_scan = 0.4
			_grain_boost = 0.35
			_burst_t = 0.05
			_roll_phase = 0.62
			_apply(1.0)
		"ghost", "rgb":
			_seed = 8.4
			_ghost = 1.0
			_rgb = 0.7
			_wave = 0.22
			_scan = 0.35
			_grain_boost = 0.3
			_roll_phase = 0.84
			_apply(1.0)
		_:
			_seed = 3.0
			_intensity = 0.0
			_roll_phase = 0.22
			_apply(0.0)


func _process(delta: float) -> void:
	if not _running():
		visible = false
		set_process(false)
		return
	if not _calm():
		_roll_phase = fmod(_roll_phase + delta * 0.11, 1.0)
	if _calm():
		if _burst_left > 0.0 or _trans:
			_finish_burst()
		else:
			_apply(0.0)
		return
	if _burst_left > 0.0:
		_burst_left = maxf(0.0, _burst_left - delta)
		var done := 1.0 - clampf(_burst_left / maxf(_burst_len, 0.001), 0.0, 1.0)
		_burst_t = done
		var env := 1.0
		if done < 0.12:
			env = done / 0.12
		elif done > 0.75:
			env = clampf((1.0 - done) / 0.25, 0.0, 1.0)
		_tick_flash(done, delta)
		_apply(env)
		if _burst_left <= 0.0:
			_finish_burst()
		return
	_wait -= delta
	_apply(0.0)
	if _wait <= 0.0:
		_begin_burst()


func _begin_burst() -> void:
	_clear_layers()
	_seed = _rng.randf_range(1.0, 999.0)
	_intensity = _rng.randf_range(0.35, 1.0) * max_intensity
	_burst_len = _duration()
	_burst_left = _burst_len
	_burst_t = 0.0
	var spatial := false
	if _rng.randf() < 0.84:
		_wave = _rng.randf_range(0.45, 1.0)
		spatial = true
	if _rng.randf() < 0.46:
		_sync = _rng.randf_range(0.4, 1.0)
		spatial = true
	if _rng.randf() < 0.4:
		_rgb = _rng.randf_range(0.35, 0.9)
		spatial = true
	if _rng.randf() < 0.42:
		_ghost = _rng.randf_range(0.4, 1.0)
		spatial = true
	if _rng.randf() < 0.72:
		_scan = _rng.randf_range(0.3, 0.85)
		_grain_boost = _rng.randf_range(0.35, 1.0)
	if _rng.randf() < 0.36:
		_roll = _rng.randf_range(0.45, 1.0)
		if _rng.randf() < 0.45:
			_roll = -_roll
		spatial = true
	if _rng.randf() < 0.28:
		_slip = _rng.randf_range(0.45, 1.0)
		spatial = true
	if not spatial:
		_wave = _rng.randf_range(0.65, 1.0)
		if _rng.randf() < 0.5:
			_sync = _rng.randf_range(0.4, 0.8)
	_flash_kind = 0
	_flash_frames = 0
	_fade_left = 0.0
	_flash_pending = false
	_flicker = 0.0
	_snow = 0.0
	if not _calm() and _scale >= 0.5 and _rng.randf() < 0.16:
		_flash_kind = 1 + _rng.randi() % 3
		_flash_pending = true
		_flash_at = _rng.randf_range(0.08, 0.55)


func _tick_flash(done: float, delta: float) -> void:
	if _fade_left > 0.0:
		_fade_left = maxf(0.0, _fade_left - delta)
		_flicker = clampf(_fade_left / 0.09, 0.0, 1.0)
		if _fade_left <= 0.0:
			_flicker = 0.0
	elif _flash_frames > 0:
		_flash_frames -= 1
		if _flash_frames == 0:
			_flicker = 0.0
			_snow = 0.0
			return
	if not _flash_pending or done < _flash_at:
		return
	_flash_pending = false
	if _flash_kind == 1:
		_fade_left = 0.09
		_flicker = 1.0
	elif _flash_kind == 2:
		_flash_frames = _rng.randi_range(1, 2)
		_flicker = 1.0
	else:
		_flash_frames = _rng.randi_range(1, 2)
		_snow = 1.0


func _finish_burst() -> void:
	var notify := _notify_settle
	_end_burst()
	_trans = false
	_notify_settle = false
	_apply(0.0)
	_wait = _interval()
	if notify:
		overlay_settled.emit()


func _end_burst() -> void:
	_burst_left = 0.0
	_burst_t = 0.0
	_clear_layers()
	_flash_kind = 0
	_flash_frames = 0
	_fade_left = 0.0
	_flash_pending = false
	_flicker = 0.0
	_snow = 0.0


func _clear_layers() -> void:
	_wave = 0.0
	_sync = 0.0
	_rgb = 0.0
	_ghost = 0.0
	_grain_boost = 0.0
	_scan = 0.0
	_roll = 0.0
	_slip = 0.0
	_intensity = 0.0


func _slip_now() -> float:
	if _slip <= 0.0:
		return 0.0
	var decay := exp(-3.3 * _burst_t)
	return _slip * decay * cos(_burst_t * TAU * 1.15)


func _apply(env: float) -> void:
	if _mat == null:
		return
	var calm := _calm()
	var mul := _trans_mul if _trans else strength_mul
	var gain := _scale * (0.35 if calm else mul)
	var drive := _intensity * gain
	var kick := clampf(env, 0.0, 1.0) * drive
	var grain := idle_strength * gain + (0.0 if calm else _grain_boost * kick)
	var wave := 0.0 if calm else idle_strength * 0.55 * gain + _wave * kick
	var scan := idle_strength * 0.45 * gain + (0.0 if calm else _scan * kick)
	var roll := 0.0 if calm else idle_strength * 0.16 * gain + _roll * kick
	_mat.set_shader_parameter("wave_amt", wave)
	_mat.set_shader_parameter("sync_amt", 0.0 if calm else _sync * kick)
	_mat.set_shader_parameter("rgb_amt", 0.0 if calm else _rgb * kick)
	_mat.set_shader_parameter("ghost_amt", 0.0 if calm else _ghost * kick)
	_mat.set_shader_parameter("grain_amt", grain)
	_mat.set_shader_parameter("scan_amt", scan)
	_mat.set_shader_parameter("roll_amt", roll)
	_mat.set_shader_parameter("roll_phase", _roll_phase)
	_mat.set_shader_parameter("hold_amt", 0.0 if calm else _slip_now() * drive)
	_mat.set_shader_parameter("flicker_amt", 0.0 if calm else _flicker * gain)
	_mat.set_shader_parameter("snow_amt", 0.0 if calm else _snow * gain)
	_mat.set_shader_parameter("barrel_amt", barrel * gain)
	_mat.set_shader_parameter("bloom_amt", glow * gain)
	_mat.set_shader_parameter("burst_seed", _seed)
	_mat.set_shader_parameter("burst_t", _burst_t)


func _running() -> bool:
	return enabled and live and _scale > 0.001 and is_inside_tree()


func _calm() -> bool:
	return not _hold and Game.reduce_motion


func _interval() -> float:
	var lo := minf(burst_interval_min, burst_interval_max)
	var hi := maxf(lo, burst_interval_max)
	lo = maxf(0.2, lo)
	hi = maxf(lo, hi)
	return _rng.randf_range(lo, hi)


func _duration() -> float:
	var lo := minf(burst_duration_min, burst_duration_max)
	var hi := maxf(lo, burst_duration_max)
	lo = maxf(0.016, lo)
	hi = maxf(lo, hi)
	return _rng.randf_range(lo, hi)


func _resolved_scale() -> float:
	var scale := clampf(accessibility_scale, 0.0, 1.0)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return scale
	if not cfg.has_section_key("access", "glitch"):
		return scale
	return clampf(float(cfg.get_value("access", "glitch")), 0.0, 1.0)
