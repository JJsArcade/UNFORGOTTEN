class_name NightBorneBoss
extends CharacterBody2D
## Adaptive 1v1 AW - Lich King boss (Blood -> Soul Phase 2) with BossMemory learning,
## TeleportOut/In dodges, StaffSweep, SoulBolt Cast, and SummonCircle ground hazards.

signal health_changed(current_hp: int, max_hp: int)
signal state_changed(new_state: String)
signal adaptation_triggered(adaptation_key: String)
signal evaded_move(move_name: String)
signal baited(evaded_move: String, cancel_into: String)
signal bait_punished(damage: int)
signal memory_shatter_applied(suppressed_kind: String, suppressed_key: String)
signal phase_shift_triggered(adapted_move: String)
signal attack_parried
signal died

enum State {
	IDLE,
	CHASE,
	DASH_LUNGE,
	TELEGRAPH,
	ATTACK,
	TAUNT,
	EVADE,
	COUNTER_STRIKE,
	STUNNED,
	HURT,
	DEAD,
}

enum AttackKind {
	NONE,
	NORMAL_SLASH,
	DASH_SLASH,
	TURN_AROUND_SLASH,
	COUNTER_SLASH,
	AIR_LUNGE,
	AIR_PROJECTILE,
	FEINT_DELAYED_HEAVY,
	CAST_BOLT,
	SUMMON_CIRCLE,
}

const STATE_NAMES: Dictionary = {
	State.IDLE: "Idle",
	State.CHASE: "Float",
	State.DASH_LUNGE: "DashLunge",
	State.TELEGRAPH: "Telegraph",
	State.ATTACK: "Attack",
	State.TAUNT: "Taunt",
	State.EVADE: "TeleportOut",
	State.COUNTER_STRIKE: "CounterStrike",
	State.STUNNED: "Stunned",
	State.HURT: "Hurt",
	State.DEAD: "Death",
}

const LICH_BLOOD_FRAMES: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Blood.tres")
const LICH_SOUL_FRAMES: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Soul.tres")
const LICH_BLOOD_FX: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Blood_FX.tres")
const LICH_SOUL_FX: SpriteFrames = preload("res://assets/AW_Lich_King_v1.0/Godot/Lich_Soul_FX.tres")

const SOUL_BOLT_SCENE: PackedScene = preload("res://components/soul_bolt.tscn")
const SUMMON_CIRCLE_SCENE: PackedScene = preload("res://components/summon_circle.tscn")
const FLOATING_NUMBER_SCENE: PackedScene = preload("res://components/floating_number.tscn")

const SPRITE_SCALE: float = 0.62
const GRAVITY: float = 1180.0
const MAX_FALL_SPEED: float = 560.0
const CHASE_SPEED: float = 105.0
const DASH_LUNGE_SPEED: float = 275.0
const JUMP_VELOCITY: float = -415.0
const JUMP_COOLDOWN: float = 1.1
const JUMP_CHASE_MIN_HEIGHT: float = 34.0
const DROP_THROUGH_TIME: float = 0.22
const ONE_WAY_LAYER_BIT: int = 2
const AGGRO_RANGE: float = 460.0
const ATTACK_RANGE: float = 64.0
const DASH_LUNGE_MIN_RANGE: float = 94.0
const DASH_LUNGE_MAX_RANGE: float = 215.0
const CAST_MIN_RANGE: float = 148.0
const CAST_MAX_RANGE: float = 380.0

const TELEGRAPH_NORMAL_DURATION: float = 0.22
const TELEGRAPH_FAST_DURATION: float = 0.13
const TELEGRAPH_FEINT_DURATION: float = 0.42
const DASH_LUNGE_MAX_DURATION: float = 0.36
const ATTACK_COOLDOWN: float = 0.78
const DASH_COOLDOWN: float = 2.1
const CAST_COOLDOWN: float = 2.2
const SUMMON_COOLDOWN: float = 3.0
const ROLL_PUNISH_DELAY: float = 0.3
const ROLL_PUNISH_COOLDOWN: float = 1.4
const AIR_PUNISH_COOLDOWN: float = 1.7
const STUNNED_DURATION: float = 0.85
const SHATTER_STUNNED_DURATION: float = 1.15
const HURT_DURATION: float = 0.28
const TAUNT_MIN_ACTIVE_DURATION: float = 0.75
const COMBO_CHAIN_WINDOW: float = 1.2
const COMBO_COUNTER_ARM_DURATION: float = 1.6
const EVADE_TIMEOUT: float = 0.58
const DODGE_COOLDOWN: float = 1.6
const COUNTER_TELEPORT_IN_TIMEOUT: float = 0.45
const COUNTER_STRIKE_DURATION: float = 1.25
const BAITED_RECOVERY_EXTENSION: float = 0.3
const BAITED_WINDOW_DURATION: float = 0.9

# Scaled offsets & hitboxes from Data/lich.json (pivot [96, 164] @ SPRITE_SCALE 0.62)
const BOLT_SPAWN_REL_PIVOT: Vector2 = Vector2(92.0 * SPRITE_SCALE, -89.0 * SPRITE_SCALE)
const SWEEP_HITBOX_SIZE: Vector2 = Vector2(56.0, 52.0)
const SWEEP_HITBOX_OFFSET: Vector2 = Vector2(40.0, -32.0)

@export var max_health: int = 180
@export var target_path: NodePath
@export_range(0.0, 1.0) var dodge_miss_chance: float = 0.25

var health: int = 180
var facing: int = -1
var current_state: State = State.IDLE
var active_adaptations: Array[String] = []
var is_baited: bool = false
var phase_shifted: bool = false
var phase_adapted_move: String = ""
var _round_dodged_moves: Array[String] = []
var _is_soul_phase: bool = false
var _active_fx_frames: SpriteFrames = LICH_BLOOD_FX

# Adaptation capability flags loaded from BossMemory
var adapt_roll_behind: bool = false
var adapt_combo_finisher: bool = false
var adapt_air_slam: bool = false
var adapt_parry: bool = false

var _target: Node2D = null
var _state_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _cast_cooldown_timer: float = 0.0
var _summon_cooldown_timer: float = 0.0
var _air_punish_cooldown_timer: float = 0.0
var _roll_punish_cooldown_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _jump_cooldown_timer: float = 0.0
var _drop_through_timer: float = 0.0

var _pending_attack: AttackKind = AttackKind.NONE
var _active_attack: AttackKind = AttackKind.NONE
var _telegraph_duration: float = TELEGRAPH_NORMAL_DURATION
var _attack_hitbox_fired: bool = false
var _projectile_fired: bool = false
var _summon_fired: bool = false
var _use_feint_next: bool = false
var _evaded_move: String = ""
var _predicted_followup: String = ""
var _counter_phase: int = 0 # 0 = TeleportIn, 1 = Counter attack (StaffSweep or Summon)
var _counter_use_summon: bool = false
var _evade_repositioned: bool = false
var _baited_timer: float = 0.0
var _active_stun_duration: float = STUNNED_DURATION

# Roll-behind reaction tracking
var _tracking_player_roll: bool = false
var _player_roll_start_side: float = 0.0
var _roll_crossed_waiting: bool = false
var _roll_wait_timer: float = 0.0

