class_name GameHUD
extends CanvasLayer
## Phase 4 HUD: player/boss health bars, Round label, adaptation banner, outcome prompt, and Reset Memory.

signal reset_memory_requested
signal mutation_chosen(mutation_id: String)

const ADAPTATION_LABELS: Dictionary = {
	"anti_roll_behind": "Backstab Punish",
	"roll_behind": "Backstab Punish",
	"anti_combo_finisher": "Finisher Counter-Armor",
	"combo_finisher": "Finisher Counter-Armor",
	"anti_air_slam": "Anti-Air / Dark Bolt",
	"air_slam": "Anti-Air / Dark Bolt",
	"anti_parry": "Delayed Feint Heavy",
	"parry_success": "Delayed Feint Heavy",
	"guard_breaker": "Guard Breaker",
}

const MOVE_LABELS: Dictionary = {
	"attack_1": "Light Slash (attack_1)",
	"attack_2": "Sweep Slash (attack_2)",
	"attack_3": "Heavy Finisher (attack_3)",
	"down_slam": "Down Slam (down_slam)",
	"jump_attack": "Air Slash (jump_attack)",
	"roll": "Dodge Roll (roll)",
	"parry": "Parry (parry)",
}

const SHORT_MOVE_LABELS: Dictionary = {
	"attack_1": "Slash",
	"attack_2": "Sweep",
	"attack_3": "Heavy",
	"down_slam": "Slam",
	"jump_attack": "Air",
	"roll": "Roll",
	"parry": "Parry",
}

const SHORT_TRAIT_LABELS: Dictionary = {
	"anti_roll_behind": "Backstab",
	"roll_behind": "Backstab",
	"anti_combo_finisher": "Armor",
	"combo_finisher": "Armor",
	"anti_air_slam": "Anti-Air",
	"air_slam": "Anti-Air",
	"anti_parry": "Feint",
	"parry_success": "Feint",
	"guard_breaker": "Breaker",
}

const SHORT_MUTATION_LABELS: Dictionary = {
	"glass_cannon": "Glass",
	"vampiric_rhythm": "Vamp",
	"shadow_decoy": "Decoy",
	"forgotten_technique": "Forget",
}

const DODGE_ICON_PATH: String = "res://toxic_dark_ui_pack_v2/icons_16x16/icon_45_skill_slash.png"
const PHASE_SHIFT_ICON_PATH: String = "res://toxic_dark_ui_pack_v2/icons_16x16/icon_50_status_curse_eye.png"

const TRAIT_ICON_PATHS: Dictionary = {
	"anti_roll_behind": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_20_buckler_shield.png",
	"anti_combo_finisher": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_56_skill_ward.png",
	"anti_air_slam": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_48_skill_lightning.png",
	"anti_parry": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_04_cursed_sword.png",
	"guard_breaker": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_07_battle_axe.png",
}

const MUTATION_UI_ASSETS: Dictionary = {
	"glass_cannon": {
		"rarity": "res://toxic_dark_ui_pack_v2/slots_controls/slot_rarity_legendary_gold.png",
		"icon": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_03_blood_sword.png",
	},
	"vampiric_rhythm": {
		"rarity": "res://toxic_dark_ui_pack_v2/slots_controls/slot_rarity_epic_purple.png",
		"icon": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_55_skill_blood_pact.png",
	},
	"shadow_decoy": {
		"rarity": "res://toxic_dark_ui_pack_v2/slots_controls/slot_rarity_rare_blue.png",
		"icon": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_17_cursed_cloak.png",
	},
	"forgotten_technique": {
		"rarity": "res://toxic_dark_ui_pack_v2/slots_controls/slot_rarity_uncommon_green.png",
		"icon": "res://toxic_dark_ui_pack_v2/icons_16x16/icon_53_status_mana_surge.png",
	},
}

@export var banner_duration: float = 3.2

var _banner_timer: float = 0.0
var _callout_timer: float = 0.0
var _callout_duration: float = 0.8
var _draft_choices: Array[Dictionary] = []
var _draft_active: bool = false
var _draft_locked: bool = false
var _last_player_hp: int = 100
var _hp_heal_pulse_timer: float = 0.0

