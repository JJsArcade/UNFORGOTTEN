extends Node
## Cross-round boss learning memory singleton (Autoload: BossMemory).
## Persists move-usage history, transition predictions, dodged_moves, and adaptations to user://boss_memory.json.

signal round_finalized(new_round: int, newly_added: Array[String], active_adaptations: Array[String])
signal metrics_updated(round_metrics: Dictionary)
signal move_recorded(move_name: String)
signal memory_shattered
signal mutation_selected(mutation_id: String)
signal memory_reset

const SAVE_PATH: String = "user://boss_memory.json"
const BGM_STREAM_PATH: String = "res://assets/audio/Pixel_4.ogg"
const ROLL_BEHIND_WINDOW: float = 1.2
const MAX_ADAPTATIONS_PER_ROUND: int = 2
const MAX_DODGED_PER_ROUND: int = 2
const METRIC_THRESHOLD: int = 2
const OVERUSE_SHARE_THRESHOLD: float = 0.28
const OVERUSE_COUNT_THRESHOLD: int = 6
const OVERUSE_MIN_COUNT: int = 2
const SHATTER_ATTACK_TYPES: Array[String] = ["attack_1", "attack_2", "attack_3", "down_slam", "jump_attack"]

const MUTATION_CATALOG: Dictionary = {
	"glass_cannon": {
		"id": "glass_cannon",
		"name": "Glass Cannon",
		"description": "+35% player melee damage, +35% incoming player damage",
	},
	"vampiric_rhythm": {
		"id": "vampiric_rhythm",
		"name": "Vampiric Rhythm",
		"description": "attack_3 restores 12 HP (clamped to max HP)",
	},
	"shadow_decoy": {
		"id": "shadow_decoy",
		"name": "Shadow Decoy",
		"description": "Rolling leaves a decoy every 8.0s that misdirects boss tracking",
	},
	"forgotten_technique": {
		"id": "forgotten_technique",
		"name": "Forgotten Technique",
		"description": "Removes 1 dodged move for the run; Boss gains +15% speed",
	},
}

var round_number: int = 1
var dodged_moves: Array[String] = []
var temp_dodged_moves: Array[String] = []
var last_round_new_dodged_moves: Array[String] = []
var active_adaptations: Array[String] = []
var active_mutations: Array[String] = []
var suppressed_dodges: Array[String] = []
var suppressed_adaptations: Array[String] = []
var round_move_counts: Dictionary = {}
var total_move_counts: Dictionary = {}
var transition_counts: Dictionary = {}
var round_metrics: Dictionary = {}
var shatter_sequence: Array[String] = []
var last_shatter_sequence: Array[String] = []
var killing_blow: String = ""

var _last_recorded_move: String = ""
var _roll_active: bool = false
var _roll_start_side: float = 0.0
var _roll_behind_timer: float = 0.0
var _round_finalized: bool = false
var _hitstop_end_usec: int = 0
var _hitstop_token: int = 0
var _bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_memory()
	_ensure_bgm_player()


func _exit_tree() -> void:
	clear_hitstop()
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null


func _process(delta: float) -> void:
	if _hitstop_end_usec > 0 and Time.get_ticks_usec() >= _hitstop_end_usec:
		clear_hitstop()
	if _roll_behind_timer > 0.0:
		_roll_behind_timer = maxf(_roll_behind_timer - delta, 0.0)


func trigger_hitstop(duration: float, scale: float = 0.05) -> void:
	if duration <= 0.0:
		return
	_hitstop_token += 1
	var my_token := _hitstop_token
	Engine.time_scale = clampf(scale, 0.01, 1.0)
	var target_usec := Time.get_ticks_usec() + int(duration * 1_000_000.0)
	_hitstop_end_usec = maxi(_hitstop_end_usec, target_usec)
	if is_inside_tree():
		var timer := get_tree().create_timer(duration, true, false, true)
		timer.timeout.connect(func():
			if _hitstop_token == my_token:
				clear_hitstop()
		)


func clear_hitstop() -> void:
	_hitstop_token += 1
	_hitstop_end_usec = 0
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0