# Combo-finisher counter armor tracking
var _combo_chain_step: int = 0
var _combo_chain_timer: float = 0.0
var _combo_counter_armed: bool = false
var _combo_counter_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _phase_flash_timer: float = 0.0
var _shatter_pending: bool = false
var _shatter_suppressed_kind: String = "none"
var _shatter_suppressed_key: String = ""
var _speed_multiplier: float = 1.0
var _death_finalized: bool = false

@onready var visuals: Node2D = $Visuals
@onready var shadow_sprite: AnimatedSprite2D = get_node_or_null("Visuals/ShadowSprite")
@onready var animated_sprite: AnimatedSprite2D = $Visuals/AnimatedSprite2D
@onready var slash_vfx: AnimatedSprite2D = get_node_or_null("Visuals/SlashVFX")
@onready var hitbox: Hitbox = $Visuals/Hitbox
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hp_bar: ProgressBar = $HealthBar
@onready var state_label: Label = $StateLabel
@onready var telegraph_label: Label = get_node_or_null("TelegraphLabel")
@onready var combat_sfx: AudioStreamPlayer = get_node_or_null("CombatSFXPlayer")


func _ready() -> void:
	add_to_group("boss")
	health = max_health
	phase_shifted = false
	phase_adapted_move = ""
	_phase_flash_timer = 0.0
	_death_finalized = false
	_round_dodged_moves.clear()
	_apply_palette(false)

	hitbox.owner_body = self
	hurtbox.owner_body = self
	hurtbox.hit_received.connect(_on_hurtbox_hit_received)

	if animated_sprite != null:
		animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not animated_sprite.frame_changed.is_connected(_on_body_frame_changed):
			animated_sprite.frame_changed.connect(_on_body_frame_changed)
	if shadow_sprite != null:
		shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if slash_vfx != null:
		slash_vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slash_vfx.visible = false
		if not slash_vfx.animation_finished.is_connected(_on_slash_vfx_finished):
			slash_vfx.animation_finished.connect(_on_slash_vfx_finished)

	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target == null and get_parent() != null:
		_target = get_parent().get_node_or_null("Player") as Node2D

	refresh_adaptations()
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		if bm.has_signal("move_recorded"):
			bm.move_recorded.connect(_on_player_move_initiated)
		if bm.has_signal("memory_shattered"):
			bm.memory_shattered.connect(_on_memory_shattered)
		if bm.has_signal("mutation_selected"):
			bm.mutation_selected.connect(func(_id: String): refresh_adaptations())
		if bm.has_signal("memory_reset"):
			bm.memory_reset.connect(_on_boss_memory_reset)
	if _target != null and _target.has_signal("attack_feinted"):
		_target.attack_feinted.connect(_on_player_attack_feinted)

	_face_target(true)
	if visuals != null:
		visuals.scale.x = float(facing)
	_play_body_anim(&"Idle", 1.0)
	_update_ui()
	health_changed.emit(health, max_health)


func _exit_tree() -> void:
	if combat_sfx != null:
		combat_sfx.stop()
		combat_sfx.stream = null


func _apply_palette(soul_phase: bool) -> void:
	_is_soul_phase = soul_phase
	_active_fx_frames = LICH_SOUL_FX if soul_phase else LICH_BLOOD_FX
	if animated_sprite != null:
		var prev_anim: StringName = animated_sprite.animation
		var prev_frame: int = animated_sprite.frame
		var was_playing: bool = animated_sprite.is_playing()
		animated_sprite.sprite_frames = LICH_SOUL_FRAMES if soul_phase else LICH_BLOOD_FRAMES
		if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(prev_anim):
			if was_playing:
				animated_sprite.play(prev_anim)
			animated_sprite.frame = mini(prev_frame, animated_sprite.sprite_frames.get_frame_count(prev_anim) - 1)


func _play_body_anim(anim_name: StringName, speed_mult: float = 1.0) -> void:
	if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(anim_name):
		animated_sprite.speed_scale = speed_mult
		animated_sprite.play(anim_name)
	if shadow_sprite != null and shadow_sprite.sprite_frames != null and shadow_sprite.sprite_frames.has_animation(anim_name):
		shadow_sprite.speed_scale = speed_mult
		shadow_sprite.play(anim_name)
		if animated_sprite != null:
			shadow_sprite.frame = animated_sprite.frame


func _on_body_frame_changed() -> void:
	if shadow_sprite != null and animated_sprite != null:
		if shadow_sprite.sprite_frames != null and shadow_sprite.sprite_frames.has_animation(animated_sprite.animation):
			var max_f: int = shadow_sprite.sprite_frames.get_frame_count(animated_sprite.animation)
			shadow_sprite.frame = mini(animated_sprite.frame, maxi(max_f - 1, 0))


func refresh_adaptations() -> void:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		_speed_multiplier = 1.15 if bm.has_mutation("forgotten_technique") else 1.0
		var list_val: Variant = bm.get_effective_adaptations() if bm.has_method("get_effective_adaptations") else bm.get("active_adaptations")
		if list_val is Array:
			load_adaptations_from_list(list_val)
			return
	_speed_multiplier = 1.0
	load_adaptations_from_list([])


func _on_boss_memory_reset() -> void:
	phase_shifted = false
	phase_adapted_move = ""
	_phase_flash_timer = 0.0
	_round_dodged_moves.clear()
	_apply_palette(false)
	refresh_adaptations()
	_update_ui()


func _check_phase_shift() -> void:
	if phase_shifted or current_state == State.DEAD or health <= 0:
		return
	if float(health) >= float(max_health) * 0.5:
		return

	phase_shifted = true
	var top_move: String = ""
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		if bm.has_method("get_most_used_round_move"):
			top_move = str(bm.get_most_used_round_move(true))
		if not top_move.is_empty():
			if bm.has_method("add_temp_dodged_move"):
				bm.add_temp_dodged_move(top_move)
			if not (top_move in _round_dodged_moves):
				_round_dodged_moves.append(top_move)

	phase_adapted_move = top_move
	_dodge_cooldown_timer = 0.0
	_phase_flash_timer = 0.35
	_apply_palette(true)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH, -1.0, 0.85)
	_spawn_floating_text("ADAPTING!", Color(0.45, 0.95, 1.0, 1.0), 12)
	_shake_camera(4.5, 0.14)
	_update_ui()
	phase_shift_triggered.emit(top_move)


func load_adaptations_from_list(adaptations: Array) -> void:
	active_adaptations.clear()
	for item in adaptations:
		var k := str(item)
		if not k.is_empty() and not (k in active_adaptations):
			active_adaptations.append(k)

	adapt_roll_behind = ("anti_roll_behind" in active_adaptations) or ("roll_behind" in active_adaptations)
	adapt_combo_finisher = ("anti_combo_finisher" in active_adaptations) or ("combo_finisher" in active_adaptations)
	adapt_air_slam = ("anti_air_slam" in active_adaptations) or ("air_slam" in active_adaptations)
	adapt_parry = ("anti_parry" in active_adaptations) or ("parry_success" in active_adaptations)


func get_active_adaptations_summary() -> Array[String]:
	return active_adaptations.duplicate()


