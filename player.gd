class_name Player
extends CharacterBody2D
## Dead Cells-style 2D action platformer player with FSM, combo, roll i-frames, parry riposte, and down-slam.

signal state_changed(old_state: String, new_state: String)
signal health_changed(current_hp: int, max_hp: int)
signal rally_changed(rally_pool: float, current_hp: int, max_hp: int)
signal riposte_changed(is_ready: bool)
signal parried_hit(hitbox: Hitbox)
signal attack_feinted(feinted_move: String, cancel_into: String)
signal died

enum State {
	IDLE,
	RUN,
	JUMP,
	FALL,
	ATTACK_1,
	ATTACK_2,
	ATTACK_3,
	ROLL,
	PARRY,
	DOWN_SLAM,
	HURT,
	DEAD,
}

const STATE_NAMES: Dictionary = {
	State.IDLE: "Idle",
	State.RUN: "Run",
	State.JUMP: "Jump",
	State.FALL: "Fall",
	State.ATTACK_1: "Attack1",
	State.ATTACK_2: "Attack2",
	State.ATTACK_3: "Attack3",
	State.ROLL: "Roll",
	State.PARRY: "Parry",
	State.DOWN_SLAM: "DownSlam",
	State.HURT: "Hurt",
	State.DEAD: "Dead",
}

const SHOCKWAVE_SCENE: PackedScene = preload("res://components/shockwave.tscn")
const FLOATING_NUMBER_SCENE: PackedScene = preload("res://components/floating_number.tscn")
const SHADOW_DECOY_SCENE: PackedScene = preload("res://components/shadow_decoy.tscn")
const SHADOW_DECOY_COOLDOWN: float = 8.0

# Movement & Platforming constants
const MOVE_SPEED: float = 195.0
const GROUND_ACCEL: float = 1800.0
const GROUND_DECEL: float = 2100.0
const AIR_ACCEL: float = 1250.0
const AIR_DECEL: float = 900.0
const GRAVITY: float = 1180.0
const FALL_GRAVITY_MULT: float = 1.28
const MAX_FALL_SPEED: float = 560.0
const JUMP_VELOCITY: float = -425.0
const JUMP_CUT_MULT: float = 0.45
const COYOTE_TIME: float = 0.1
const JUMP_BUFFER_TIME: float = 0.1
const DROP_THROUGH_TIME: float = 0.2

# Combat constants
const ROLL_SPEED: float = 325.0
const ROLL_IFRAME_DURATION: float = 0.25
const ROLL_TOTAL_DURATION: float = 0.3
const PARRY_ACTIVE_WINDOW: float = 0.2
const PARRY_RECOVERY_DURATION: float = 0.08
const PARRY_HITSTOP_DURATION: float = 0.08
const PARRY_HITSTOP_TIME_SCALE: float = 0.05
const DOWN_SLAM_SPEED: float = 760.0
const DOWN_SLAM_STARTUP: float = 0.07
const DOWN_SLAM_LAND_RECOVERY: float = 0.16
const HURT_STUN_DURATION: float = 0.22
const POST_HURT_IFRAMES: float = 0.45
const RALLY_DURATION: float = 2.5
const RALLY_RECOVER_LIGHT: float = 8.0
const RALLY_RECOVER_HEAVY: float = 12.0

const ONE_WAY_LAYER_BIT: int = 2
const BOSS_LAYER_BIT: int = 4

const COMBO_DATA: Dictionary = {
	State.ATTACK_1: {
		"attack_type": "attack_1",
		"startup": 0.07,
		"active": 0.09,
		"recovery": 0.14,
		"damage": 15,
		"knockback": Vector2(110.0, -40.0),
		"size": Vector2(34.0, 24.0),
		"offset": Vector2(22.0, -14.0),
		"lunge": 110.0,
		"next_state": State.ATTACK_2,
		"shake_intensity": 1.5,
		"shake_duration": 0.06,
		"slash_color": Color(0.95, 0.95, 1.0, 0.9),
	},
	State.ATTACK_2: {
		"attack_type": "attack_2",
		"startup": 0.06,
		"active": 0.09,
		"recovery": 0.15,
		"damage": 18,
		"knockback": Vector2(135.0, -65.0),
		"size": Vector2(38.0, 26.0),
		"offset": Vector2(24.0, -15.0),
		"lunge": 135.0,
		"next_state": State.ATTACK_3,
		"shake_intensity": 2.2,
		"shake_duration": 0.08,
		"slash_color": Color(0.7, 0.9, 1.0, 0.95),
	},
	State.ATTACK_3: {
		"attack_type": "attack_3",
		"startup": 0.09,
		"active": 0.11,
		"recovery": 0.24,
		"damage": 34,
		"knockback": Vector2(300.0, -170.0),
		"size": Vector2(48.0, 30.0),
		"offset": Vector2(28.0, -16.0),
		"lunge": 185.0,
		"next_state": -1,
		"shake_intensity": 5.0,
		"shake_duration": 0.14,
		"slash_color": Color(1.0, 0.48, 0.35, 0.98),
	},
}

