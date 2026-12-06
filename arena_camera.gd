class_name ArenaCamera2D
extends Camera2D
## Smooth-framing arena Camera2D with directional look-ahead and trauma-based shake.

@export var target_path: NodePath
@export var secondary_target_path: NodePath
@export var arena_center: Vector2 = Vector2(384.0, 224.0)
@export var arena_center_bias: float = 0.14
@export var look_ahead_x: float = 36.0
@export var vertical_offset: float = -24.0
@export var follow_speed: float = 9.0
@export var look_ahead_speed: float = 6.0

var _target: Node2D = null
var _secondary_target: Node2D = null
var _current_look_ahead: float = 0.0
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("camera")
	_rng.randomize()
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if not secondary_target_path.is_empty():
		_secondary_target = get_node_or_null(secondary_target_path) as Node2D
	if _target != null:
		global_position = _compute_desired_position()


func set_target(p_target: Node2D) -> void:
	_target = p_target
	if _target != null:
		global_position = _compute_desired_position()


func set_secondary_target(p_target: Node2D) -> void:
	_secondary_target = p_target


func shake(intensity: float, duration: float) -> void:
	if intensity <= 0.0 or duration <= 0.0:
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_timer = maxf(_shake_timer, duration)


func _process(delta: float) -> void:
	if _target != null:
		var facing: float = 1.0
		if "facing" in _target:
			facing = float(_target.get("facing"))
		_current_look_ahead = lerpf(_current_look_ahead, facing * look_ahead_x, 1.0 - exp(-look_ahead_speed * delta))
		var desired := _compute_desired_position()
		global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))

	if _shake_timer > 0.0:
		_shake_timer = maxf(_shake_timer - delta, 0.0)
		var decay: float = _shake_timer / maxf(_shake_duration, 0.001)
		var current_amp: float = _shake_intensity * decay
		offset = Vector2(
			_rng.randf_range(-current_amp, current_amp),
			_rng.randf_range(-current_amp, current_amp)
		)
		if _shake_timer <= 0.0:
			_shake_intensity = 0.0
			_shake_duration = 0.0
			offset = Vector2.ZERO


func _compute_desired_position() -> Vector2:
	if _target == null:
		return arena_center
	var target_focus := _target.global_position + Vector2(_current_look_ahead, vertical_offset)
	if _secondary_target != null and is_instance_valid(_secondary_target):
		var boss_alive := true
		if _secondary_target.has_method("is_dead") and _secondary_target.is_dead():
			boss_alive = false
		elif _secondary_target.has_method("get_state_name") and _secondary_target.get_state_name() == "Dead":
			boss_alive = false
		if boss_alive:
			var midpoint := _target.global_position.lerp(_secondary_target.global_position, 0.25)
			target_focus = midpoint + Vector2(_current_look_ahead * 0.5, vertical_offset)
	return target_focus.lerp(arena_center, arena_center_bias)