func set_target(p_target: Node2D) -> void:
	if _target != null and _target.has_signal("attack_feinted") and _target.attack_feinted.is_connected(_on_player_attack_feinted):
		_target.attack_feinted.disconnect(_on_player_attack_feinted)
	_target = p_target
	if _target != null and _target.has_signal("attack_feinted") and not _target.attack_feinted.is_connected(_on_player_attack_feinted):
		_target.attack_feinted.connect(_on_player_attack_feinted)


func get_state_name() -> String:
	return STATE_NAMES.get(current_state, "Unknown")


func is_dead() -> bool:
	return current_state == State.DEAD


func on_parried() -> void:
	if current_state == State.DEAD:
		return
	hitbox.deactivate()
	CombatFX.stop_node_slash(slash_vfx)
	is_baited = false
	_baited_timer = 0.0
	_combo_counter_armed = false
	_roll_crossed_waiting = false
	_attack_cooldown_timer = ATTACK_COOLDOWN * 1.25
	_active_stun_duration = STUNNED_DURATION
	_spawn_floating_text("STUN!", Color(1.0, 0.85, 0.3, 1.0), 12)
	attack_parried.emit()
	_enter_state(State.STUNNED)


func _on_memory_shattered() -> void:
	if current_state == State.DEAD:
		return
	var suppressed_kind := "none"
	var suppressed_key := ""
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null and bm.has_method("suppress_one_learned_counter"):
		var info: Dictionary = bm.suppress_one_learned_counter()
		suppressed_kind = str(info.get("kind", "none"))
		suppressed_key = str(info.get("key", ""))

	refresh_adaptations()
	_shatter_suppressed_kind = suppressed_kind
	_shatter_suppressed_key = suppressed_key
	_shatter_pending = true

	if not _in_hit_handler:
		_apply_memory_shatter_stun()


func _apply_memory_shatter_stun() -> void:
	_shatter_pending = false
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.trigger_hitstop(0.08, 0.05)

	hitbox.deactivate()
	CombatFX.stop_node_slash(slash_vfx)
	is_baited = false
	_baited_timer = 0.0
	_combo_counter_armed = false
	_roll_crossed_waiting = false
	_hit_flash_timer = 0.14
	_active_stun_duration = SHATTER_STUNNED_DURATION
	_attack_cooldown_timer = ATTACK_COOLDOWN
	_shake_camera(8.5, 0.22)
	CombatFX.spawn_one_shot_slash(
		get_parent(),
		global_position + Vector2(0.0, -34.0),
		CombatFX.VFX_FROST_PATH,
		&"slash-cross",
		false,
		Color(0.55, 0.95, 1.0, 1.0),
		Vector2(1.3, 1.3)
	)
	CombatFX.spawn_one_shot_slash(
		get_parent(),
		global_position + Vector2(0.0, -34.0),
		CombatFX.VFX_V1_PATH,
		&"hit",
		false,
		Color(0.4, 0.95, 1.0, 1.0),
		Vector2(1.4, 1.4)
	)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH, 0.0, 1.15)
	_spawn_floating_text("SHATTER!", Color(0.35, 0.95, 1.0, 1.0), 14)
	memory_shatter_applied.emit(_shatter_suppressed_kind, _shatter_suppressed_key)
	_enter_state(State.STUNNED)


func _physics_process(delta: float) -> void:
	_tick_cooldowns(delta)
	_track_player_roll_cross(delta)
	if current_state != State.DEAD:
		_face_target()

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	match current_state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.DASH_LUNGE:
			_process_dash_lunge(delta)
		State.TELEGRAPH:
			_process_telegraph(delta)
		State.ATTACK:
			_process_attack(delta)
		State.TAUNT:
			_process_taunt(delta)
		State.EVADE:
			_process_evade(delta)
		State.COUNTER_STRIKE:
			_process_counter_strike(delta)
		State.STUNNED:
			velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
			if _state_timer >= _active_stun_duration:
				_active_stun_duration = STUNNED_DURATION
				_enter_state(State.CHASE if _can_see_target() else State.IDLE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 650.0 * delta)
			if _state_timer >= HURT_DURATION:
				_enter_state(State.CHASE if _can_see_target() else State.IDLE)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)

	move_and_slide()
	_update_ui()


func _tick_cooldowns(delta: float) -> void:
	_state_timer += delta
	_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)
	_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
	_cast_cooldown_timer = maxf(_cast_cooldown_timer - delta, 0.0)
	_summon_cooldown_timer = maxf(_summon_cooldown_timer - delta, 0.0)
	_air_punish_cooldown_timer = maxf(_air_punish_cooldown_timer - delta, 0.0)
	_roll_punish_cooldown_timer = maxf(_roll_punish_cooldown_timer - delta, 0.0)
	_dodge_cooldown_timer = maxf(_dodge_cooldown_timer - delta, 0.0)
	_jump_cooldown_timer = maxf(_jump_cooldown_timer - delta, 0.0)
	if _drop_through_timer > 0.0:
		_drop_through_timer = maxf(_drop_through_timer - delta, 0.0)
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(ONE_WAY_LAYER_BIT, true)
	_hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
	_phase_flash_timer = maxf(_phase_flash_timer - delta, 0.0)
	if _baited_timer > 0.0:
		_baited_timer = maxf(_baited_timer - delta, 0.0)
		if _baited_timer <= 0.0:
			is_baited = false

	if _combo_chain_timer > 0.0:
		_combo_chain_timer = maxf(_combo_chain_timer - delta, 0.0)
		if _combo_chain_timer <= 0.0:
			_combo_chain_step = 0

	if _combo_counter_armed:
		_combo_counter_timer = maxf(_combo_counter_timer - delta, 0.0)
		if _combo_counter_timer <= 0.0:
			_combo_counter_armed = false


func _track_player_roll_cross(delta: float) -> void:
	if not adapt_roll_behind or current_state == State.DEAD or _target == null or not is_instance_valid(_target):
		_tracking_player_roll = false
		_roll_crossed_waiting = false
		return

	var player_state_name: String = _target.get_state_name() if _target.has_method("get_state_name") else ""
	var dx: float = _target.global_position.x - global_position.x
	var side: float = signf(dx)

	if player_state_name == "Roll":
		if not _tracking_player_roll:
			_tracking_player_roll = true
			_player_roll_start_side = side if not is_zero_approx(side) else float(facing)
		elif not is_zero_approx(side) and side == -_player_roll_start_side and _roll_punish_cooldown_timer <= 0.0:
			_roll_crossed_waiting = true
			_roll_wait_timer = ROLL_PUNISH_DELAY
	else:
		if _tracking_player_roll and not is_zero_approx(side) and side == -_player_roll_start_side and _roll_punish_cooldown_timer <= 0.0:
			_roll_crossed_waiting = true
			_roll_wait_timer = ROLL_PUNISH_DELAY
		_tracking_player_roll = false

	if _roll_crossed_waiting:
		_roll_wait_timer = maxf(_roll_wait_timer - delta, 0.0)


func _get_tracking_target() -> Node2D:
	if is_inside_tree():
		var decoy := get_tree().get_first_node_in_group("shadow_decoy") as Node2D
		if decoy != null and is_instance_valid(decoy) and global_position.distance_to(decoy.global_position) <= AGGRO_RANGE:
			return decoy
	return _target


