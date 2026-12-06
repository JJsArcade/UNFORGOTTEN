class_name Hitbox
extends Area2D
## Modular melee/hazard hitbox Area2D that delivers damage and knockback once per activation.

signal hit_landed(hurtbox: Hurtbox)

@export var damage: int = 10
@export var knockback: Vector2 = Vector2(120.0, -40.0)
@export var hitstop_duration: float = 0.0
@export var is_critical: bool = false
@export var attack_type: String = "attack"

var owner_body: Node2D = null
var _already_hit: Array[Hurtbox] = []

@onready var collision_shape: CollisionShape2D = _find_collision_shape()


func _find_collision_shape() -> CollisionShape2D:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		return shape_node
	for child in get_children():
		if child is CollisionShape2D:
			return child as CollisionShape2D
	return null


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	deactivate()


func activate(
	p_damage: int,
	p_knockback: Vector2,
	p_size: Vector2 = Vector2.ZERO,
	p_offset: Vector2 = Vector2.ZERO,
	p_hitstop: float = 0.0,
	p_critical: bool = false,
	p_attack_type: String = ""
) -> void:
	_already_hit.clear()
	damage = p_damage
	knockback = p_knockback
	hitstop_duration = p_hitstop
	is_critical = p_critical
	if not p_attack_type.is_empty():
		attack_type = p_attack_type

	if collision_shape != null:
		if p_size != Vector2.ZERO and collision_shape.shape is RectangleShape2D:
			(collision_shape.shape as RectangleShape2D).size = p_size
		collision_shape.position = p_offset
		collision_shape.set_deferred("disabled", false)

	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


func deactivate() -> void:
	_already_hit.clear()
	is_critical = false
	hitstop_duration = 0.0
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)


func get_directional_knockback(target: Node2D) -> Vector2:
	if owner_body == null or target == null:
		return knockback
	var dir_x: float = signf(target.global_position.x - owner_body.global_position.x)
	if is_zero_approx(dir_x):
		dir_x = signf(owner_body.scale.x)
		if is_zero_approx(dir_x):
			dir_x = 1.0
	return Vector2(absf(knockback.x) * dir_x, knockback.y)


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return
	var hurtbox := area as Hurtbox
	if owner_body != null and hurtbox.owner_body == owner_body:
		return
	if hurtbox in _already_hit:
		return
	if hurtbox.receive_hit(self):
		_already_hit.append(hurtbox)
		hit_landed.emit(hurtbox)
