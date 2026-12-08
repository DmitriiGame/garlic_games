extends ColorRect
## Помехи поверх интерфейса. Слой для титра, карточки, боя или аномалии.
## Шейдер — res://shaders/glitch.gdshader, копия экрана без своего вьюпорта.
## Узел не ловит мышь: mouse_filter = IGNORE.
##
## Доступность. ACCESSIBILITY_SCALE — код по умолчанию (1 — как задумано, 0 — тишина).
## Ключ access/glitch в user://settings.cfg (0…1) перекрывает масштаб.
## Game.reduce_motion («тихо» в бою) оставляет только слабое зерно: без вспышек и провалов.
## Ниже 0.5 провалы кадра не включаются.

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

var live: bool = false

var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _wait := 1.0
var _burst_left := 0.0
var _burst_len := 1.0
var _intensity := 0.0
var _line := 0.0
var _rgb := 0.0
var _grain_boost := 0.0
var _scan := 0.0
var _roll := 0.0
var _block := 0.0
var _dim := 0.0
var _seed := 1.0
var _scale := 1.0
var _dropout_kind := 0
var _dropout_frames := 0
var _dropout_pending := false
var _dropout_at := 0.0
var _frozen := false
var _hold := false
var _burst_t := 0.0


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
	_wait = _interval()
	_apply(0.0)
	visible = false
	set_process(false)


func set_live(on: bool) -> void:
	live = on
	if not on:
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
	if not _running() or not press_burst or _frozen or _calm():
		return
	_clear_layers()
	_block = 0.0
	_dim = 0.0
	_dropout_kind = 0
	_dropout_frames = 0
	_dropout_pending = false
	_seed = _rng.randf_range(1.0, 999.0)
	_scan = 0.35
	_grain_boost = 0.45
	if _rng.randf() < 0.55:
		_line = _rng.randf_range(0.4, 0.8)
	else:
		_rgb = _rng.randf_range(0.45, 0.85)
		_line = _rng.randf_range(0.1, 0.35)
	_intensity = _rng.randf_range(0.25, 0.45) * max_intensity
	var cap := maxf(burst_duration_max, 0.016)
	_burst_len = clampf(_rng.randf_range(0.06, 0.13), 0.016, cap)
	_burst_left = _burst_len
	_burst_t = 0.0


func burst() -> void:
	if not _running() or _frozen or _calm():
		return
	_begin_burst()


## Удерживает кадр для снимка: "idle", "lines" или "rgb". Таймер не идёт.
func debug_hold(profile: String) -> void:
	enabled = true
	_scale = 1.0
	_frozen = true
	_hold = true
	live = true
	visible = true
	set_process(false)
	_clear_layers()
	_block = 0.0
	_dim = 0.0
	_burst_t = 0.42
	_intensity = max_intensity
	match profile:
		"lines":
			_seed = 4.2
			_line = 1.0
			_scan = 0.55
			_grain_boost = 0.55
			_roll = 0.12
			_apply(1.0)
		"rgb":
			_seed = 11.7
			_rgb = 1.0
			_line = 0.08
			_roll = 0.85
			_scan = 0.4
			_grain_boost = 0.35
			_apply(1.0)
		_:
			_seed = 3.0
			_intensity = 0.0
			_apply(0.0)


func _process(delta: float) -> void:
	if not _running():
		visible = false
		set_process(false)
		return
	if _calm():
		if _burst_left > 0.0:
			_end_burst()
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
		_tick_dropout(done)
		_apply(env)
		if _burst_left <= 0.0:
			_end_burst()
			_apply(0.0)
			_wait = _interval()
		return
	_wait -= delta
	_apply(0.0)
	if _wait <= 0.0:
		_begin_burst()


func _begin_burst() -> void:
	_clear_layers()
	_block = 0.0
	_dim = 0.0
	_seed = _rng.randf_range(1.0, 999.0)
	_intensity = _rng.randf_range(0.35, 1.0) * max_intensity
	_burst_len = _duration()
	_burst_left = _burst_len
	_burst_t = 0.0
	var spatial := false
	if _rng.randf() < 0.72:
		_line = _rng.randf_range(0.45, 1.0)
		spatial = true
	if _rng.randf() < 0.48:
		_rgb = _rng.randf_range(0.4, 1.0)
		spatial = true
	if _rng.randf() < 0.78:
		_scan = _rng.randf_range(0.35, 1.0)
		_grain_boost = _rng.randf_range(0.35, 1.0)
	if _rng.randf() < 0.36:
		_roll = _rng.randf_range(0.45, 1.0)
		spatial = true
	if not spatial:
		match _rng.randi() % 3:
			0:
				_line = _rng.randf_range(0.7, 1.0)
			1:
				_rgb = _rng.randf_range(0.7, 1.0)
			_:
				_roll = _rng.randf_range(0.7, 1.0)
				_line = _rng.randf_range(0.2, 0.5)
	_dropout_kind = 0
	_dropout_frames = 0
	_dropout_pending = false
	if not _calm() and _scale >= 0.5 and _rng.randf() < 0.18:
		_dropout_kind = 1 if _rng.randf() < 0.5 else 2
		_dropout_pending = true
		_dropout_at = _rng.randf_range(0.08, 0.62)


func _tick_dropout(done: float) -> void:
	if _dropout_frames > 0:
		_dropout_frames -= 1
		if _dropout_frames == 0:
			_block = 0.0
			_dim = 0.0
			return
	if _dropout_pending and done >= _dropout_at:
		_dropout_pending = false
		_dropout_frames = _rng.randi_range(1, 2)
		if _dropout_kind == 1:
			_block = 1.0
		else:
			_dim = 1.0


func _end_burst() -> void:
	_burst_left = 0.0
	_burst_t = 0.0
	_clear_layers()
	_block = 0.0
	_dim = 0.0
	_dropout_kind = 0
	_dropout_frames = 0
	_dropout_pending = false


func _clear_layers() -> void:
	_line = 0.0
	_rgb = 0.0
	_grain_boost = 0.0
	_scan = 0.0
	_roll = 0.0
	_intensity = 0.0


func _apply(env: float) -> void:
	if _mat == null:
		return
	var gain := _scale * (0.35 if _calm() else 1.0)
	var kick := clampf(env, 0.0, 1.0) * _intensity * gain
	var grain := (idle_strength + _grain_boost * kick) * gain
	_mat.set_shader_parameter("line_amt", _line * kick)
	_mat.set_shader_parameter("rgb_amt", _rgb * kick)
	_mat.set_shader_parameter("grain_amt", grain)
	_mat.set_shader_parameter("scan_amt", _scan * kick)
	_mat.set_shader_parameter("roll_amt", _roll * kick)
	_mat.set_shader_parameter("block_amt", _block * gain)
	_mat.set_shader_parameter("dim_amt", _dim * gain)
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