func _can_see_target() -> bool:
	var tracked := _get_tracking_target()
	if tracked == null or not is_instance_valid(tracked):
		return false
	if tracked.has_method("get_state_name") and tracked.get_state_name() == "Dead":
		return false
	return global_position.distance_to(tracked.global_position) <= AGGRO_RANGE


func _is_target_airborne_or_slamming() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	var state_name: String = _target.get_state_name() if _target.has_method("get_state_name") else ""
	if state_name == "DownSlam":
		return true
	if _target is CharacterBody2D and not (_target as CharacterBody2D).is_on_floor():
		return _target.global_position.y < global_position.y - 20.0
	return false


func _process_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if _try_reactive_adaptations():
		return
	if _can_see_target():
		_enter_state(State.CHASE)


func _process_chase(delta: float) -> void:
	if _try_reactive_adaptations():
		return
	var tracked := _get_tracking_target()
	if tracked == null or not _can_see_target():
		_enter_state(State.IDLE)
		return

	var dx: float = tracked.global_position.x - global_position.x
	var signed_dy: float = tracked.global_position.y - global_position.y
	var dy: float = absf(signed_dy)
	if absf(dx) > 4.0:
		_apply_facing(1 if dx > 0.0 else -1)

	# Close StaffSweep melee
	if absf(dx) <= ATTACK_RANGE and dy <= 52.0 and (is_on_floor() or dy <= 28.0) and _attack_cooldown_timer <= 0.0:
		var chosen := AttackKind.NORMAL_SLASH
		if adapt_parry:
			_use_feint_next = not _use_feint_next
			if _use_feint_next:
				chosen = AttackKind.FEINT_DELAYED_HEAVY
				adaptation_triggered.emit("parry_success")
		_start_telegraph(chosen)
		return

	# SummonCircle to punish corner camping or predictable roll landings at mid-range
	if is_on_floor() and _summon_cooldown_timer <= 0.0 and _attack_cooldown_timer <= 0.0 and absf(dx) >= 84.0 and absf(dx) <= 260.0:
		var corner_camping: bool = tracked.global_position.x < 108.0 or tracked.global_position.x > 660.0
		var bm := get_node_or_null("/root/BossMemory")
		var roll_predicted := false
		if bm != null and bm.has_method("predict_next_move"):
			var pred: Dictionary = bm.predict_next_move()
			roll_predicted = str(pred.get("move", "")) == "roll" and float(pred.get("confidence", 0.0)) >= 0.45
		if corner_camping or roll_predicted or (_is_soul_phase and absf(dx) > 125.0):
			_summon_cooldown_timer = SUMMON_COOLDOWN / _speed_multiplier
			_start_telegraph(AttackKind.SUMMON_CIRCLE)
			return

	# SoulBolt ranged cast
	if is_on_floor() and _cast_cooldown_timer <= 0.0 and _attack_cooldown_timer <= 0.0 and absf(dx) >= CAST_MIN_RANGE and absf(dx) <= CAST_MAX_RANGE and dy <= 76.0:
		_cast_cooldown_timer = CAST_COOLDOWN / _speed_multiplier
		_start_telegraph(AttackKind.CAST_BOLT)
		return

	# Mid-range Dash into StaffSweep
	if is_on_floor() and absf(dx) >= DASH_LUNGE_MIN_RANGE and absf(dx) <= DASH_LUNGE_MAX_RANGE and dy <= 48.0 and _dash_cooldown_timer <= 0.0 and _attack_cooldown_timer <= 0.0:
		_start_telegraph(AttackKind.DASH_SLASH)
		return

	if is_on_floor() and _jump_cooldown_timer <= 0.0:
		var target_above := signed_dy <= -JUMP_CHASE_MIN_HEIGHT and absf(dx) <= 220.0
		var blocked_by_wall := is_on_wall() and absf(dx) > 14.0
		if target_above or blocked_by_wall:
			_perform_jump()
		elif signed_dy >= 38.0 and absf(dx) <= 200.0:
			_try_drop_through()

	var air_boost := 1.15 if not is_on_floor() else 1.0
	velocity.x = move_toward(velocity.x, float(facing) * CHASE_SPEED * _speed_multiplier * air_boost, 720.0 * _speed_multiplier * delta)


func _perform_jump() -> void:
	if not is_on_floor() or _jump_cooldown_timer > 0.0:
		return
	velocity.y = JUMP_VELOCITY
	velocity.x = float(facing) * CHASE_SPEED * _speed_multiplier * 1.25
	_jump_cooldown_timer = JUMP_COOLDOWN
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_FLICK_PATH, -8.0, 0.8)


func _try_drop_through() -> bool:
	if not is_on_floor():
		return false
	set_collision_mask_value(ONE_WAY_LAYER_BIT, false)
	var blocked_by_solid := test_move(global_transform, Vector2(0.0, 2.0))
	if blocked_by_solid:
		set_collision_mask_value(ONE_WAY_LAYER_BIT, true)
		return false
	_drop_through_timer = DROP_THROUGH_TIME
	_jump_cooldown_timer = JUMP_COOLDOWN * 0.65
	position.y += 2.0
	velocity.y = maxf(velocity.y, 45.0)
	return true


func _process_taunt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 850.0 * delta)
	var anim_done: bool = animated_sprite != null and not animated_sprite.is_playing()
	if _state_timer >= TAUNT_MIN_ACTIVE_DURATION or anim_done:
		_enter_state(State.CHASE if _can_see_target() else State.IDLE)


func _try_reactive_adaptations() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false

	if adapt_roll_behind and _roll_crossed_waiting and _roll_wait_timer <= 0.0 and _roll_punish_cooldown_timer <= 0.0:
		_roll_crossed_waiting = false
		_roll_punish_cooldown_timer = ROLL_PUNISH_COOLDOWN
		var dx: float = _target.global_position.x - global_position.x
		if not is_zero_approx(dx):
			_apply_facing(1 if dx > 0.0 else -1)
		adaptation_triggered.emit("roll_behind")
		_start_telegraph(AttackKind.TURN_AROUND_SLASH)
		return true

	if adapt_air_slam and _air_punish_cooldown_timer <= 0.0 and _is_target_airborne_or_slamming():
		var dist: float = global_position.distance_to(_target.global_position)
		if dist <= 260.0:
			_air_punish_cooldown_timer = AIR_PUNISH_COOLDOWN
			var dx_air: float = _target.global_position.x - global_position.x
			if not is_zero_approx(dx_air):
				_apply_facing(1 if dx_air > 0.0 else -1)
			adaptation_triggered.emit("air_slam")
			_start_telegraph(AttackKind.AIR_LUNGE if dist <= 135.0 else AttackKind.AIR_PROJECTILE)
			return true

	return false