@onready var player_hp_bar: ProgressBar = $RootMargin/TopRow/PlayerBox/PlayerBarStack/PlayerHealthBar
@onready var rally_hp_bar: ProgressBar = $RootMargin/TopRow/PlayerBox/PlayerBarStack/RallyHealthBar
@onready var player_hp_label: Label = $RootMargin/TopRow/PlayerBox/PlayerHPLabel
@onready var player_state_label: Label = $RootMargin/TopRow/PlayerBox/PlayerStateLabel
@onready var round_label: Label = $RootMargin/TopRow/CenterBox/RoundLabel
@onready var adaptations_label: Label = $RootMargin/TopRow/CenterBox/AdaptationsLabel
@onready var badge_row: HFlowContainer = get_node_or_null("RootMargin/TopRow/CenterBox/BadgeRow")
@onready var boss_hp_bar: ProgressBar = $RootMargin/TopRow/BossBox/BossHealthBar
@onready var boss_hp_label: Label = $RootMargin/TopRow/BossBox/BossHPLabel
@onready var reset_button: Button = $RootMargin/TopRow/BossBox/ResetMemoryButton
@onready var adaptation_banner: PanelContainer = $AdaptationBanner
@onready var adaptation_banner_label: Label = $AdaptationBanner/BannerLabel
@onready var combat_callout_label: Label = get_node_or_null("CombatCalloutLabel")
@onready var outcome_label: Label = $OutcomeLabel
@onready var mutation_draft_panel: PanelContainer = get_node_or_null("MutationDraftPanel")
@onready var card_button_1: Button = get_node_or_null("MutationDraftPanel/DraftVBox/CardsRow/CardButton1")
@onready var card_button_2: Button = get_node_or_null("MutationDraftPanel/DraftVBox/CardsRow/CardButton2")


func _ready() -> void:
	if reset_button != null:
		reset_button.pressed.connect(_on_reset_button_pressed)
	if card_button_1 != null:
		card_button_1.pressed.connect(_on_card_selected.bind(0))
	if card_button_2 != null:
		card_button_2.pressed.connect(_on_card_selected.bind(1))
	if mutation_draft_panel != null:
		mutation_draft_panel.visible = false
	if outcome_label != null:
		outcome_label.visible = false
	if adaptation_banner != null:
		adaptation_banner.visible = false
	if combat_callout_label != null:
		combat_callout_label.visible = false
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null and bm.has_signal("memory_reset"):
		bm.memory_reset.connect(_on_boss_memory_reset)
	refresh_memory_display(true)


func _process(delta: float) -> void:
	if _banner_timer > 0.0 and adaptation_banner != null:
		_banner_timer = maxf(_banner_timer - delta, 0.0)
		if _banner_timer <= 0.5:
			adaptation_banner.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0)
		if _banner_timer <= 0.0:
			adaptation_banner.visible = false
			adaptation_banner.modulate.a = 1.0

	if _callout_timer > 0.0 and combat_callout_label != null:
		_callout_timer = maxf(_callout_timer - delta, 0.0)
		combat_callout_label.modulate.a = clampf(_callout_timer / maxf(_callout_duration * 0.45, 0.01), 0.0, 1.0)
		if _callout_timer <= 0.0:
			combat_callout_label.visible = false
			combat_callout_label.modulate.a = 1.0

	if _hp_heal_pulse_timer > 0.0 and player_hp_bar != null:
		_hp_heal_pulse_timer = maxf(_hp_heal_pulse_timer - delta, 0.0)
		var t: float = _hp_heal_pulse_timer / 0.18
		player_hp_bar.modulate = Color.WHITE.lerp(Color(1.4, 1.25, 0.75, 1.0), t)
		if _hp_heal_pulse_timer <= 0.0:
			player_hp_bar.modulate = Color.WHITE


