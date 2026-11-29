class_name ShieldVfx
extends Sprite2D
## The Shield Bash visual: a spectral shield fades in a little in front of Rowan, floats for a
## beat, then darts forward. `on_impact` is called at the moment it lands, so the damage and
## the stun line up with what the player sees. Added to the level (not the player) so it stays
## where it was cast. Built from the shield icon; no sprite sheet needed.

const ICON: Texture2D = preload("res://Assets/Art/UI/Touch/icon_shield.png")
const TINT: Color = Color(0.72, 0.88, 1.0, 1.0)  # cool steel blue

const APPEAR_TIME: float = 0.18
const HOVER_TIME: float = 0.14
const THRUST_TIME: float = 0.07
const FADE_TIME: float = 0.18
const FLOAT_HEIGHT: float = 10.0  # how far above the ground it hovers
# Rowan is about 18 x 25 px on screen, so the shield is sized to match him: the 64 px icon is
# drawn ~19 px wide, a shield he could plausibly carry rather than a poster-sized one.
const SHIELD_SIZE_PX: float = 19.0
const SHIELD_SCALE: float = SHIELD_SIZE_PX / 64.0


static func spawn(parent: Node, from_position: Vector2, direction: Vector2, reach: float,
		on_impact: Callable) -> ShieldVfx:
	var fx := ShieldVfx.new()
	fx.texture = ICON
	fx.modulate = Color(TINT.r, TINT.g, TINT.b, 0.0)
	fx.scale = Vector2.ONE * SHIELD_SCALE * 0.3
	fx.z_index = 6
	parent.add_child(fx)
	fx.global_position = from_position + direction * reach * 0.35 + Vector2(0.0, -FLOAT_HEIGHT)
	fx._play(direction, reach, on_impact)
	return fx


func _play(direction: Vector2, reach: float, on_impact: Callable) -> void:
	var hover_pos: Vector2 = position + Vector2(0.0, -3.0)           # drifts up while it floats
	var strike_pos: Vector2 = hover_pos + direction * reach * 0.65   # then darts at the enemies
	var tween: Tween = create_tween()
	# 1. Suddenly appears: grows from small with a little overshoot while fading in.
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE * SHIELD_SCALE, APPEAR_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, APPEAR_TIME * 0.7)
	# 2. Floats for a beat.
	tween.chain().tween_property(self, "position", hover_pos, HOVER_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 3. Slams forward.
	tween.chain().tween_property(self, "position", strike_pos, THRUST_TIME) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		if on_impact.is_valid():
			on_impact.call()
		modulate = Color(2.0, 2.0, 2.0, 1.0)  # impact flash
		scale = Vector2.ONE * SHIELD_SCALE * 1.25)
	# 4. Fades out.
	tween.chain().tween_property(self, "modulate", Color(TINT.r, TINT.g, TINT.b, 0.0), FADE_TIME)
	tween.parallel().tween_property(self, "scale", Vector2.ONE * SHIELD_SCALE * 1.5, FADE_TIME)
	tween.chain().tween_callback(queue_free)
