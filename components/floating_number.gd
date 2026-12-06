extends Node2D
## World-space floating damage / status number with Toxic Dark pixel dmg_* digits and upward drift.

const DMG_BASE_PATH: String = "res://toxic_dark_ui_pack_v2/fonts_numbers/"
const CHAR_MAP: Dictionary = {
	"0": "0", "1": "1", "2": "2", "3": "3", "4": "4",
	"5": "5", "6": "6", "7": "7", "8": "8", "9": "9",
	"+": "plus", "-": "minus",
}

@export var lifetime: float = 0.65
@export var float_speed: float = 42.0

var _elapsed: float = 0.0
var _velocity: Vector2 = Vector2(0.0, -42.0)

@onready var sprite_row: Node2D = get_node_or_null("SpriteRow")
@onready var label: Label = $Label


func setup(text_value: String, color: Color = Color.WHITE, font_size: int = 11, dmg_style: String = "auto") -> void:
	set_meta("pending_text", text_value)
	set_meta("pending_color", color)
	set_meta("pending_size", font_size)
	set_meta("pending_style", dmg_style)
	if label != null:
		_apply_style()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_velocity = Vector2(randf_range(-14.0, 14.0), -float_speed)
	_apply_style()


func _resolve_kind(text_val: String, color: Color, font_size: int, explicit_style: String) -> String:
	if explicit_style in ["normal", "crit", "heal"]:
		return explicit_style
	if text_val.begins_with("+") or (color.g >= 0.68 and color.r <= 0.65):
		return "heal"
	if text_val.ends_with("!") or font_size >= 13 or (color.r >= 0.9 and color.g >= 0.72 and color.b <= 0.45):
		return "crit"
	return "normal"


func _apply_style() -> void:
	if label == null:
		return
	var text_val: String = str(get_meta("pending_text")) if has_meta("pending_text") else label.text
	var color_val: Color = get_meta("pending_color") if has_meta("pending_color") else Color.WHITE
	var size_val: int = int(get_meta("pending_size")) if has_meta("pending_size") else 11
	var style_val: String = str(get_meta("pending_style")) if has_meta("pending_style") else "auto"

	label.text = text_val
	label.modulate = color_val
	label.add_theme_font_size_override("font_size", size_val)
	label.position = Vector2(-28.0, -10.0)
	label.visible = true

	if sprite_row == null:
		return
	for child in sprite_row.get_children():
		child.queue_free()

	# Extract leading word, numeric token ([+-]?\d+), and trailing text
	var regex := RegEx.new()
	regex.compile("^(.*?)([+\\-]?\\d+)(.*)$")
	var m := regex.search(text_val.strip_edges())
	if m == null:
		return

	var prefix: String = m.get_string(1).strip_edges()
	var num_str: String = m.get_string(2)
	var suffix: String = m.get_string(3).strip_edges()
	var kind := _resolve_kind(text_val, color_val, size_val, style_val)

	var glyph_textures: Array[Texture2D] = []
	for i in range(num_str.length()):
		var ch := num_str.substr(i, 1)
		if not CHAR_MAP.has(ch):
			glyph_textures.clear()
			break
		var tex_path := "%sdmg_%s_%s.png" % [DMG_BASE_PATH, kind, CHAR_MAP[ch]]
		var tex: Texture2D = ResourceLoader.load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null
		if tex == null:
			glyph_textures.clear()
			break
		glyph_textures.append(tex)

	if glyph_textures.is_empty():
		return

	var glyph_scale: float = 0.68 if kind == "crit" else 0.56
	var advance: float = 13.0 * glyph_scale
	var total_w: float = float(glyph_textures.size() - 1) * advance
	var start_x: float = -total_w * 0.5

	for idx in range(glyph_textures.size()):
		var sp := Sprite2D.new()
		sp.texture = glyph_textures[idx]
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(glyph_scale, glyph_scale)
		sp.position = Vector2(start_x + float(idx) * advance, 0.0)
		sprite_row.add_child(sp)

	# Keep text banner only when meaningful words accompany the number (e.g. "BAITED!", "ARMOR", "HP")
	var word_parts: Array[String] = []
	if not prefix.is_empty():
		word_parts.append(prefix)
	if not suffix.is_empty() and suffix != "!":
		word_parts.append(suffix)
	if word_parts.is_empty():
		label.visible = false
	else:
		label.text = " ".join(word_parts)
		label.position = Vector2(-36.0, -21.0)
		label.size = Vector2(72.0, 16.0)
		label.visible = true


func _process(delta: float) -> void:
	_elapsed += delta
	position += _velocity * delta
	_velocity.y = lerpf(_velocity.y, -10.0, 4.0 * delta)
	modulate.a = clampf(1.0 - (_elapsed / maxf(lifetime, 0.01)), 0.0, 1.0)
	if _elapsed >= lifetime:
		queue_free()