func refresh_memory_display(show_banner_if_nonempty: bool = false) -> void:
	var bm := get_node_or_null("/root/BossMemory")
	var round_num: int = int(bm.get("round_number")) if bm != null else 1
	var active_list: Array = bm.get("active_adaptations") if bm != null else []
	var dodged_list: Array = bm.get("dodged_moves") if bm != null else []
	var newly_dodged_list: Array = bm.get("last_round_new_dodged_moves") if bm != null else []
	var sup_dodges: Array = bm.get("suppressed_dodges") if bm != null else []
	var sup_adapts: Array = bm.get("suppressed_adaptations") if bm != null else []

	if round_label != null:
		round_label.text = "ROUND %d" % round_num

	var formatted_adapt: Array[String] = []
	for key in active_list:
		var k := str(key)
		var label_str: String = ADAPTATION_LABELS.get(k, k)
		if k in sup_adapts:
			label_str += " [SUPPRESSED]"
		formatted_adapt.append(label_str)

	var formatted_dodged: Array[String] = []
	for move_key in dodged_list:
		var m := str(move_key)
		formatted_dodged.append(MOVE_LABELS.get(m, m))

	var formatted_new_dodged: Array[String] = []
	for move_key in newly_dodged_list:
		var m := str(move_key)
		formatted_new_dodged.append(MOVE_LABELS.get(m, m))

	var temp_dodges: Array = bm.get("temp_dodged_moves") if bm != null else []
	var mut_list: Array = bm.get("active_mutations") if bm != null else []

	if adaptations_label != null:
		var parts: Array[String] = []
		if not dodged_list.is_empty():
			var raw_moves: Array[String] = []
			for m in dodged_list:
				var m_str := str(m)
				if m_str in sup_dodges:
					m_str += " [SUPPRESSED]"
				raw_moves.append(m_str)
			parts.append("Dodges: %s" % ", ".join(raw_moves))
		if not formatted_adapt.is_empty():
			parts.append("Traits: %s" % ", ".join(formatted_adapt))
		if temp_dodges is Array and not temp_dodges.is_empty():
			var temp_names: Array[String] = []
			for tm in temp_dodges:
				var tm_str := str(tm)
				if tm_str in sup_dodges:
					tm_str += " [SUPPRESSED]"
				temp_names.append(tm_str)
			parts.append("Mid-Fight Counter: %s" % ", ".join(temp_names))
		if not mut_list.is_empty():
			var mut_names: Array[String] = []
			for mid in mut_list:
				var info: Dictionary = bm.get_mutation_info(str(mid)) if bm.has_method("get_mutation_info") else {}
				mut_names.append(str(info.get("name", mid)))
			parts.append("Mutations: %s" % ", ".join(mut_names))
		adaptations_label.text = "None" if parts.is_empty() else " | ".join(parts)

	_rebuild_badge_row(dodged_list, temp_dodges, active_list, mut_list, sup_dodges, sup_adapts, bm)

	if show_banner_if_nonempty and (not formatted_dodged.is_empty() or not formatted_adapt.is_empty()) and adaptation_banner != null and adaptation_banner_label != null:
		var lines: Array[String] = ["LICH KING ADAPTED (ROUND %d)" % round_num]
		if not formatted_new_dodged.is_empty():
			lines.append("Learned to Dodge: %s" % ", ".join(formatted_new_dodged))
		elif not formatted_dodged.is_empty():
			lines.append("Dodging: %s" % ", ".join(formatted_dodged))
		if not formatted_adapt.is_empty():
			lines.append("Traits: %s" % ", ".join(formatted_adapt))
		adaptation_banner_label.text = "\n".join(lines)
		adaptation_banner.modulate.a = 1.0
		adaptation_banner.visible = true
		_banner_timer = banner_duration


func update_player_health(current_hp: int, max_hp: int) -> void:
	if player_hp_bar != null:
		player_hp_bar.max_value = max_hp
		player_hp_bar.value = current_hp
		if current_hp > _last_player_hp:
			_hp_heal_pulse_timer = 0.18
	_last_player_hp = current_hp
	if rally_hp_bar != null:
		rally_hp_bar.max_value = max_hp
		rally_hp_bar.value = clampf(maxf(rally_hp_bar.value, float(current_hp)), 0.0, float(max_hp))
	if player_hp_label != null:
		player_hp_label.text = "KNIGHT  %d / %d" % [current_hp, max_hp]


func update_player_rally(rally_pool: float, current_hp: int, max_hp: int) -> void:
	if rally_hp_bar != null:
		rally_hp_bar.max_value = max_hp
		rally_hp_bar.value = clampf(float(current_hp) + rally_pool, 0.0, float(max_hp))


func update_player_state(state_name: String, riposte_ready: bool) -> void:
	if player_state_label != null:
		var suffix := "  [RIPOSTE!]" if riposte_ready else ""
		player_state_label.text = "State: %s%s" % [state_name, suffix]
		player_state_label.modulate = Color(1.0, 0.9, 0.35, 1.0) if riposte_ready else Color(0.85, 0.92, 1.0, 1.0)