@export var max_health: int = 100

var health: int = 100
var rally_pool: float = 0.0
var facing: int = 1
var current_state: State = State.IDLE
var riposte_ready: bool = false

var _state_timer: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _drop_through_timer: float = 0.0
var _post_hurt_invuln_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _rally_flash_timer: float = 0.0
var _shadow_decoy_cooldown_timer: float = 0.0
var _rally_decay_rate: float = 0.0

var _combo_buffered: bool = false
var _roll_buffered: bool = false
var _attack_hitbox_fired: bool = false
var _current_attack_critical: bool = false
var _current_attack_move_tag: String = "attack_1"
var _roll_direction: int = 1
var _parry_window_active: bool = false
var _parry_succeeded: bool = false
var _down_slam_landed: bool = false
var _down_slam_hitbox_fired: bool = false
var _hitstop_token: int = 0

@onready var visuals: Node2D = $Visuals
@onready var animated_sprite: AnimatedSprite2D = $Visuals/AnimatedSprite2D
@onready var weapon_visual: Polygon2D = $Visuals/WeaponVisual
@onready var slash_vfx: AnimatedSprite2D = get_node_or_null("Visuals/SlashVFX")
@onready var hitbox: Hitbox = $Visuals/Hitbox
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var state_label: Label = $StateLabel
@onready var combat_sfx: AudioStreamPlayer = get_node_or_null("CombatSFXPlayer")


func _ready() -> void:
	health = max_health
	rally_pool = 0.0
	_rally_decay_rate = 0.0
	hitbox.owner_body = self
	hurtbox.owner_body = self
	hurtbox.hit_received.connect(_on_hurtbox_hit_received)
	hitbox.hit_landed.connect(_on_hitbox_hit_landed)
	weapon_visual.visible = false
	if slash_vfx != null:
		slash_vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slash_vfx.visible = false
		if not slash_vfx.animation_finished.is_connected(_on_slash_vfx_finished):
			slash_vfx.animation_finished.connect(_on_slash_vfx_finished)
	_apply_facing(facing)
	if animated_sprite != null:
		animated_sprite.play(&"Idle")
	_update_visuals()
	health_changed.emit(health, max_health)
	rally_changed.emit(rally_pool, health, max_health)


func _exit_tree() -> void:
	if combat_sfx != null:
		combat_sfx.stop()
		combat_sfx.stream = null
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()
	elif Engine.time_scale != 1.0:
		Engine.time_scale = 1.0


func get_state_name() -> String:
	return STATE_NAMES.get(current_state, "Unknown")


func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * delta)
		move_and_slide()
		return

	_tick_timers(delta)
	_capture_buffered_inputs()

	match current_state:
		State.IDLE:
			_process_idle(delta)
		State.RUN:
			_process_run(delta)
		State.JUMP:
			_process_jump(delta)
		State.FALL:
			_process_fall(delta)
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			_process_attack(delta)
		State.ROLL:
			_process_roll(delta)
		State.PARRY:
			_process_parry(delta)
		State.DOWN_SLAM:
			_process_down_slam(delta)
		State.HURT:
			_process_hurt(delta)

	move_and_slide()
	_post_move_transitions()
	_update_visuals()


func _tick_timers(delta: float) -> void:
	_state_timer += delta

	if is_on_floor() and _drop_through_timer <= 0.0:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _drop_through_timer > 0.0:
		_drop_through_timer = maxf(_drop_through_timer - delta, 0.0)
		if _drop_through_timer <= 0.0:
			set_collision_mask_value(ONE_WAY_LAYER_BIT, true)

	if _post_hurt_invuln_timer > 0.0:
		_post_hurt_invuln_timer = maxf(_post_hurt_invuln_timer - delta, 0.0)
		if _post_hurt_invuln_timer <= 0.0 and current_state != State.ROLL:
			hurtbox.set_invincible(false)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)

	if _rally_flash_timer > 0.0:
		_rally_flash_timer = maxf(_rally_flash_timer - delta, 0.0)

	if _shadow_decoy_cooldown_timer > 0.0:
		_shadow_decoy_cooldown_timer = maxf(_shadow_decoy_cooldown_timer - delta, 0.0)

	if rally_pool > 0.0:
		rally_pool = maxf(rally_pool - _rally_decay_rate * delta, 0.0)
		rally_pool = minf(rally_pool, float(maxi(max_health - health, 0)))
		if rally_pool <= 0.0:
			_rally_decay_rate = 0.0
		rally_changed.emit(rally_pool, health, max_health)


func _capture_buffered_inputs() -> void:
	if Input.is_action_just_pressed("jump"):
		if is_on_floor() and Input.is_action_pressed("move_down"):
			if _try_drop_through():
				return
		_jump_buffer_timer = JUMP_BUFFER_TIME