func _start_telegraph(kind: AttackKind) -> void:
	_pending_attack = kind
	match kind:
		AttackKind.FEINT_DELAYED_HEAVY:
			_telegraph_duration = TELEGRAPH_FEINT_DURATION / _speed_multiplier
		AttackKind.TURN_AROUND_SLASH, AttackKind.COUNTER_SLASH:
			_telegraph_duration = TELEGRAPH_FAST_DURATION / _speed_multiplier
		AttackKind.CAST_BOLT, AttackKind.SUMMON_CIRCLE:
			_telegraph_duration = TELEGRAPH_FAST_DURATION / _speed_multiplier
		_:
			_telegraph_duration = TELEGRAPH_NORMAL_DURATION / _speed_multiplier
	_enter_state(State.TELEGRAPH)


func _process_telegraph(delta: float) -> void:
	if _pending_attack == AttackKind.FEINT_DELAYED_HEAVY and _state_timer < 0.14:
		velocity.x = move_toward(velocity.x, float(facing) * 65.0, 500.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 950.0 * delta)

	if _state_timer >= _telegraph_duration:
		_active_attack = _pending_attack
		_pending_attack = AttackKind.NONE
		match _active_attack:
			AttackKind.DASH_SLASH, AttackKind.AIR_LUNGE:
				_enter_state(State.DASH_LUNGE)
			_:
				_enter_state(State.ATTACK)


func _process_dash_lunge(delta: float) -> void:
	if _active_attack == AttackKind.AIR_LUNGE:
		if not _attack_hitbox_fired and _state_timer >= 0.05:
			_attack_hitbox_fired = true
			hitbox.activate(18, Vector2(180.0, -140.0), Vector2(46.0, 52.0), Vector2(28.0, -34.0), 0.0, false, "boss_air_lunge")
			_play_boss_attack_fx("boss_air_lunge")
		if _state_timer >= 0.28 and hitbox.monitoring:
			hitbox.deactivate()
		if _state_timer >= DASH_LUNGE_MAX_DURATION or (is_on_floor() and _state_timer >= 0.18):
			hitbox.deactivate()
			_attack_cooldown_timer = ATTACK_COOLDOWN
			_dash_cooldown_timer = DASH_COOLDOWN
			_enter_state(State.CHASE if _can_see_target() else State.IDLE)
		return

	velocity.x = float(facing) * DASH_LUNGE_SPEED * _speed_multiplier
	var tracked := _get_tracking_target()
	var dist_x: float = absf(tracked.global_position.x - global_position.x) if tracked != null and is_instance_valid(tracked) else 999.0
	if dist_x <= ATTACK_RANGE or _state_timer >= DASH_LUNGE_MAX_DURATION:
		_dash_cooldown_timer = DASH_COOLDOWN
		_active_attack = AttackKind.NORMAL_SLASH
		_enter_state(State.ATTACK)


