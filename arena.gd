extends Node2D
## 1v1 Arena controller: connects Player, NightBorne boss, and GameHUD across rounds.

@onready var player: Node2D = get_node_or_null("Player")
@onready var boss: Node2D = get_node_or_null("NightBorne")
@onready var camera: ArenaCamera2D = $ArenaCamera2D
@onready var hud: GameHUD = get_node_or_null("HUD") as GameHUD

var _match_over: bool = false
var _advancing_round: bool = false


func _ready() -> void:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()

	if camera != null:
		if player != null:
			camera.set_target(player)
		if boss != null:
			camera.set_secondary_target(boss)

	if player != null:
		if player.has_signal("state_changed"):
			player.state_changed.connect(_on_player_state_changed)
		if player.has_signal("riposte_changed"):
			player.riposte_changed.connect(_on_riposte_changed)
		if player.has_signal("health_changed"):
			player.health_changed.connect(_on_health_changed)
		if player.has_signal("rally_changed"):
			player.rally_changed.connect(_on_rally_changed)
		if player.has_signal("died"):
			player.died.connect(_on_player_died)

	if boss != null:
		if boss.has_signal("health_changed"):
			boss.health_changed.connect(_on_boss_health_changed)
		if boss.has_signal("baited"):
			boss.baited.connect(_on_boss_baited)
		if boss.has_signal("bait_punished"):
			boss.bait_punished.connect(_on_boss_bait_punished)
		if boss.has_signal("memory_shatter_applied"):
			boss.memory_shatter_applied.connect(_on_boss_memory_shattered)
		if boss.has_signal("phase_shift_triggered"):
			boss.phase_shift_triggered.connect(_on_boss_phase_shift_triggered)
		if boss.has_signal("died"):
			boss.died.connect(_on_boss_died)

	if hud != null and hud.has_signal("mutation_chosen"):
		hud.mutation_chosen.connect(_on_mutation_chosen)

	_sync_hud()


func _exit_tree() -> void:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()
	elif Engine.time_scale != 1.0:
		Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if _advancing_round or (hud != null and hud.is_draft_active()):
		return
	if _match_over and event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_R:
			_advancing_round = true
			var bm := get_node_or_null("/root/BossMemory")
			if bm != null:
				bm.start_new_round_metrics()
			get_tree().reload_current_scene()


func _on_player_state_changed(_old_state: String, _new_state: String) -> void:
	_sync_player_hud()


func _on_riposte_changed(_ready_flag: bool) -> void:
	_sync_player_hud()


func _on_health_changed(_hp: int, _max_hp: int) -> void:
	_sync_player_hud()


func _on_rally_changed(rally_pool_val: float, hp_val: int, max_hp_val: int) -> void:
	if hud != null:
		hud.update_player_rally(rally_pool_val, hp_val, max_hp_val)


func _on_boss_health_changed(_hp: int, _max_hp: int) -> void:
	_sync_boss_hud()


func _on_boss_baited(_evaded_move: String, _cancel_into: String) -> void:
	if hud != null:
		hud.show_combat_callout("BAITED!", Color(1.0, 0.95, 0.25, 1.0), 0.85)


func _on_boss_bait_punished(damage: int) -> void:
	if hud != null:
		hud.show_combat_callout("BAITED! %d!" % damage, Color(1.0, 0.82, 0.2, 1.0), 0.75)


func _on_boss_memory_shattered(suppressed_kind: String, suppressed_key: String) -> void:
	if hud != null:
		hud.show_memory_shatter(suppressed_kind, suppressed_key)


func _on_boss_phase_shift_triggered(adapted_move: String) -> void:
	if hud != null:
		hud.show_phase_adaptation(adapted_move)


func _on_player_died() -> void:
	_match_over = true
	if hud != null:
		hud.show_outcome("DEFEATED - Press R to Retry", Color(1.0, 0.35, 0.35, 1.0))


func _on_boss_died() -> void:
	_match_over = true
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()
	else:
		Engine.time_scale = 1.0
	if hud != null:
		var next_round: int = int(bm.get("round_number")) if bm != null else 2
		hud.refresh_memory_display(false)
		hud.show_outcome("LICH KING SLAIN! - Advancing to Round %d" % next_round, Color(1.0, 0.88, 0.35, 1.0))
		if hud.outcome_label != null:
			hud.outcome_label.position.y = 84.0
		if bm != null and bm.has_method("roll_mutation_draft"):
			var draft: Array[Dictionary] = bm.roll_mutation_draft(2)
			hud.show_mutation_draft(draft)


func _on_mutation_chosen(_mutation_id: String) -> void:
	if _advancing_round:
		return
	_advancing_round = true
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.start_new_round_metrics()
	else:
		Engine.time_scale = 1.0
	if is_inside_tree() and get_tree().current_scene != null:
		get_tree().reload_current_scene()


func _sync_hud() -> void:
	if hud == null:
		return
	hud.refresh_memory_display(true)
	_sync_player_hud()
	_sync_boss_hud()


func _sync_player_hud() -> void:
	if hud == null or player == null:
		return
	var hp_val: int = int(player.get("health")) if "health" in player else 100
	var max_hp_val: int = int(player.get("max_health")) if "max_health" in player else 100
	var state_name: String = player.get_state_name() if player.has_method("get_state_name") else "?"
	var riposte: bool = player.get("riposte_ready") == true
	var rally_val: float = float(player.get("rally_pool")) if "rally_pool" in player else 0.0
	hud.update_player_health(hp_val, max_hp_val)
	hud.update_player_rally(rally_val, hp_val, max_hp_val)
	hud.update_player_state(state_name, riposte)


func _sync_boss_hud() -> void:
	if hud == null or boss == null:
		return
	var b_hp: int = int(boss.get("health")) if "health" in boss else 0
	var b_max: int = int(boss.get("max_health")) if "max_health" in boss else 180
	hud.update_boss_health(b_hp, b_max)