func _get_move_axis() -> float:
	return Input.get_axis("move_left", "move_right")


func _process_idle(delta: float) -> void:
	var axis := _get_move_axis()
	_apply_horizontal_movement(axis, delta, true)
	_apply_gravity(delta)

	if _check_ground_actions(axis):
		return
	if not is_on_floor():
		_enter_state(State.FALL)
	elif not is_zero_approx(axis):
		_enter_state(State.RUN)


func _process_run(delta: float) -> void:
	var axis := _get_move_axis()
	_apply_horizontal_movement(axis, delta, true)
	_apply_gravity(delta)

	if _check_ground_actions(axis):
		return
	if not is_on_floor():
		_enter_state(State.FALL)
	elif is_zero_approx(axis) and is_zero_approx(velocity.x):
		_enter_state(State.IDLE)


func _process_jump(delta: float) -> void:
	var axis := _get_move_axis()
	_apply_horizontal_movement(axis, delta, false)

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= JUMP_CUT_MULT

	_apply_gravity(delta)

	if _check_air_actions():
		return
	if velocity.y >= 0.0:
		_enter_state(State.FALL)


func _process_fall(delta: float) -> void:
	var axis := _get_move_axis()
	_apply_horizontal_movement(axis, delta, false)
	_apply_gravity(delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_perform_jump()
		return
	if _check_air_actions():
		return
	if is_on_floor():
		if _jump_buffer_timer > 0.0:
			_perform_jump()
		elif not is_zero_approx(axis):
			_enter_state(State.RUN)
		else:
			_enter_state(State.IDLE)


func _process_attack(delta: float) -> void:
	var data: Dictionary = COMBO_DATA[current_state]
	var startup: float = data["startup"]
	var active: float = data["active"]
	var recovery: float = data["recovery"]
	var active_end: float = startup + active
	var total_duration: float = active_end + recovery
	var next_state: int = data["next_state"]

	if _state_timer < startup and not _attack_hitbox_fired:
		var feint_move: String = _current_attack_move_tag if current_state == State.ATTACK_1 else String(data["attack_type"])
		if Input.is_action_just_pressed("roll"):
			_feint_cancel(feint_move, State.ROLL, "roll")
			return
		if Input.is_action_just_pressed("parry"):
			_feint_cancel(feint_move, State.PARRY, "parry")
			return

	if Input.is_action_just_pressed("attack") and next_state != -1:
		_combo_buffered = true

	if Input.is_action_just_pressed("roll"):
		if _state_timer >= active_end:
			_enter_state(State.ROLL)
			return
		_roll_buffered = true

	if _state_timer >= startup and _state_timer < active_end:
		if not _attack_hitbox_fired:
			_attack_hitbox_fired = true
			var dmg: int = data["damage"]
			var kb: Vector2 = data["knockback"]
			var hitstop: float = 0.0
			if _current_attack_critical:
				dmg *= 2
				kb *= 1.25
				hitstop = 0.05
			dmg = _apply_outgoing_damage_mutations(dmg)
			var atk_tag: String = _current_attack_move_tag if current_state == State.ATTACK_1 else String(data["attack_type"])
			hitbox.activate(dmg, kb, data["size"], data["offset"], hitstop, _current_attack_critical, atk_tag)
			_play_player_attack_fx(atk_tag, _current_attack_critical)
			weapon_visual.visible = _current_attack_critical
			if _current_attack_critical:
				weapon_visual.color = Color(1.0, 0.85, 0.25, 0.65)
	elif _state_timer >= active_end:
		if hitbox.monitoring:
			hitbox.deactivate()
		weapon_visual.visible = false

		if _roll_buffered:
			_roll_buffered = false
			_enter_state(State.ROLL)
			return
		if _combo_buffered and next_state != -1:
			_enter_state(next_state as State)
			return

	velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * 0.65 * delta)
	_apply_gravity(delta)

	if _state_timer >= total_duration:
		if is_on_floor():
			_enter_state(State.RUN if not is_zero_approx(_get_move_axis()) else State.IDLE)
		else:
			_enter_state(State.FALL)


func _process_roll(delta: float) -> void:
	if _state_timer >= ROLL_IFRAME_DURATION and hurtbox.invincible and _post_hurt_invuln_timer <= 0.0:
		hurtbox.set_invincible(false)

	velocity.x = float(_roll_direction) * ROLL_SPEED
	_apply_gravity(delta)

	if _state_timer >= ROLL_TOTAL_DURATION:
		if is_on_floor():
			_enter_state(State.RUN if not is_zero_approx(_get_move_axis()) else State.IDLE)
		else:
			_enter_state(State.FALL)