func _process_attack(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	var frame_idx: int = animated_sprite.frame if animated_sprite != null else 0
	var anim_done: bool = animated_sprite == null or not animated_sprite.is_playing()

	if _active_attack in [AttackKind.AIR_PROJECTILE, AttackKind.CAST_BOLT]:
		if not _projectile_fired and frame_idx >= 6:
			_projectile_fired = true
			_fire_soul_bolt()
		if anim_done or _state_timer >= 1.15:
			_attack_cooldown_timer = ATTACK_COOLDOWN / _speed_multiplier
			_enter_state(State.CHASE if _can_see_target() else State.IDLE)
		return

	if _active_attack == AttackKind.SUMMON_CIRCLE:
		if not _summon_fired and frame_idx >= 6:
			_summon_fired = true
			_spawn_summon_circle()
		if anim_done or _state_timer >= 1.05:
			_attack_cooldown_timer = ATTACK_COOLDOWN / _speed_multiplier
			_enter_state(State.CHASE if _can_see_target() else State.IDLE)
		return

	# StaffSweep active window: frames [5, 6, 7] in Data/lich.json (4..7 0-based)
	if frame_idx >= 4 and frame_idx <= 7:
		if not _attack_hitbox_fired:
			_attack_hitbox_fired = true
			var dmg := 20
			var kb := Vector2(180.0, -90.0)
			var size := SWEEP_HITBOX_SIZE
			var atk_tag := "boss_slash"
			if _active_attack == AttackKind.FEINT_DELAYED_HEAVY:
				dmg = 28
				kb = Vector2(240.0, -130.0)
				size = Vector2(64.0, 56.0)
				atk_tag = "boss_heavy_feint"
			elif _active_attack == AttackKind.COUNTER_SLASH:
				dmg = 24
				kb = Vector2(220.0, -110.0)
				atk_tag = "boss_counter"
			elif _active_attack == AttackKind.TURN_AROUND_SLASH:
				dmg = 22
				atk_tag = "boss_turn_slash"
			hitbox.activate(dmg, kb, size, SWEEP_HITBOX_OFFSET, 0.0, false, atk_tag)
			_play_boss_attack_fx(atk_tag)
	else:
		if hitbox.monitoring:
			hitbox.deactivate()

	if anim_done or _state_timer >= 1.05:
		hitbox.deactivate()
		_attack_cooldown_timer = ATTACK_COOLDOWN / _speed_multiplier
		if _try_reactive_adaptations():
			return
		_enter_state(State.CHASE if _can_see_target() else State.IDLE)


func _on_player_move_initiated(move_name: String) -> void:
	if current_state in [State.DEAD, State.HURT, State.STUNNED, State.EVADE, State.COUNTER_STRIKE]:
		return
	if current_state == State.ATTACK or (current_state == State.DASH_LUNGE):
		return
	if _dodge_cooldown_timer > 0.0:
		return
	if _target == null or not is_instance_valid(_target):
		return
	if global_position.distance_to(_target.global_position) > 155.0:
		return

	var bm := get_node_or_null("/root/BossMemory")
	if bm == null:
		return

	var direct_dodged: bool = bm.is_move_dodged(move_name) or ((move_name in _round_dodged_moves) and not (move_name in bm.suppressed_dodges))
	var pred: Dictionary = bm.predict_next_move(move_name)
	var pred_move: String = str(pred.get("move", ""))
	var pred_conf: float = float(pred.get("confidence", 0.0))
	var pred_count: int = int(pred.get("count", 0))
	var pred_move_dodged: bool = bm.is_move_dodged(pred_move) or ((pred_move in _round_dodged_moves) and not (pred_move in bm.suppressed_dodges))
	var predicted_dodged: bool = (not pred_move.is_empty()) and pred_conf >= 0.55 and pred_count >= 3 and pred_move_dodged

	# STRICT DODGE FILTER: Never evade moves that are not learned in dodged_moves / mid-fight shift
	if not direct_dodged and not predicted_dodged:
		return

	if randf() < dodge_miss_chance:
		_dodge_cooldown_timer = DODGE_COOLDOWN * 0.5
		return

	_evaded_move = move_name
	var decoy_active := is_inside_tree() and get_tree().get_first_node_in_group("shadow_decoy") != null
	_predicted_followup = "" if decoy_active else (pred_move if pred_conf >= 0.5 else "")
	is_baited = false
	_baited_timer = 0.0
	_dodge_cooldown_timer = DODGE_COOLDOWN
	evaded_move.emit(move_name)
	_enter_state(State.EVADE)


func _on_player_attack_feinted(feinted_move: String, cancel_into: String) -> void:
	if current_state == State.DEAD:
		return
	if current_state in [State.EVADE, State.COUNTER_STRIKE]:
		if _evaded_move.is_empty() or _evaded_move == feinted_move:
			is_baited = true
			_baited_timer = BAITED_WINDOW_DURATION
			_spawn_floating_text("BAITED!", Color(0.95, 1.0, 0.3, 1.0), 12)
			baited.emit(feinted_move, cancel_into)
			_update_ui()


func _process_evade(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	var frame_idx: int = animated_sprite.frame if animated_sprite != null else 0
	# Disable hurtbox & shadow during vanished TeleportOut frames (frames 4-8 in lich.json)
	if frame_idx >= 4:
		hurtbox.set_invincible(true)
		if shadow_sprite != null:
			shadow_sprite.visible = false
	var anim_done: bool = animated_sprite == null or not animated_sprite.is_playing()
	if anim_done or _state_timer >= EVADE_TIMEOUT:
		_reposition_after_teleport()
		_enter_state(State.COUNTER_STRIKE)


func _reposition_after_teleport() -> void:
	if _evade_repositioned:
		return
	_evade_repositioned = true
	var tracked := _get_tracking_target()
	if tracked == null or not is_instance_valid(tracked):
		return
	var prefer_behind := (_evaded_move in ["attack_1", "attack_2", "attack_3", "down_slam"])
	var side_dir: float = -1.0 if tracked.global_position.x > global_position.x else 1.0
	if prefer_behind:
		side_dir = -side_dir
	var offset_x: float = 118.0 if (_is_soul_phase and _evaded_move == phase_adapted_move and randf() < 0.4) else 72.0
	var dest_x: float = clampf(tracked.global_position.x + side_dir * offset_x, 52.0, 716.0)
	global_position.x = dest_x


func _process_counter_strike(delta: float) -> void:
	var frame_idx: int = animated_sprite.frame if animated_sprite != null else 0
	var anim_done: bool = animated_sprite == null or not animated_sprite.is_playing()

	if _counter_phase == 0:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if shadow_sprite != null and frame_idx >= 2:
			shadow_sprite.visible = true
		if frame_idx >= 4 and not is_baited:
			hurtbox.set_invincible(false)
		if anim_done or _state_timer >= COUNTER_TELEPORT_IN_TIMEOUT:
			_counter_phase = 1
			_state_timer = 0.0
			_attack_hitbox_fired = false
			_summon_fired = false
			var tracked := _get_tracking_target()
			var dist_x: float = 999.0
			if tracked != null and is_instance_valid(tracked):
				var dx: float = tracked.global_position.x - global_position.x
				dist_x = absf(dx)
				if dist_x > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
			hurtbox.set_invincible(false)
			_counter_use_summon = (dist_x > 105.0) or (_is_soul_phase and _evaded_move == phase_adapted_move and _predicted_followup == "roll")
			if _counter_use_summon:
				_play_body_anim(&"Summon", 1.35 * _speed_multiplier)
			else:
				var lunge_speed: float = 195.0 * _speed_multiplier
				if _predicted_followup in ["roll", "attack_3", "down_slam"]:
					lunge_speed = 250.0 * _speed_multiplier
				velocity.x = float(facing) * lunge_speed
				_play_body_anim(&"StaffSweep", 1.35 * _speed_multiplier)
		return

	velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
	if _counter_use_summon:
		if not _summon_fired and frame_idx >= 6:
			_summon_fired = true
			_spawn_summon_circle()
	else:
		if frame_idx >= 4 and frame_idx <= 7:
			if not _attack_hitbox_fired:
				_attack_hitbox_fired = true
				hitbox.activate(24, Vector2(210.0, -110.0), SWEEP_HITBOX_SIZE, SWEEP_HITBOX_OFFSET, 0.0, false, "boss_counter_strike")
				_play_boss_attack_fx("boss_counter_strike")
		elif hitbox.monitoring:
			hitbox.deactivate()

	var total_dur: float = COUNTER_STRIKE_DURATION + (BAITED_RECOVERY_EXTENSION if is_baited else 0.0)
	if _state_timer >= total_dur or (anim_done and not is_baited):
		hitbox.deactivate()
		_attack_cooldown_timer = ATTACK_COOLDOWN * 0.8
		_enter_state(State.CHASE if _can_see_target() else State.IDLE)


func _fire_soul_bolt() -> void:
	var spawn_pos := global_position + Vector2(float(facing) * BOLT_SPAWN_REL_PIVOT.x, BOLT_SPAWN_REL_PIVOT.y)
	var aim_dir := Vector2(float(facing), 0.12)
	var tracked := _get_tracking_target()
	if tracked != null and is_instance_valid(tracked):
		aim_dir = (tracked.global_position + Vector2(0.0, -18.0)) - spawn_pos
	var bolt := SOUL_BOLT_SCENE.instantiate()
	if bolt.has_method("setup"):
		bolt.setup(self, aim_dir, 16, _active_fx_frames)
	var parent_node := get_parent() if get_parent() != null else self
	bolt.global_position = spawn_pos
	parent_node.add_child(bolt)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_THRUST_PATH)


func _spawn_summon_circle() -> void:
	var tracked := _get_tracking_target()
	var spawn_x: float = global_position.x + float(facing) * 76.0
	var spawn_y: float = global_position.y
	if tracked != null and is_instance_valid(tracked):
		spawn_x = tracked.global_position.x
		spawn_y = tracked.global_position.y if tracked.global_position.y <= 340.0 else 336.0
		var bm := get_node_or_null("/root/BossMemory")
		if bm != null and bm.has_method("predict_next_move"):
			var pred: Dictionary = bm.predict_next_move()
			if str(pred.get("move", "")) == "roll" and float(pred.get("confidence", 0.0)) >= 0.45:
				var toward_boss: float = signf(global_position.x - tracked.global_position.x)
				if is_zero_approx(toward_boss):
					toward_boss = -float(facing)
				spawn_x += toward_boss * 44.0
		if tracked is CharacterBody2D and not (tracked as CharacterBody2D).is_on_floor():
			spawn_y = maxf(tracked.global_position.y, 272.0)
	spawn_x = clampf(spawn_x, 56.0, 712.0)

	var circle := SUMMON_CIRCLE_SCENE.instantiate()
	if circle.has_method("setup"):
		circle.setup(self, 22, _active_fx_frames)
	var parent_node := get_parent() if get_parent() != null else self
	circle.global_position = Vector2(spawn_x, spawn_y)
	parent_node.add_child(circle)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_SWEEP_PATH, 0.0, 0.85)