func update_boss_health(current_hp: int, max_hp: int) -> void:
	if boss_hp_bar != null:
		boss_hp_bar.max_value = max_hp
		boss_hp_bar.value = current_hp
	if boss_hp_label != null:
		boss_hp_label.text = "LICH KING  %d / %d" % [current_hp, max_hp]


func show_memory_shatter(suppressed_kind: String, suppressed_key: String) -> void:
	var text := "MEMORY SHATTER!"
	if not suppressed_key.is_empty():
		var nice_name: String = suppressed_key
		if suppressed_kind == "dodge":
			nice_name = MOVE_LABELS.get(suppressed_key, suppressed_key)
		elif suppressed_kind == "adaptation":
			nice_name = ADAPTATION_LABELS.get(suppressed_key, suppressed_key)
		text += "\nSuppressed: %s" % nice_name
	show_combat_callout(text, Color(0.35, 0.95, 1.0, 1.0), 1.35)
	refresh_memory_display(false)


func show_phase_adaptation(adapted_move: String) -> void:
	var text := "BOSS ADAPTING MID-FIGHT!"
	if not adapted_move.is_empty():
		var nice_name: String = MOVE_LABELS.get(adapted_move, adapted_move)
		text += "\nCountering: %s" % nice_name
	show_combat_callout(text, Color(1.0, 0.45, 0.95, 1.0), 1.6)
	refresh_memory_display(false)


func _on_boss_memory_reset() -> void:
	_callout_timer = 0.0
	if combat_callout_label != null:
		combat_callout_label.visible = false
	_banner_timer = 0.0
	if adaptation_banner != null:
		adaptation_banner.visible = false
	refresh_memory_display(false)


func show_combat_callout(text: String, color: Color = Color(1.0, 0.95, 0.25, 1.0), duration: float = 0.85) -> void:
	if combat_callout_label == null:
		return
	combat_callout_label.text = text
	combat_callout_label.modulate = color
	combat_callout_label.visible = true
	_callout_duration = maxf(duration, 0.1)
	_callout_timer = _callout_duration


func show_outcome(text: String, color: Color) -> void:
	if outcome_label != null:
		outcome_label.text = text
		outcome_label.modulate = color
		outcome_label.visible = true


func hide_outcome() -> void:
	if outcome_label != null:
		outcome_label.visible = false


func show_mutation_draft(choices: Array[Dictionary]) -> void:
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()
	else:
		Engine.time_scale = 1.0

	_draft_choices = choices.duplicate()
	_draft_active = not _draft_choices.is_empty()
	_draft_locked = false
	if mutation_draft_panel == null:
		return
	if card_button_1 != null and _draft_choices.size() >= 1:
		var c1: Dictionary = _draft_choices[0]
		card_button_1.text = "[1] %s\n\n%s" % [c1.get("name", ""), c1.get("description", "")]
		card_button_1.disabled = false
		card_button_1.visible = true
		_apply_card_visuals(card_button_1, str(c1.get("id", "")))
	if card_button_2 != null and _draft_choices.size() >= 2:
		var c2: Dictionary = _draft_choices[1]
		card_button_2.text = "[2] %s\n\n%s" % [c2.get("name", ""), c2.get("description", "")]
		card_button_2.disabled = false
		card_button_2.visible = true
		_apply_card_visuals(card_button_2, str(c2.get("id", "")))
	elif card_button_2 != null:
		card_button_2.visible = false
	mutation_draft_panel.visible = _draft_active
	if card_button_1 != null and _draft_active:
		card_button_1.grab_focus()


func hide_mutation_draft() -> void:
	_draft_active = false
	_draft_locked = false
	_draft_choices.clear()
	if mutation_draft_panel != null:
		mutation_draft_panel.visible = false


func is_draft_active() -> bool:
	return _draft_active


func _unhandled_input(event: InputEvent) -> void:
	if not _draft_active or _draft_locked:
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode in [KEY_1, KEY_KP_1] and _draft_choices.size() >= 1:
				_on_card_selected(0)
				get_viewport().set_input_as_handled()
			elif key_ev.keycode in [KEY_2, KEY_KP_2] and _draft_choices.size() >= 2:
				_on_card_selected(1)
				get_viewport().set_input_as_handled()