func _ensure_bgm_player() -> void:
	if _bgm_player != null:
		return
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	var stream: AudioStream = load(BGM_STREAM_PATH)
	if stream == null:
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "PersistentBGMPlayer"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	if "loop" in stream:
		stream.set("loop", true)
	_bgm_player.stream = stream
	_bgm_player.volume_db = -8.0
	_bgm_player.finished.connect(func():
		if _bgm_player != null and _bgm_player.stream != null:
			_bgm_player.play()
	)
	add_child(_bgm_player)
	_bgm_player.play()


func get_bgm_player() -> AudioStreamPlayer:
	return _bgm_player


func start_new_round_metrics() -> void:
	clear_hitstop()
	_round_finalized = false
	var empty_hits: Array[String] = []
	round_metrics = {
		"roll_behind_count": 0,
		"combo_finisher_hits": 0,
		"air_slam_hits": 0,
		"parry_success_count": 0,
		"last_three_hits": empty_hits,
	}
	round_move_counts.clear()
	temp_dodged_moves.clear()
	suppressed_dodges.clear()
	suppressed_adaptations.clear()
	shatter_sequence.clear()
	last_shatter_sequence.clear()
	killing_blow = ""
	_last_recorded_move = ""
	_roll_active = false
	_roll_start_side = 0.0
	_roll_behind_timer = 0.0
	metrics_updated.emit(round_metrics)


