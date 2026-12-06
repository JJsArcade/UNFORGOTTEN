class_name SummonCircle
extends Node2D
## Abyssal SummonCircle ground hazard; telegraphs on frames 0-5 and erupts on peak frames 6-9.

const DEFAULT_FX_FRAMES: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Blood_FX.tres")

var _owner_body: Node2D = null
var _damage: int = 22
var _fx_frames: SpriteFrames = DEFAULT_FX_FRAMES
var _hitbox_activated: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: Hitbox = $Hitbox


func setup(p_owner: Node2D, p_damage: int = 22, p_fx_frames: SpriteFrames = null) -> void:
	_owner_body = p_owner
	_damage = p_damage
	if p_fx_frames != null:
		_fx_frames = p_fx_frames


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if hitbox != null:
		hitbox.owner_body = _owner_body
		hitbox.deactivate()
	if sprite != null:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _fx_frames != null:
			sprite.sprite_frames = _fx_frames
		sprite.frame_changed.connect(_on_frame_changed)
		sprite.animation_finished.connect(queue_free)
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"SummonCircle"):
			sprite.play(&"SummonCircle")
	var self_id: int = get_instance_id()
	get_tree().create_timer(1.5, true, false, true).timeout.connect(func():
		var obj := instance_from_id(self_id)
		if obj != null and is_instance_valid(obj):
			obj.queue_free()
	)


func _on_frame_changed() -> void:
	if sprite == null or hitbox == null:
		return
	var f: int = sprite.frame
	if f >= 6 and f <= 9:
		if not _hitbox_activated:
			_hitbox_activated = true
			hitbox.activate(
				_damage,
				Vector2(65.0, -240.0),
				Vector2(66.0, 50.0),
				Vector2(0.0, -25.0),
				0.0,
				false,
				"summon_circle"
			)
	elif hitbox.monitoring:
		hitbox.deactivate()
