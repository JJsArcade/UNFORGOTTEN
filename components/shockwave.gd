extends Node2D
## Expanding ground shockwave hitbox spawned upon DownSlam impact.

@export var duration: float = 0.2
@export var active_time: float = 0.14
@export var max_width: float = 112.0

var _elapsed: float = 0.0
var _damage: int = 24
var _knockback: Vector2 = Vector2(220.0, -180.0)
var _is_critical: bool = false
var _owner_body: Node2D = null

@onready var hitbox: Hitbox = $Hitbox
@onready var left_wave: ColorRect = $LeftWave
@onready var right_wave: ColorRect = $RightWave


func setup(p_owner: Node2D, p_damage: int, p_knockback: Vector2, p_critical: bool = false) -> void:
	_owner_body = p_owner
	_damage = p_damage
	_knockback = p_knockback
	_is_critical = p_critical


func _ready() -> void:
	hitbox.owner_body = _owner_body
	hitbox.activate(
		_damage,
		_knockback,
		Vector2(max_width, 18.0),
		Vector2(0.0, -9.0),
		0.05 if _is_critical else 0.0,
		_is_critical,
		"shockwave"
	)
	var wave_color := Color(1.0, 0.85, 0.25, 0.95) if _is_critical else Color(0.45, 0.9, 1.0, 0.9)
	left_wave.color = wave_color
	right_wave.color = wave_color


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	var half_span: float = (max_width * 0.5) * ease(t, 0.35)

	left_wave.position = Vector2(-half_span, -8.0)
	left_wave.size = Vector2(maxf(6.0, half_span * 0.45), 8.0)

	right_wave.position = Vector2(half_span - maxf(6.0, half_span * 0.45), -8.0)
	right_wave.size = Vector2(maxf(6.0, half_span * 0.45), 8.0)

	var alpha := 1.0 - t
	left_wave.modulate.a = alpha
	right_wave.modulate.a = alpha

	if _elapsed >= active_time and hitbox.monitoring:
		hitbox.deactivate()
	if _elapsed >= duration:
		queue_free()