func _process_parry(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * delta)
	_apply_gravity(delta)

	if _state_timer >= PARRY_ACTIVE_WINDOW:
		_parry_window_active = false
		weapon_visual.visible = false
		if Input.is_action_just_pressed("roll"):
			_enter_state(State.ROLL)
			return

	if _parry_succeeded and Input.is_action_just_pressed("attack"):
		_enter_state(State.ATTACK_1)
		return

	if _state_timer >= PARRY_ACTIVE_WINDOW + PARRY_RECOVERY_DURATION:
		if is_on_floor():
			_enter_state(State.RUN if not is_zero_approx(_get_move_axis()) else State.IDLE)
		else:
			_enter_state(State.FALL)


func _process_down_slam(delta: float) -> void:
	if not _down_slam_landed:
		if _state_timer < DOWN_SLAM_STARTUP and not _down_slam_hitbox_fired:
			if Input.is_action_just_pressed("roll"):
				_feint_cancel("down_slam", State.ROLL, "roll")
				return
			if Input.is_action_just_pressed("parry"):
				_feint_cancel("down_slam", State.PARRY, "parry")
				return
		elif not _down_slam_hitbox_fired:
			_down_slam_hitbox_fired = true
			var dive_dmg: int = 32 if _current_attack_critical else 16
			dive_dmg = _apply_outgoing_damage_mutations(dive_dmg)
			hitbox.activate(
				dive_dmg,
				Vector2(140.0, 120.0),
				Vector2(22.0, 24.0),
				Vector2(0.0, -8.0),
				0.04 if _current_attack_critical else 0.0,
				_current_attack_critical,
				"down_slam"
			)
			_play_player_attack_fx("down_slam_air", _current_attack_critical)
		velocity.x = _get_move_axis() * MOVE_SPEED * 0.25
		velocity.y = DOWN_SLAM_SPEED
		return

	velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * delta)
	_apply_gravity(delta)

	if Input.is_action_just_pressed("roll"):
		_enter_state(State.ROLL)
		return

	if _state_timer >= DOWN_SLAM_LAND_RECOVERY:
		_enter_state(State.RUN if not is_zero_approx(_get_move_axis()) else State.IDLE)


func _process_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, GROUND_DECEL * 0.5 * delta)
	_apply_gravity(delta)

	if _state_timer >= HURT_STUN_DURATION:
		if is_on_floor():
			_enter_state(State.IDLE)
		else:
			_enter_state(State.FALL)


func _post_move_transitions() -> void:
	if current_state == State.DOWN_SLAM and not _down_slam_landed and is_on_floor():
		_down_slam_landed = true
		_state_timer = 0.0
		hitbox.deactivate()
		weapon_visual.visible = false
		_spawn_down_slam_shockwave()
		_shake_camera(6.5, 0.18)


func _check_ground_actions(axis: float) -> bool:
	if Input.is_action_just_pressed("roll"):
		_enter_state(State.ROLL)
		return true
	if Input.is_action_just_pressed("parry"):
		_enter_state(State.PARRY)
		return true
	if Input.is_action_just_pressed("attack"):
		_enter_state(State.ATTACK_1)
		return true
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_perform_jump()
		return true
	if not is_zero_approx(axis):
		_apply_facing(1 if axis > 0.0 else -1)
	return false


func _check_air_actions() -> bool:
	if Input.is_action_just_pressed("roll"):
		_enter_state(State.ROLL)
		return true
	if Input.is_action_just_pressed("parry"):
		_enter_state(State.PARRY)
		return true
	if Input.is_action_just_pressed("attack"):
		if Input.is_action_pressed("move_down"):
			_enter_state(State.DOWN_SLAM)
		else:
			_enter_state(State.ATTACK_1)
		return true
	return false


func _perform_jump() -> void:
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	velocity.y = JUMP_VELOCITY
	_enter_state(State.JUMP)


func _try_drop_through() -> bool:
	set_collision_mask_value(ONE_WAY_LAYER_BIT, false)
	var blocked_by_solid := test_move(global_transform, Vector2(0.0, 2.0))
	if blocked_by_solid:
		set_collision_mask_value(ONE_WAY_LAYER_BIT, true)
		return false

	_drop_through_timer = DROP_THROUGH_TIME
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	position.y += 2.0
	velocity.y = maxf(velocity.y, 40.0)
	_enter_state(State.FALL)
	return true


func _apply_horizontal_movement(axis: float, delta: float, on_ground: bool) -> void:
	if not is_zero_approx(axis):
		_apply_facing(1 if axis > 0.0 else -1)
		var accel: float = GROUND_ACCEL if on_ground else AIR_ACCEL
		velocity.x = move_toward(velocity.x, axis * MOVE_SPEED, accel * delta)
	else:
		var decel: float = GROUND_DECEL if on_ground else AIR_DECEL
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)


func _apply_gravity(delta: float) -> void:
	var grav_mult: float = FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0
	velocity.y = minf(velocity.y + GRAVITY * grav_mult * delta, MAX_FALL_SPEED)


