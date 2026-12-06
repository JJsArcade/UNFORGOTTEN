class_name CombatFX
extends RefCounted
## Shared helper for one-shot pixel slash VFX (Nearest filtering + cleanup) and combat SFX playback.

const VFX_V1_PATH: String = "res://sword-slash-pixel-fx-v1/sheets/fx-slash.tres"
const VFX_EMBER_PATH: String = "res://sword-slash-pixel-fx-v2/sheets/fx-slash2-ember.tres"
const VFX_FROST_PATH: String = "res://sword-slash-pixel-fx-v2/sheets/fx-slash2-frost.tres"
const VFX_VIOLET_PATH: String = "res://sword-slash-pixel-fx-v2/sheets/fx-slash2-violet.tres"

const SFX_SWING_PATH: String = "res://sword-slash-pixel-fx-v1/sounds/fx-slash-swing.wav"
const SFX_FLICK_PATH: String = "res://sword-slash-pixel-fx-v2-sounds/sounds/fx-slash2-flick.wav"
const SFX_SWEEP_PATH: String = "res://sword-slash-pixel-fx-v2-sounds/sounds/fx-slash2-sweep.wav"
const SFX_THRUST_PATH: String = "res://sword-slash-pixel-fx-v2-sounds/sounds/fx-slash2-thrust.wav"
const SFX_CLEAVE_PATH: String = "res://sword-slash-pixel-fx-v2-sounds/sounds/fx-slash2-cleave.wav"


static func _load_frames(frames_path: String) -> SpriteFrames:
	if frames_path.is_empty() or not ResourceLoader.exists(frames_path):
		return null
	return ResourceLoader.load(frames_path) as SpriteFrames


static func _load_sfx(sfx_path: String) -> AudioStream:
	if sfx_path.is_empty() or not ResourceLoader.exists(sfx_path):
		return null
	return ResourceLoader.load(sfx_path) as AudioStream


static func play_node_slash(
	vfx_node: AnimatedSprite2D,
	frames_path: String,
	anim_name: StringName,
	local_pos: Vector2 = Vector2.ZERO,
	tint: Color = Color.WHITE,
	scale_vec: Vector2 = Vector2.ONE,
	rot_rad: float = 0.0
) -> bool:
	if vfx_node == null:
		return false
	var sf := _load_frames(frames_path)
	if sf == null or not sf.has_animation(anim_name):
		return false
	vfx_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx_node.sprite_frames = sf
	vfx_node.position = local_pos
	vfx_node.modulate = tint
	vfx_node.scale = scale_vec
	vfx_node.rotation = rot_rad
	vfx_node.visible = true
	vfx_node.frame = 0
	vfx_node.play(anim_name)
	return true


static func stop_node_slash(vfx_node: AnimatedSprite2D) -> void:
	if vfx_node == null:
		return
	vfx_node.stop()
	vfx_node.visible = false


static func spawn_one_shot_slash(
	parent: Node,
	world_pos: Vector2,
	frames_path: String,
	anim_name: StringName,
	flip_h: bool = false,
	tint: Color = Color.WHITE,
	scale_vec: Vector2 = Vector2.ONE,
	rot_rad: float = 0.0
) -> AnimatedSprite2D:
	if parent == null or not parent.is_inside_tree():
		return null
	var sf := _load_frames(frames_path)
	if sf == null or not sf.has_animation(anim_name):
		return null

	var vfx := AnimatedSprite2D.new()
	vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vfx.sprite_frames = sf
	vfx.global_position = world_pos
	vfx.flip_h = flip_h
	vfx.modulate = tint
	vfx.scale = scale_vec
	vfx.rotation = rot_rad
	vfx.z_index = 14
	parent.add_child(vfx)
	vfx.play(anim_name)
	vfx.animation_finished.connect(vfx.queue_free)
	# Safety fallback via instance_id so freed VFX never triggers a freed-object lambda warning
	var vfx_id: int = vfx.get_instance_id()
	parent.get_tree().create_timer(0.95, true, false, true).timeout.connect(func():
		var obj := instance_from_id(vfx_id)
		if obj != null and is_instance_valid(obj):
			obj.queue_free()
	)
	return vfx


static func play_sfx(
	sfx_player: AudioStreamPlayer,
	sound_path: String,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> void:
	if sfx_player == null or not sfx_player.is_inside_tree():
		return
	var stream := _load_sfx(sound_path)
	if stream == null:
		return
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.pitch_scale = pitch_scale
	sfx_player.play()
