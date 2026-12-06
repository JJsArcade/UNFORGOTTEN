extends Node2D
## Translucent shadow decoy spawned by the Shadow Decoy mutation to misdirect NightBorneBoss.

@export var lifetime: float = 3.0

var _elapsed: float = 0.0


func setup(p_facing: int = 1) -> void:
	scale.x = float(1 if p_facing >= 0 else -1)


func _ready() -> void:
	add_to_group("shadow_decoy")


func _process(delta: float) -> void:
	_elapsed += delta
	var remain := clampf(1.0 - (_elapsed / maxf(lifetime, 0.01)), 0.0, 1.0)
	modulate.a = 0.35 + 0.45 * remain
	if _elapsed >= lifetime:
		queue_free()