func _enter_state(new_state: State) -> void:
	if current_state == State.DEAD:
		return
	_exit_state(current_state)
	current_state = new_state
	_state_timer = 0.0

	if not (new_state in [State.EVADE, State.COUNTER_STRIKE]):
		is_baited = false
		_baited_timer = 0.0

	match new_state:
		State.DASH_LUNGE:
			_attack_hitbox_fired = false
			if _target != null and is_instance_valid(_target):
				var dx: float = _target.global_position.x - global_position.x
				if absf(dx) > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
			if _active_attack == AttackKind.AIR_LUNGE:
				velocity = Vector2(float(facing) * 260.0, -295.0)
			else:
				velocity.x = float(facing) * DASH_LUNGE_SPEED
		State.TELEGRAPH:
			if _target != null and is_instance_valid(_target) and _pending_attack != AttackKind.FEINT_DELAYED_HEAVY:
				var dx: float = _target.global_position.x - global_position.x
				if absf(dx) > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
		State.ATTACK:
			_attack_hitbox_fired = false
			_projectile_fired = false
			_summon_fired = false
			if _target != null and is_instance_valid(_target) and _active_attack != AttackKind.FEINT_DELAYED_HEAVY:
				var dx: float = _target.global_position.x - global_position.x
				if absf(dx) > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
		State.EVADE:
			_evade_repositioned = false
			if _target != null and is_instance_valid(_target):
				var dx: float = _target.global_position.x - global_position.x
				if absf(dx) > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
			hurtbox.set_invincible(true)
			_spawn_floating_text("EVADE!", Color(0.55, 0.9, 1.0, 1.0), 11)
		State.COUNTER_STRIKE:
			_counter_phase = 0
			_counter_attack_started_reset()
			if shadow_sprite != null:
				shadow_sprite.visible = true
			if _target != null and is_instance_valid(_target):
				var dx: float = _target.global_position.x - global_position.x
				if absf(dx) > 2.0:
					_apply_facing(1 if dx > 0.0 else -1)
		State.STUNNED, State.HURT:
			CombatFX.stop_node_slash(slash_vfx)
			if shadow_sprite != null:
				shadow_sprite.visible = true
		State.DEAD:
			hurtbox.set_invincible(true)
			hurtbox.set_deferred("monitoring", false)
			hurtbox.set_deferred("monitorable", false)
			if hurtbox.collision_shape != null:
				hurtbox.collision_shape.set_deferred("disabled", true)
			hitbox.deactivate()
			CombatFX.stop_node_slash(slash_vfx)
			if shadow_sprite != null:
				shadow_sprite.visible = true
			_hit_flash_timer = 0.0
			_phase_flash_timer = 0.0
			is_baited = false
			_baited_timer = 0.0
			_combo_counter_armed = false
			_roll_crossed_waiting = false
			_pending_attack = AttackKind.NONE
			if telegraph_label != null:
				telegraph_label.visible = false
			set_collision_layer_value(4, false)
			if not _death_finalized:
				_death_finalized = true
				var bm := get_node_or_null("/root/BossMemory")
				if bm != null:
					bm.finalize_round()
			died.emit()

	var anim_name: StringName = &"Idle"
	var anim_speed: float = 1.0
	match new_state:
		State.IDLE, State.TELEGRAPH:
			anim_name = &"Idle"
		State.CHASE, State.DASH_LUNGE:
			anim_name = &"Float"
			anim_speed = _speed_multiplier
		State.TAUNT:
			anim_name = &"Taunt"
			anim_speed = 1.5
		State.EVADE:
			anim_name = &"TeleportOut"
			anim_speed = 1.45 * _speed_multiplier
		State.COUNTER_STRIKE:
			anim_name = &"TeleportIn"
			anim_speed = 1.75 * _speed_multiplier
		State.ATTACK:
			if _active_attack in [AttackKind.AIR_PROJECTILE, AttackKind.CAST_BOLT]:
				anim_name = &"Cast"
			elif _active_attack == AttackKind.SUMMON_CIRCLE:
				anim_name = &"Summon"
			else:
				anim_name = &"StaffSweep"
			anim_speed = 1.25 * _speed_multiplier
		State.HURT, State.STUNNED:
			anim_name = &"Hurt"
		State.DEAD:
			anim_name = &"Death"
	_play_body_anim(anim_name, anim_speed)

	state_changed.emit(STATE_NAMES.get(current_state, "Unknown"), get_state_name())


func _counter_attack_started_reset() -> void:
	_attack_hitbox_fired = false
	_summon_fired = false


func _exit_state(old_state: State) -> void:
	match old_state:
		State.ATTACK, State.DASH_LUNGE, State.COUNTER_STRIKE:
			hitbox.deactivate()
			CombatFX.stop_node_slash(slash_vfx)
			if shadow_sprite != null:
				shadow_sprite.visible = true
			if old_state == State.COUNTER_STRIKE:
				is_baited = false
				_baited_timer = 0.0
		State.EVADE:
			if shadow_sprite != null:
				shadow_sprite.visible = true
			hurtbox.set_invincible(false)
			if telegraph_label != null:
				telegraph_label.visible = false
		State.HURT, State.STUNNED:
			hurtbox.set_invincible(false)


func _face_target(force: bool = false) -> void:
	var tracked := _get_tracking_target()
	if tracked == null or not is_instance_valid(tracked):
		if force:
			_apply_facing(facing, true)
		return
	var dx: float = tracked.global_position.x - global_position.x
	if absf(dx) > 2.0:
		_apply_facing(1 if dx > 0.0 else -1, force)
	elif force:
		_apply_facing(facing, true)


func _apply_facing(new_facing: int, force: bool = false) -> void:
	if new_facing == 0 or (not force and new_facing == facing):
		return
	facing = new_facing
	if visuals != null:
		visuals.scale.x = float(facing)


var _in_hit_handler: bool = false