func save_memory() -> bool:
	var payload := {
		"round_number": round_number,
		"dodged_moves": dodged_moves,
		"last_round_new_dodged_moves": last_round_new_dodged_moves,
		"active_adaptations": active_adaptations,
		"active_mutations": active_mutations,
		"round_move_counts": round_move_counts,
		"total_move_counts": total_move_counts,
		"transition_counts": transition_counts,
		"round_metrics": round_metrics,
		"killing_blow": killing_blow,
	}
	var json_text := JSON.stringify(payload, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("BossMemory: Failed to open %s for writing (err %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_memory() -> void:
	start_new_round_metrics()
	round_number = 1
	dodged_moves.clear()
	last_round_new_dodged_moves.clear()
	active_adaptations.clear()
	active_mutations.clear()
	total_move_counts.clear()
	transition_counts.clear()

	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("BossMemory: Could not open %s for reading; using defaults." % SAVE_PATH)
		return
	var raw_text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed == null or not (parsed is Dictionary):
		push_warning("BossMemory: Malformed JSON in %s; resetting to defaults." % SAVE_PATH)
		return

	var data: Dictionary = parsed
	round_number = maxi(int(data.get("round_number", 1)), 1)

	dodged_moves = _parse_string_array(data.get("dodged_moves", []))
	last_round_new_dodged_moves = _parse_string_array(data.get("last_round_new_dodged_moves", []))
	active_adaptations = _parse_string_array(data.get("active_adaptations", []))
	active_mutations = _parse_string_array(data.get("active_mutations", []))

	round_move_counts = _parse_int_dict(data.get("round_move_counts", {}))
	total_move_counts = _parse_int_dict(data.get("total_move_counts", {}))

	var raw_trans: Variant = data.get("transition_counts", {})
	if raw_trans is Dictionary:
		for prev_key in (raw_trans as Dictionary).keys():
			var inner: Variant = raw_trans[prev_key]
			if inner is Dictionary:
				transition_counts[str(prev_key)] = _parse_int_dict(inner)

	var raw_metrics: Variant = data.get("round_metrics", {})
	if raw_metrics is Dictionary:
		var m: Dictionary = raw_metrics
		round_metrics["roll_behind_count"] = maxi(int(m.get("roll_behind_count", 0)), 0)
		round_metrics["combo_finisher_hits"] = maxi(int(m.get("combo_finisher_hits", 0)), 0)
		round_metrics["air_slam_hits"] = maxi(int(m.get("air_slam_hits", 0)), 0)
		round_metrics["parry_success_count"] = maxi(int(m.get("parry_success_count", 0)), 0)

		var loaded_hits := _parse_string_array(m.get("last_three_hits", []), false)
		while loaded_hits.size() > 3:
			loaded_hits.pop_front()
		round_metrics["last_three_hits"] = loaded_hits

	killing_blow = str(data.get("killing_blow", ""))


func _parse_string_array(raw: Variant, deduplicate: bool = true) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		for item in raw:
			var s := str(item)
			if s.is_empty():
				continue
			if deduplicate and s in result:
				continue
			result.append(s)
	return result


func _parse_int_dict(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		for k in (raw as Dictionary).keys():
			var val := maxi(int(raw[k]), 0)
			if val > 0:
				result[str(k)] = val
	return result


func reset_memory() -> void:
	clear_hitstop()
	_round_finalized = false
	round_number = 1
	dodged_moves.clear()
	last_round_new_dodged_moves.clear()
	active_adaptations.clear()
	active_mutations.clear()
	total_move_counts.clear()
	transition_counts.clear()
	start_new_round_metrics()
	save_memory()
	memory_reset.emit()


func has_mutation(mutation_id: String) -> bool:
	return mutation_id in active_mutations


func get_mutation_info(mutation_id: String) -> Dictionary:
	return MUTATION_CATALOG.get(mutation_id, {}).duplicate()


func roll_mutation_draft(count: int = 2) -> Array[Dictionary]:
	var unowned: Array[String] = []
	var owned: Array[String] = []
	for key in MUTATION_CATALOG.keys():
		var k := str(key)
		if k in active_mutations:
			owned.append(k)
		else:
			unowned.append(k)

	unowned.shuffle()
	owned.shuffle()

	var picked_ids: Array[String] = []
	for k in unowned:
		if picked_ids.size() >= count:
			break
		picked_ids.append(k)
	for k in owned:
		if picked_ids.size() >= count:
			break
		picked_ids.append(k)

	var draft: Array[Dictionary] = []
	for k in picked_ids:
		draft.append(MUTATION_CATALOG[k].duplicate())
	return draft


func apply_mutation(mutation_id: String) -> void:
	clear_hitstop()
	if not MUTATION_CATALOG.has(mutation_id):
		return
	if not (mutation_id in active_mutations):
		active_mutations.append(mutation_id)
	if mutation_id == "forgotten_technique" and not dodged_moves.is_empty():
		var removed_move: String = str(dodged_moves.pop_back())
		suppressed_dodges.erase(removed_move)
		last_round_new_dodged_moves.erase(removed_move)
	save_memory()
	mutation_selected.emit(mutation_id)


func is_move_dodged(move_name: String) -> bool:
	return ((move_name in dodged_moves) or (move_name in temp_dodged_moves)) and not (move_name in suppressed_dodges)


func add_temp_dodged_move(move_name: String) -> bool:
	var clean_move := move_name.strip_edges()
	if clean_move.is_empty():
		return false
	if not (clean_move in temp_dodged_moves):
		temp_dodged_moves.append(clean_move)
	return true


func get_most_used_round_move(skip_already_dodged: bool = true) -> String:
	var best_unlearned: String = ""
	var best_unlearned_count: int = 0
	var best_overall: String = ""
	var best_overall_count: int = 0

	for move_key in round_move_counts.keys():
		var m_name := str(move_key).strip_edges()
		if m_name.is_empty():
			continue
		var count: int = int(round_move_counts[move_key])
		if count <= 0:
			continue
		if count > best_overall_count or (count == best_overall_count and (best_overall.is_empty() or m_name < best_overall)):
			best_overall_count = count
			best_overall = m_name
		if skip_already_dodged and not is_move_dodged(m_name):
			if count > best_unlearned_count or (count == best_unlearned_count and (best_unlearned.is_empty() or m_name < best_unlearned)):
				best_unlearned_count = count
				best_unlearned = m_name

	if skip_already_dodged and not best_unlearned.is_empty():
		return best_unlearned
	return best_overall


func get_effective_adaptations() -> Array[String]:
	var result: Array[String] = []
	for key in active_adaptations:
		if not (key in suppressed_adaptations):
			result.append(key)
	return result


func suppress_one_learned_counter() -> Dictionary:
	for move_name in dodged_moves:
		if not (move_name in suppressed_dodges):
			suppressed_dodges.append(move_name)
			return {"kind": "dodge", "key": move_name}
	for move_name in temp_dodged_moves:
		if not (move_name in suppressed_dodges):
			suppressed_dodges.append(move_name)
			return {"kind": "dodge", "key": move_name}
	for adapt_key in active_adaptations:
		if not (adapt_key in suppressed_adaptations):
			suppressed_adaptations.append(adapt_key)
			return {"kind": "adaptation", "key": adapt_key}
	return {"kind": "none", "key": ""}


func record_player_move(move_name: String) -> void:
	var clean_move := move_name.strip_edges()
	if clean_move.is_empty():
		return

	round_move_counts[clean_move] = int(round_move_counts.get(clean_move, 0)) + 1
	total_move_counts[clean_move] = int(total_move_counts.get(clean_move, 0)) + 1

	if not _last_recorded_move.is_empty():
		var follow_ups: Dictionary = transition_counts.get(_last_recorded_move, {})
		follow_ups[clean_move] = int(follow_ups.get(clean_move, 0)) + 1
		transition_counts[_last_recorded_move] = follow_ups

	_last_recorded_move = clean_move
	move_recorded.emit(clean_move)


func predict_next_move(prev_move: String = "") -> Dictionary:
	var key := prev_move if not prev_move.is_empty() else _last_recorded_move
	if key.is_empty() or not transition_counts.has(key):
		return {"move": "", "confidence": 0.0, "count": 0}

	var follow_ups: Dictionary = transition_counts[key]
	var total: int = 0
	var best_move: String = ""
	var best_count: int = 0
	for next_move in follow_ups.keys():
		var c: int = int(follow_ups[next_move])
		total += c
		if c > best_count:
			best_count = c
			best_move = str(next_move)

	if total <= 0 or best_move.is_empty():
		return {"move": "", "confidence": 0.0, "count": 0}

	return {
		"move": best_move,
		"confidence": float(best_count) / float(total),
		"count": best_count,
	}


func notify_player_roll_started(player_x: float, boss_x: float) -> void:
	var side := signf(player_x - boss_x)
	if is_zero_approx(side):
		side = 1.0
	_roll_start_side = side
	_roll_active = true


func notify_player_roll_ended(player_x: float, boss_x: float) -> void:
	if not _roll_active:
		return
	_roll_active = false
	var end_side := signf(player_x - boss_x)
	if not is_zero_approx(end_side) and end_side == -_roll_start_side:
		_roll_behind_timer = ROLL_BEHIND_WINDOW


func record_player_attack_executed(_attack_type: String) -> void:
	if _roll_behind_timer > 0.0:
		round_metrics["roll_behind_count"] = int(round_metrics.get("roll_behind_count", 0)) + 1
		_roll_behind_timer = 0.0
		metrics_updated.emit(round_metrics)


func record_parry_success() -> void:
	round_metrics["parry_success_count"] = int(round_metrics.get("parry_success_count", 0)) + 1
	metrics_updated.emit(round_metrics)


func record_boss_hit(attack_type: String, is_airborne: bool = false, is_lethal: bool = false) -> void:
	var clean_type := attack_type if not attack_type.is_empty() else "attack"

	var hits: Array[String] = []
	var existing: Variant = round_metrics.get("last_three_hits", [])
	if existing is Array:
		for item in existing:
			hits.append(str(item))
	hits.append(clean_type)
	while hits.size() > 3:
		hits.pop_front()
	round_metrics["last_three_hits"] = hits

	if clean_type == "attack_3":
		round_metrics["combo_finisher_hits"] = int(round_metrics.get("combo_finisher_hits", 0)) + 1

	if clean_type == "down_slam" or clean_type == "shockwave" or is_airborne:
		round_metrics["air_slam_hits"] = int(round_metrics.get("air_slam_hits", 0)) + 1

	if _roll_behind_timer > 0.0:
		round_metrics["roll_behind_count"] = int(round_metrics.get("roll_behind_count", 0)) + 1
		_roll_behind_timer = 0.0

	if is_lethal:
		killing_blow = clean_type

	var triggered_shatter := false
	if clean_type in SHATTER_ATTACK_TYPES:
		shatter_sequence.append(clean_type)
		while shatter_sequence.size() > 3:
			shatter_sequence.pop_front()
		if shatter_sequence.size() == 3:
			var a := shatter_sequence[0]
			var b := shatter_sequence[1]
			var c := shatter_sequence[2]
			if a != b and b != c and a != c:
				last_shatter_sequence = shatter_sequence.duplicate()
				shatter_sequence.clear()
				triggered_shatter = true

	metrics_updated.emit(round_metrics)
	if triggered_shatter:
		memory_shattered.emit()


func get_shatter_progress() -> int:
	return shatter_sequence.size()


func get_shatter_sequence() -> Array[String]:
	return shatter_sequence.duplicate()


func finalize_round() -> Array[String]:
	if _round_finalized:
		return []
	_round_finalized = true

	# 1. Identify overused moves in round_move_counts to add to dodged_moves
	var total_moves: int = 0
	for k in round_move_counts.keys():
		total_moves += int(round_move_counts[k])

	var dodge_candidates: Array[Dictionary] = []
	for move_key in round_move_counts.keys():
		var m_name := str(move_key)
		if m_name in dodged_moves:
			continue
		var count: int = int(round_move_counts[move_key])
		var share: float = float(count) / float(maxi(total_moves, 1))
		if count >= OVERUSE_COUNT_THRESHOLD or (count >= OVERUSE_MIN_COUNT and share >= OVERUSE_SHARE_THRESHOLD):
			dodge_candidates.append({"move": m_name, "count": count, "share": share})

	dodge_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["count"]) != int(b["count"]):
			return int(a["count"]) > int(b["count"])
		return float(a["share"]) > float(b["share"])
	)

	var newly_dodged: Array[String] = []
	for entry in dodge_candidates:
		if newly_dodged.size() >= MAX_DODGED_PER_ROUND:
			break
		var m_name := str(entry["move"])
		if not (m_name in dodged_moves):
			dodged_moves.append(m_name)
			newly_dodged.append(m_name)
	last_round_new_dodged_moves = newly_dodged

	# 2. Identify non-dodge behavioral adaptations
	var candidates: Array[Dictionary] = []

	var roll_count := int(round_metrics.get("roll_behind_count", 0))
	var combo_count := int(round_metrics.get("combo_finisher_hits", 0))
	var air_count := int(round_metrics.get("air_slam_hits", 0))
	var parry_count := int(round_metrics.get("parry_success_count", 0))

	if roll_count >= METRIC_THRESHOLD:
		candidates.append({"key": "anti_roll_behind", "score": roll_count * 10})
	if combo_count >= METRIC_THRESHOLD or killing_blow == "attack_3":
		var score := combo_count * 10 + (15 if killing_blow == "attack_3" else 0)
		candidates.append({"key": "anti_combo_finisher", "score": score})
	if air_count >= METRIC_THRESHOLD or killing_blow in ["down_slam", "shockwave"]:
		var score := air_count * 10 + (15 if killing_blow in ["down_slam", "shockwave"] else 0)
		candidates.append({"key": "anti_air_slam", "score": score})
	if parry_count >= METRIC_THRESHOLD:
		candidates.append({"key": "anti_parry", "score": parry_count * 10})

	if candidates.is_empty() and not killing_blow.is_empty():
		match killing_blow:
			"attack_3":
				candidates.append({"key": "anti_combo_finisher", "score": 10})
			"down_slam", "shockwave":
				candidates.append({"key": "anti_air_slam", "score": 10})
			_:
				candidates.append({"key": "guard_breaker", "score": 5})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)

	var newly_added: Array[String] = []
	for entry in candidates:
		if newly_added.size() >= MAX_ADAPTATIONS_PER_ROUND:
			break
		var key := str(entry["key"])
		if not (key in active_adaptations):
			active_adaptations.append(key)
			newly_added.append(key)

	round_move_counts.clear()
	_last_recorded_move = ""
	round_number += 1
	save_memory()
	round_finalized.emit(round_number, newly_added, active_adaptations)
	return newly_added
