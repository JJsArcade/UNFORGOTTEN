class_name Hurtbox
extends Area2D
## Modular hurtbox Area2D that receives hits from Hitbox components unless invincible.

signal hit_received(hitbox: Hitbox)

@export var invincible: bool = false

var owner_body: Node2D = null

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
	monitoring = false
	monitorable = not invincible
	if collision_shape != null:
		collision_shape.disabled = invincible


func set_invincible(value: bool) -> void:
	invincible = value
	set_deferred("monitorable", not value)
	if collision_shape != null:
		collision_shape.set_deferred("disabled", value)


func receive_hit(hitbox: Hitbox) -> bool:
	if invincible:
		return false
	hit_received.emit(hitbox)
	return true
