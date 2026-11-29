class_name FloatingText
extends RefCounted
## Short-lived numbers that float up from a hit, heal or reward.

const FONT_PATH: String = "res://Assets/Fonts/pixel_font.fnt"


# Damage and heal numbers respect the "Hit numbers" option from the main menu.
static func spawn_number(host: Node, world_position: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if bool(GameSettings.get_value("hit_numbers")):
		spawn(host, world_position, text, color)


static func spawn(host: Node, world_position: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if host == null or not host.is_inside_tree():
		return
	var scene: Node = host.get_tree().current_scene
	if scene == null:
		return
	var label := Label.new()
	label.text = text
	label.z_index = 100
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null
	if font != null:
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.12, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	# The bitmap font doubles every pixel, so half scale gives crisp 1 px text in the world.
	label.scale = Vector2(0.5, 0.5)
	scene.add_child(label)
	label.reset_size()
	label.position = world_position - Vector2(label.size.x * 0.25, 0.0)
	var tween: Tween = label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 12.0, 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)