func _on_hurtbox_hit_received(incoming_hitbox: Hitbox) -> void:
	if current_state == State.DEAD or hurtbox.invincible:
		return

	_in_hit_handler = true
	_shatter_pending = false

	var was_baited := is_baited
	if was_baited:
		is_baited = false
		_baited_timer = 0.0

	var dmg: int = incoming_hitbox.damage
	if current_state == State.STUNNED:
		dmg = int(round(float(dmg) * 1.25))
	if was_baited:
		dmg = int(round(float(dmg) * 1.5))

	var is_airborne := incoming_hitbox.owner_body is CharacterBody2D and not (incoming_hitbox.owner_body as CharacterBody2D).is_on_floor()
	var is_lethal := (health - dmg) <= 0

	var triggered_counter := false
	if adapt_combo_finisher and not is_lethal and not was_baited and current_state != State.STUNNED:
		if incoming_hitbox.attack_type == "attack_1":
			_combo_chain_step = 1
			_combo_chain_timer = COMBO_CHAIN_WINDOW
		elif incoming_hitbox.attack_type == "attack_2" and _combo_chain_step >= 1 and _combo_chain_timer > 0.0:
			_combo_chain_step = 2
			_combo_chain_timer = COMBO_CHAIN_WINDOW
			_combo_counter_armed = true
			_combo_counter_timer = COMBO_COUNTER_ARM_DURATION
		elif incoming_hitbox.attack_type == "attack_3" and _combo_counter_armed:
			_combo_counter_armed = false
			_combo_chain_step = 0
			triggered_counter = true

	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.record_boss_hit(incoming_hitbox.attack_type, is_airborne, is_lethal)

	health = maxi(health - dmg, 0)
	health_changed.emit(health, max_health)
	var just_shifted: bool = (not phase_shifted) and (health > 0) and (float(health) < float(max_health) * 0.5)
	_check_phase_shift()
	_hit_flash_timer = 0.09

	if was_baited:
		CombatFX.spawn_one_shot_slash(
			get_parent(),
			global_position + Vector2(0.0, -32.0),
			CombatFX.VFX_EMBER_PATH,
			&"slash-cross",
			facing < 0,
			Color(1.0, 0.92, 0.35, 1.0),
			Vector2(1.2, 1.2)
		)
		CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH, 0.0, 1.2)
		_spawn_floating_text("BAITED! %d!" % dmg, Color(1.0, 0.95, 0.25, 1.0), 14)
		_shake_camera(7.0, 0.16)
		if bm != null:
			bm.trigger_hitstop(0.06, 0.05)
		bait_punished.emit(dmg)
	elif incoming_hitbox.is_critical:
		_spawn_floating_text("%d!" % dmg, Color(1.0, 0.88, 0.2, 1.0), 14)
		_shake_camera(6.0, 0.14)
		if bm != null:
			bm.trigger_hitstop(0.05, 0.08)
	elif triggered_counter:
		_spawn_floating_text("ARMOR %d" % dmg, Color(0.85, 0.45, 1.0, 1.0), 11)
		_shake_camera(4.0, 0.1)
	elif incoming_hitbox.attack_type == "attack_3":
		_spawn_floating_text("%d!" % dmg, Color(1.0, 0.6, 0.25, 1.0), 13)
	else:
		_spawn_floating_text(str(dmg), Color.WHITE, 11)

	if triggered_counter:
		_shatter_pending = false
		_in_hit_handler = false
		velocity.x = 0.0
		adaptation_triggered.emit("combo_finisher")
		_start_telegraph(AttackKind.COUNTER_SLASH)
		_update_ui()
		return

	velocity = incoming_hitbox.get_directional_knockback(self) * 0.65

	var has_hyper_armor := (current_state in [State.ATTACK, State.DASH_LUNGE, State.TAUNT]) or (current_state == State.TELEGRAPH and _pending_attack == AttackKind.COUNTER_SLASH)
	if health <= 0:
		_shatter_pending = false
		_enter_state(State.DEAD)
	elif _shatter_pending:
		_apply_memory_shatter_stun()
	elif just_shifted and not was_baited:
		_enter_state(State.TAUNT)
	elif was_baited or not has_hyper_armor or incoming_hitbox.is_critical:
		_enter_state(State.HURT)

	_in_hit_handler = false
	_update_ui()


func _spawn_floating_text(text_val: String, color: Color, font_size: int = 11) -> void:
	if FLOATING_NUMBER_SCENE == null or not is_inside_tree():
		return
	var fn := FLOATING_NUMBER_SCENE.instantiate()
	if fn.has_method("setup"):
		fn.setup(text_val, color, font_size)
	var parent_node := get_parent() if get_parent() != null else self
	fn.global_position = global_position + Vector2(0.0, -56.0)
	parent_node.add_child(fn)


func _on_slash_vfx_finished() -> void:
	CombatFX.stop_node_slash(slash_vfx)


func _play_boss_attack_fx(atk_tag: String) -> void:
	match atk_tag:
		"boss_air_lunge":
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_VIOLET_PATH, &"slash-thrust", Vector2(34.0, -34.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_THRUST_PATH)
		"boss_heavy_feint", "boss_counter_strike":
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_EMBER_PATH if _is_soul_phase else CombatFX.VFX_VIOLET_PATH, &"slash-cleave", Vector2(38.0, -30.0), Color.WHITE, Vector2(1.1, 1.1))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH)
		"boss_counter", "boss_turn_slash":
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_VIOLET_PATH, &"slash-uppercut", Vector2(36.0, -30.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_SWEEP_PATH, 0.0, 1.1)
		_:
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_VIOLET_PATH, &"slash-arc", Vector2(36.0, -30.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH, -3.0, 1.0)


func _shake_camera(intensity: float, duration: float) -> void:
	if not is_inside_tree():
		return
	var cam := get_tree().get_first_node_in_group("camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _update_ui() -> void:
	if hp_bar != null:
		hp_bar.max_value = max_health
		hp_bar.value = health
		hp_bar.visible = current_state != State.DEAD
	if state_label != null:
		var suffix := " [ARMOR]" if _combo_counter_armed else ""
		if is_baited:
			suffix += " [BAITED]"
		state_label.text = get_state_name() + suffix
		state_label.visible = current_state != State.DEAD

	if telegraph_label != null:
		if current_state == State.TELEGRAPH:
			telegraph_label.visible = true
			match _pending_attack:
				AttackKind.FEINT_DELAYED_HEAVY:
					telegraph_label.text = "!!"
					telegraph_label.modulate = Color(1.0, 0.85, 0.2, 1.0)
				AttackKind.AIR_LUNGE, AttackKind.AIR_PROJECTILE, AttackKind.CAST_BOLT:
					telegraph_label.text = "!"
					telegraph_label.modulate = Color(0.55, 0.9, 1.0, 1.0)
				AttackKind.SUMMON_CIRCLE:
					telegraph_label.text = "!!"
					telegraph_label.modulate = Color(0.9, 0.35, 1.0, 1.0)
				_:
					telegraph_label.text = "!"
					telegraph_label.modulate = Color(1.0, 0.25, 0.25, 1.0)
		elif current_state == State.COUNTER_STRIKE and _counter_phase == 0:
			telegraph_label.visible = true
			telegraph_label.text = "!"
			telegraph_label.modulate = Color(0.35, 0.95, 1.0, 1.0)
		elif _phase_flash_timer > 0.0 and current_state != State.DEAD:
			telegraph_label.visible = true
			telegraph_label.text = "!!"
			telegraph_label.modulate = Color(0.45, 0.95, 1.0, 1.0)
		else:
			telegraph_label.visible = false

	if animated_sprite != null:
		if _hit_flash_timer > 0.0:
			animated_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
			return
		if _phase_flash_timer > 0.0 and current_state != State.DEAD:
			var pulse := 0.5 + 0.5 * sin(_phase_flash_timer * 38.0)
			animated_sprite.modulate = Color(1.22, 0.92, 1.75, 1.0).lerp(Color(1.45, 1.85, 2.2, 1.0), pulse)
			return
		match current_state:
			State.HURT:
				animated_sprite.modulate = Color(1.4, 0.45, 0.45, 1.0)
			State.STUNNED:
				animated_sprite.modulate = Color(1.25, 1.15, 0.45, 1.0)
			State.EVADE:
				animated_sprite.modulate = Color(0.85, 0.95, 1.2, 0.85)
			State.COUNTER_STRIKE:
				animated_sprite.modulate = Color(0.95, 1.15, 1.35, 1.0)
			State.TAUNT:
				animated_sprite.modulate = Color(1.15, 1.3, 1.5, 1.0)
			State.TELEGRAPH:
				animated_sprite.modulate = Color(1.25, 0.8, 1.35, 1.0) if _pending_attack == AttackKind.FEINT_DELAYED_HEAVY else Color(1.25, 0.78, 0.78, 1.0)
			State.DASH_LUNGE:
				animated_sprite.modulate = Color(1.2, 0.75, 1.35, 1.0)
			_:
				animated_sprite.modulate = Color(1.15, 0.85, 1.35, 1.0) if _combo_counter_armed else Color.WHITE