func _apply_facing(new_facing: int) -> void:
	if new_facing == 0 or new_facing == facing:
		return
	facing = new_facing
	if visuals != null:
		visuals.scale.x = float(facing)


func _enter_state(new_state: State) -> void:
	var old_state := current_state
	_exit_state(old_state)
	current_state = new_state
	_state_timer = 0.0

	match new_state:
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			var axis := _get_move_axis()
			if not is_zero_approx(axis):
				_apply_facing(1 if axis > 0.0 else -1)
			var data: Dictionary = COMBO_DATA[new_state]
			_combo_buffered = false
			_roll_buffered = false
			_attack_hitbox_fired = false
			_current_attack_critical = _consume_riposte()
			var move_tag: String = String(data["attack_type"])
			if new_state == State.ATTACK_1:
				move_tag = "jump_attack" if not is_on_floor() else "attack_1"
				_current_attack_move_tag = move_tag
			velocity.x = float(facing) * float(data["lunge"])
			var bm := get_node_or_null("/root/BossMemory")
			if bm != null:
				bm.record_player_move(move_tag)
				bm.record_player_attack_executed(move_tag)
		State.ROLL:
			var axis := _get_move_axis()
			_roll_direction = (1 if axis > 0.0 else -1) if not is_zero_approx(axis) else facing
			_apply_facing(_roll_direction)
			hurtbox.set_invincible(true)
			set_collision_mask_value(BOSS_LAYER_BIT, false)
			velocity.x = float(_roll_direction) * ROLL_SPEED
			if velocity.y > 0.0:
				velocity.y = 0.0
			var boss_node := get_tree().get_first_node_in_group("boss") as Node2D
			var bm := get_node_or_null("/root/BossMemory")
			if bm != null:
				bm.record_player_move("roll")
				if bm.has_mutation("shadow_decoy") and _shadow_decoy_cooldown_timer <= 0.0:
					_spawn_shadow_decoy()
				if boss_node != null:
					bm.notify_player_roll_started(global_position.x, boss_node.global_position.x)
		State.PARRY:
			_parry_window_active = true
			_parry_succeeded = false
			weapon_visual.visible = true
			weapon_visual.color = Color(0.35, 0.85, 1.0, 0.9)
			var bm_parry := get_node_or_null("/root/BossMemory")
			if bm_parry != null:
				bm_parry.record_player_move("parry")
		State.DOWN_SLAM:
			_down_slam_landed = false
			_down_slam_hitbox_fired = false
			_current_attack_critical = _consume_riposte()
			velocity.y = DOWN_SLAM_SPEED * 0.35
			var bm := get_node_or_null("/root/BossMemory")
			if bm != null:
				bm.record_player_move("down_slam")
				bm.record_player_attack_executed("down_slam")
			weapon_visual.visible = true
			weapon_visual.color = Color(1.0, 0.8, 0.25, 0.95) if _current_attack_critical else Color(0.5, 0.9, 1.0, 0.9)
		State.HURT:
			CombatFX.stop_node_slash(slash_vfx)
		State.DEAD:
			hurtbox.set_invincible(true)
			hitbox.deactivate()
			CombatFX.stop_node_slash(slash_vfx)
			weapon_visual.visible = false
			_hit_flash_timer = 0.0
			rally_pool = 0.0
			_rally_decay_rate = 0.0
			rally_changed.emit(0.0, health, max_health)
			var bm_dead := get_node_or_null("/root/BossMemory")
			if bm_dead != null:
				bm_dead.clear_hitstop()
			died.emit()

	if animated_sprite != null:
		var anim_name := StringName(STATE_NAMES.get(new_state, "Idle"))
		if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(anim_name):
			animated_sprite.play(anim_name)

	state_changed.emit(STATE_NAMES.get(old_state, "Unknown"), STATE_NAMES.get(new_state, "Unknown"))
	_update_visuals()


func _exit_state(old_state: State) -> void:
	match old_state:
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			hitbox.deactivate()
			weapon_visual.visible = false
			_combo_buffered = false
			_roll_buffered = false
			_current_attack_critical = false
		State.ROLL:
			var boss_node := get_tree().get_first_node_in_group("boss") as Node2D
			var bm := get_node_or_null("/root/BossMemory")
			if boss_node != null and bm != null:
				bm.notify_player_roll_ended(global_position.x, boss_node.global_position.x)
			_separate_from_overlapping_boss(boss_node)
			set_collision_mask_value(BOSS_LAYER_BIT, true)
			if _post_hurt_invuln_timer <= 0.0:
				hurtbox.set_invincible(false)
		State.PARRY:
			_parry_window_active = false
			weapon_visual.visible = false
		State.DOWN_SLAM:
			hitbox.deactivate()
			weapon_visual.visible = false
			_current_attack_critical = false