func _on_card_selected(index: int) -> void:
	if not _draft_active or _draft_locked or index < 0 or index >= _draft_choices.size():
		return
	_draft_locked = true
	if card_button_1 != null:
		card_button_1.disabled = true
	if card_button_2 != null:
		card_button_2.disabled = true
	var chosen_id := str(_draft_choices[index].get("id", ""))
	hide_mutation_draft()
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.clear_hitstop()
		if not chosen_id.is_empty():
			bm.apply_mutation(chosen_id)
	else:
		Engine.time_scale = 1.0
	mutation_chosen.emit(chosen_id)


func _on_reset_button_pressed() -> void:
	hide_mutation_draft()
	reset_memory_requested.emit()
	var bm := get_node_or_null("/root/BossMemory")
	if bm != null:
		bm.reset_memory()
	if is_inside_tree() and get_tree().current_scene != null:
		get_tree().reload_current_scene()


func _apply_card_visuals(card_btn: Button, mutation_id: String) -> void:
	if card_btn == null:
		return
	var visual_cfg: Dictionary = MUTATION_UI_ASSETS.get(mutation_id, {})
	var rarity_frame := card_btn.get_node_or_null("RarityFrame") as TextureRect
	var icon_rect := card_btn.get_node_or_null("RarityFrame/MutationIcon") as TextureRect
	if rarity_frame != null:
		var r_path: String = str(visual_cfg.get("rarity", "res://toxic_dark_ui_pack_v2/slots_controls/slot_rarity_rare_blue.png"))
		if ResourceLoader.exists(r_path):
			rarity_frame.texture = ResourceLoader.load(r_path) as Texture2D
		rarity_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if icon_rect != null:
		var i_path: String = str(visual_cfg.get("icon", DODGE_ICON_PATH))
		if ResourceLoader.exists(i_path):
			icon_rect.texture = ResourceLoader.load(i_path) as Texture2D
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _rebuild_badge_row(
	dodged_list: Array,
	temp_dodges: Array,
	active_list: Array,
	mut_list: Array,
	sup_dodges: Array,
	sup_adapts: Array,
	bm: Node
) -> void:
	if badge_row == null:
		return
	for child in badge_row.get_children():
		child.queue_free()

	for m in dodged_list:
		var m_str := str(m)
		var short_m: String = SHORT_MOVE_LABELS.get(m_str, m_str)
		_add_hud_badge(DODGE_ICON_PATH, short_m, Color(0.85, 0.55, 1.0, 1.0), m_str in sup_dodges)
	for tm in temp_dodges:
		var tm_str := str(tm)
		var short_tm: String = SHORT_MOVE_LABELS.get(tm_str, tm_str)
		_add_hud_badge(PHASE_SHIFT_ICON_PATH, "50%%:%s" % short_tm, Color(0.45, 0.95, 1.0, 1.0), tm_str in sup_dodges)
	for ak in active_list:
		var ak_str := str(ak)
		var icon_path: String = TRAIT_ICON_PATHS.get(ak_str, DODGE_ICON_PATH)
		var short_txt: String = SHORT_TRAIT_LABELS.get(ak_str, ADAPTATION_LABELS.get(ak_str, ak_str).split(" ")[0])
		_add_hud_badge(icon_path, short_txt, Color(1.0, 0.78, 0.3, 1.0), ak_str in sup_adapts)
	for mid in mut_list:
		var mid_str := str(mid)
		var cfg: Dictionary = MUTATION_UI_ASSETS.get(mid_str, {})
		var m_label: String = SHORT_MUTATION_LABELS.get(mid_str, mid_str)
		_add_hud_badge(str(cfg.get("icon", DODGE_ICON_PATH)), m_label, Color(0.42, 0.96, 0.58, 1.0), false)


func _add_hud_badge(icon_path: String, label_text: String, tint: Color, is_suppressed: bool) -> void:
	var pill := PanelContainer.new()
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.9)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(tint.r, tint.g, tint.b, 0.72)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	pill.add_theme_stylebox_override("panel", sb)
	if is_suppressed:
		pill.modulate = Color(0.55, 0.55, 0.6, 0.45)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	pill.add_child(row)

	var tex_rect := TextureRect.new()
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.custom_minimum_size = Vector2(11, 11)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		tex_rect.texture = ResourceLoader.load(icon_path) as Texture2D
	row.add_child(tex_rect)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", tint.lerp(Color.WHITE, 0.35))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_font_size_override("font_size", 8)
	row.add_child(lbl)

	badge_row.add_child(pill)
