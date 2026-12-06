extends Node2D
## Dark-energy projectile fired by NightBorneBoss when countering airborne players.

@export var speed: float = 240.0
@export var lifetime: float = 2.0

var _velocity: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _owner_body: Node2D = null
var _damage: int = 16

@onready var hitbox: Hitbox = $Hitbox


func setup(p_owner: Node2D, p_direction: Vector2, p_damage: int = 16) -> void:
	_owner_body = p_owner
	_damage = p_damage
	var dir := p_direction.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	_velocity = dir * speed


func _ready() -> void:
	if hitbox != null:
		hitbox.owner_body = _owner_body
		hitbox.hit_landed.connect(_on_hit_landed)
		hitbox.activate(
			_damage,
			Vector2(140.0, -80.0),
			Vector2(14.0, 14.0),
			Vector2.ZERO,
			0.0,
			false,
			"dark_projectile"
		)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	global_position += _velocity * delta
	rotation = _velocity.angle()
	if _elapsed >= lifetime:
		queue_free()


func _on_hit_landed(_hurtbox: Hurtbox) -> void:
	queue_free()