func _separate_from_overlapping_boss(boss_node: Node2D) -> void:
	if boss_node == null or not is_instance_valid(boss_node):
		return
	if boss_node.has_method("is_dead") and boss_node.is_dead():
		return
	var dx: float = global_position.x - boss_node.global_position.x
	var dy: float = absf(global_position.y - boss_node.global_position.y)
	var min_sep: float = 20.0
	if absf(dx) < min_sep and dy < 34.0:
		var push_dir: float = signf(dx)
		if is_zero_approx(push_dir):
			push_dir = float(_roll_direction)
		var push_dist: float = (min_sep - absf(dx)) + 2.0
		move_and_collide(Vector2(push_dir * push_dist, 0.0))


func _feint_cancel(feinted_move: String, target_state: State, cancel_into: String) -> void:
	hitbox.deactivate()
	CombatFX.stop_node_slash(slash_vfx)
	weapon_visual.visible = false
	_attack_hitbox_fired = false
	_down_slam_hitbox_fired = false
	_combo_buffered = false
	_roll_buffered = false
	if _current_attack_critical:
		# Refund unused riposte charge when feinting before hitbox becomes active
		riposte_ready = true
		riposte_changed.emit(true)
		_current_attack_critical = false
	CombatFX.spawn_one_shot_slash(
		get_parent(),
		global_position + Vector2(float(facing) * 14.0, -18.0),
		CombatFX.VFX_V1_PATH,
		&"hit",
		facing < 0,
		Color(0.55, 0.95, 1.0, 0.9),
		Vector2(0.75, 0.75)
	)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_FLICK_PATH, -4.0, 1.3)
	_spawn_floating_text("FEINT", Color(0.85, 0.95, 1.0, 0.9), 9)
	attack_feinted.emit(feinted_move, cancel_into)
	_enter_state(target_state)


func _on_slash_vfx_finished() -> void:
	CombatFX.stop_node_slash(slash_vfx)


func _play_player_attack_fx(atk_tag: String, is_crit: bool) -> void:
	var frames_path := CombatFX.VFX_EMBER_PATH if is_crit else CombatFX.VFX_FROST_PATH
	match atk_tag:
		"jump_attack":
			CombatFX.play_node_slash(slash_vfx, frames_path, &"slash-arc", Vector2(18.0, -20.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_SWING_PATH)
		"attack_1":
			CombatFX.play_node_slash(slash_vfx, frames_path, &"slash-diag", Vector2(18.0, -16.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_FLICK_PATH)
		"attack_2":
			CombatFX.play_node_slash(slash_vfx, frames_path, &"slash-sweep", Vector2(20.0, -14.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_SWEEP_PATH)
		"attack_3":
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_EMBER_PATH, &"slash-cross", Vector2(24.0, -16.0), Color.WHITE, Vector2(1.1, 1.1))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH)
		"down_slam_air":
			CombatFX.play_node_slash(slash_vfx, frames_path, &"slash-thrust", Vector2(0.0, 2.0), Color.WHITE, Vector2(0.95, 0.95), PI * 0.5)
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_THRUST_PATH)
		_:
			CombatFX.play_node_slash(slash_vfx, CombatFX.VFX_V1_PATH, &"slash", Vector2(18.0, -16.0))
			CombatFX.play_sfx(combat_sfx, CombatFX.SFX_SWING_PATH)


func _consume_riposte() -> bool:
	if not riposte_ready:
		return false
	riposte_ready = false
	riposte_changed.emit(false)
	return true


func _spawn_down_slam_shockwave() -> void:
	var shockwave := SHOCKWAVE_SCENE.instantiate()
	var dmg: int = 52 if _current_attack_critical else 26
	dmg = _apply_outgoing_damage_mutations(dmg)
	var kb: Vector2 = Vector2(280.0, -210.0) if _current_attack_critical else Vector2(220.0, -180.0)
	if shockwave.has_method("setup"):
		shockwave.setup(self, dmg, kb, _current_attack_critical)
	var parent_node := get_parent() if get_parent() != null else self
	shockwave.global_position = global_position
	parent_node.add_child(shockwave)
	CombatFX.stop_node_slash(slash_vfx)
	CombatFX.spawn_one_shot_slash(
		parent_node,
		global_position + Vector2(float(facing) * 6.0, -28.0),
		CombatFX.VFX_EMBER_PATH,
		&"slash-cleave",
		facing < 0,
		Color(1.0, 0.92, 0.85, 1.0) if _current_attack_critical else Color.WHITE
	)
	CombatFX.play_sfx(combat_sfx, CombatFX.SFX_CLEAVE_PATH)
	var sw_hb := shockwave.get_node_or_null("Hitbox") as Hitbox
	if sw_hb != null:
		sw_hb.hit_landed.connect(_on_shockwave_hit_landed)


func _apply_outgoing_damage_mutations(base_dmg: int) -> int:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null and bm.has_mutation("glass_cannon"):
		return int(round(float(base_dmg) * 1.35))
	return base_dmg


