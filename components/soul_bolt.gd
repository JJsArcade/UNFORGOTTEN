class_name SoulBolt
extends Node2D
## Necrotic SoulBolt projectile fired by Lich King Cast; spawns SoulBolt_Impact on hit or wall impact.

const DEFAULT_FX_FRAMES: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Blood_FX.tres")

@export var speed: float = 300.0
@export var lifetime: float = 2.4

var _velocity: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _owner_body: Node2D = null
var _damage: int = 16
var _fx_frames: SpriteFrames = DEFAULT_FX_FRAMES
var _impacted: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: Hitbox = $Hitbox
@onready var world_detector: Area2D = get_node_or_null("WorldDetector")


func setup(p_owner: Node2D, p_direction: Vector2, p_damage: int = 16, p_fx_frames: SpriteFrames = null) -> void:
	_owner_body = p_owner
	_damage = p_damage
	if p_fx_frames != null:
		_fx_frames = p_fx_frames
	var dir := p_direction.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	_velocity = dir * speed


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite != null:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _fx_frames != null:
			sprite.sprite_frames = _fx_frames
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"SoulBolt"):
			sprite.play(&"SoulBolt")
	if hitbox != null:
		hitbox.owner_body = _owner_body
		hitbox.hit_landed.connect(_on_hit_landed)
		hitbox.activate(
			_damage,
			Vector2(150.0, -80.0),
			Vector2(18.0, 14.0),
			Vector2.ZERO,
			0.0,
			false,
			"soul_bolt"
		)
	if world_detector != null:
		world_detector.body_entered.connect(_on_world_body_entered)


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_elapsed += delta
	global_position += _velocity * delta
	rotation = _velocity.angle()
	if _elapsed >= lifetime:
		queue_free()


func _on_hit_landed(_hurtbox: Hurtbox) -> void:
	_trigger_impact()


func _on_world_body_entered(_body: Node2D) -> void:
	_trigger_impact()


func _trigger_impact() -> void:
	if _impacted:
		return
	_impacted = true
	if hitbox != null:
		hitbox.deactivate()
	_spawn_impact_burst()
	queue_free()


func _spawn_impact_burst() -> void:
	var parent_node := get_parent()
	if parent_node == null or not parent_node.is_inside_tree() or _fx_frames == null:
		return
	if not _fx_frames.has_animation(&"SoulBolt_Impact"):
		return
	var burst := AnimatedSprite2D.new()
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.sprite_frames = _fx_frames
	burst.centered = false
	burst.offset = Vector2(-29.0, -29.0)
	burst.scale = Vector2(0.72, 0.72)
	burst.global_position = global_position
	burst.z_index = 14
	parent_node.add_child(burst)
	burst.play(&"SoulBolt_Impact")
	burst.animation_finished.connect(burst.queue_free)
	var burst_id: int = burst.get_instance_id()
	parent_node.get_tree().create_timer(0.8, true, false, true).timeout.connect(func():
		var obj := instance_from_id(burst_id)
		if obj != null and is_instance_valid(obj):
			obj.queue_free()
	)