func _spawn_shadow_decoy() -> void:
	if SHADOW_DECOY_SCENE == null or not is_inside_tree():
		return
	_shadow_decoy_cooldown_timer = SHADOW_DECOY_COOLDOWN
	var decoy := SHADOW_DECOY_SCENE.instantiate()
	if decoy.has_method("setup"):
		decoy.setup(facing)
	var parent_node := get_parent() if get_parent() != null else self
	decoy.global_position = global_position
	parent_node.add_child(decoy)
	_spawn_floating_text("DECOY!", Color(0.65, 0.45, 1.0, 1.0), 10)


func recover_rally_on_hit(is_heavy_hit: bool = false) -> int:
	if current_state == State.DEAD or health <= 0 or rally_pool <= 0.0:
		return 0
	var max_recoverable: float = float(maxi(max_health - health, 0))
	if max_recoverable <= 0.0:
		rally_pool = 0.0
		_rally_decay_rate = 0.0
		rally_changed.emit(0.0, health, max_health)
		return 0

	var target_amount: float = RALLY_RECOVER_HEAVY if is_heavy_hit else RALLY_RECOVER_LIGHT
	var recoverable_float: float = minf(rally_pool, minf(target_amount, max_recoverable))
	var recovered_hp: int = int(floor(recoverable_float))
	if recovered_hp <= 0 and recoverable_float >= 0.5 and max_recoverable >= 1.0:
		recovered_hp = 1
	if recovered_hp <= 0:
		return 0

	rally_pool = maxf(rally_pool - float(recovered_hp), 0.0)
	health = mini(health + recovered_hp, max_health)
	rally_pool = minf(rally_pool, float(maxi(max_health - health, 0)))
	if rally_pool <= 0.0:
		_rally_decay_rate = 0.0

	_rally_flash_timer = 0.12
	health_changed.emit(health, max_health)
	rally_changed.emit(rally_pool, health, max_health)
	_spawn_floating_text("+%d" % recovered_hp, Color(1.0, 0.72, 0.25, 1.0), 10)
	return recovered_hp


func _on_shockwave_hit_landed(_hurtbox: Hurtbox) -> void:
	if current_state != State.DEAD:
		recover_rally_on_hit(true)


func _on_hitbox_hit_landed(target_hurtbox: Hurtbox) -> void:
	if current_state == State.DEAD:
		return
	var spark_pos: Vector2 = global_position + Vector2(float(facing) * 24.0, -18.0)
	if target_hurtbox != null and is_instance_valid(target_hurtbox):
		spark_pos = spark_pos.lerp(target_hurtbox.global_position, 0.55)
	CombatFX.spawn_one_shot_slash(
		get_parent(),
		spark_pos,
		CombatFX.VFX_V1_PATH,
		&"hit",
		facing < 0,
		Color(1.0, 0.9, 0.45, 1.0) if _current_attack_critical else Color.WHITE
	)
	var is_heavy: bool = (current_state in [State.ATTACK_3, State.DOWN_SLAM]) or (hitbox.attack_type in ["attack_3", "down_slam"])
	recover_rally_on_hit(is_heavy)

	var bm := get_node_or_null("/root/BossMemory")
	if bm != null and bm.has_mutation("vampiric_rhythm") and (current_state == State.ATTACK_3 or hitbox.attack_type == "attack_3"):
		var prev_hp := health
		health = mini(health + 12, max_health)
		var healed := health - prev_hp
		if rally_pool > 0.0:
			rally_pool = minf(rally_pool, float(maxi(max_health - health, 0)))
			if rally_pool <= 0.0:
				_rally_decay_rate = 0.0
			rally_changed.emit(rally_pool, health, max_health)
		health_changed.emit(health, max_health)
		if healed > 0:
			_spawn_floating_text("+%d HP" % healed, Color(0.3, 1.0, 0.45, 1.0), 11)
	if current_state in COMBO_DATA:
		var data: Dictionary = COMBO_DATA[current_state]
		var intensity: float = data["shake_intensity"]
		var dur: float = data["shake_duration"]
		if _current_attack_critical:
			intensity *= 1.6
			dur *= 1.4
		_shake_camera(intensity, dur)


func _on_hurtbox_hit_received(incoming_hitbox: Hitbox) -> void:
	if current_state == State.DEAD:
		return

	if current_state == State.PARRY and _parry_window_active:
		_parry_succeeded = true
		_parry_window_active = false
		riposte_ready = true
		riposte_changed.emit(true)
		parried_hit.emit(incoming_hitbox)
		var bm := get_node_or_null("/root/BossMemory")
		if bm != null:
			bm.record_parry_success()
		if not (incoming_hitbox.attack_type in ["dark_projectile", "soul_bolt", "summon_circle"]) and incoming_hitbox.owner_body != null and incoming_hitbox.owner_body.has_method("on_parried"):
			incoming_hitbox.owner_body.on_parried()
		_spawn_floating_text("PARRY!", Color(0.35, 0.95, 1.0, 1.0), 12)
		CombatFX.spawn_one_shot_slash(
			get_parent(),
			global_position + Vector2(float(facing) * 16.0, -18.0),
			CombatFX.VFX_V1_PATH,
			&"hit",
			facing < 0,
			Color(0.45, 0.95, 1.0, 1.0),
			Vector2(1.15, 1.15)
		)
		CombatFX.play_sfx(combat_sfx, CombatFX.SFX_FLICK_PATH, -1.0, 1.45)
		_trigger_hitstop(PARRY_HITSTOP_DURATION, PARRY_HITSTOP_TIME_SCALE)
		_shake_camera(4.5, 0.12)
		weapon_visual.visible = true
		weapon_visual.color = Color(1.0, 0.9, 0.2, 1.0)
		_update_visuals()
		return

	if hurtbox.invincible:
		return

	var incoming_dmg: int = incoming_hitbox.damage
	var bm_dmg := get_node_or_null("/root/BossMemory")
	if bm_dmg != null and bm_dmg.has_mutation("glass_cannon"):
		incoming_dmg = int(round(float(incoming_dmg) * 1.35))

	_hit_flash_timer = 0.1
	_spawn_floating_text(str(incoming_dmg), Color(1.0, 0.32, 0.32, 1.0), 11)
	var prev_hp := health
	health = maxi(health - incoming_dmg, 0)
	var lost_hp := prev_hp - health
	health_changed.emit(health, max_health)
	if health > 0 and lost_hp > 0:
		rally_pool = minf(rally_pool + float(lost_hp), float(maxi(max_health - health, 0)))
		_rally_decay_rate = rally_pool / RALLY_DURATION
		rally_changed.emit(rally_pool, health, max_health)
	elif health <= 0:
		rally_pool = 0.0
		_rally_decay_rate = 0.0
		rally_changed.emit(0.0, health, max_health)
	velocity = incoming_hitbox.get_directional_knockback(self)
	_shake_camera(5.0, 0.14)

	if health <= 0:
		_enter_state(State.DEAD)
	else:
		_post_hurt_invuln_timer = POST_HURT_IFRAMES
		hurtbox.set_invincible(true)
		_enter_state(State.HURT)


func _trigger_hitstop(duration: float, scale: float) -> void:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.trigger_hitstop(duration, scale)
		return
	_hitstop_token += 1
	var my_token := _hitstop_token
	Engine.time_scale = scale
	var timer := get_tree().create_timer(duration, true, false, true)
	await timer.timeout
	if is_inside_tree() and _hitstop_token == my_token:
		Engine.time_scale = 1.0


func _spawn_floating_text(text_val: String, color: Color, font_size: int = 11) -> void:
	if FLOATING_NUMBER_SCENE == null or not is_inside_tree():
		return
	var fn := FLOATING_NUMBER_SCENE.instantiate()
	if fn.has_method("setup"):
		fn.setup(text_val, color, font_size)
	var parent_node := get_parent() if get_parent() != null else self
	fn.global_position = global_position + Vector2(0.0, -34.0)
	parent_node.add_child(fn)


func _shake_camera(intensity: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _update_visuals() -> void:
	if animated_sprite == null:
		return

	var tint := Color.WHITE
	match current_state:
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			if _current_attack_critical:
				tint = Color(1.2, 1.0, 0.55, 1.0)
		State.ROLL:
			tint = Color(0.8, 0.95, 1.0, 0.55 if hurtbox.invincible else 0.9)
		State.PARRY:
			tint = Color(1.15, 1.05, 0.55, 1.0) if _parry_succeeded else Color(0.65, 0.95, 1.1, 1.0)
		State.DOWN_SLAM:
			tint = Color(1.1, 0.75, 0.75, 1.0)
		State.HURT:
			tint = Color(1.25, 0.45, 0.45, 1.0)
		State.DEAD:
			tint = Color(0.75, 0.65, 0.65, 0.85)

	if riposte_ready and current_state in [State.IDLE, State.RUN, State.JUMP, State.FALL]:
		tint = Color(1.15, 1.05, 0.65, 1.0)

	if _post_hurt_invuln_timer > 0.0 and current_state != State.HURT and current_state != State.DEAD:
		tint.a = 0.55 if int(Time.get_ticks_msec() / 50) % 2 == 0 else 1.0

	if _hit_flash_timer > 0.0:
		tint = Color(2.2, 1.4, 1.4, 1.0)
	elif _rally_flash_timer > 0.0:
		tint = Color(1.25, 1.15, 0.75, 1.0)

	animated_sprite.modulate = tint

	if state_label != null:
		var suffix := " [RIPOSTE]" if riposte_ready else ""
		if current_state == State.ROLL and hurtbox.invincible:
			suffix += " [i]"
		state_label.text = get_state_name() + suffix
