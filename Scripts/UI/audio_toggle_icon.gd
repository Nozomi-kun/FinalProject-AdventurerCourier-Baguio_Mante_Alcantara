extends TextureButton
## Tiny vector-drawn pause-menu audio icon; disabled audio gets a red slash.

enum AudioKind { MUSIC, SOUND }

@export var audio_kind: AudioKind = AudioKind.MUSIC


func _draw() -> void:
	var ink := Color(0.09, 0.2, 0.16, 1.0)
	if audio_kind == AudioKind.MUSIC:
		_draw_music(ink)
	else:
		_draw_sound(ink)
	if not button_pressed:
		draw_line(Vector2(4.0, 4.0), Vector2(24.0, 24.0), Color(0.24, 0.035, 0.04, 1.0), 4.0, true)
		draw_line(Vector2(4.0, 4.0), Vector2(24.0, 24.0), Color(1.0, 0.16, 0.16, 1.0), 2.2, true)


func _draw_music(ink: Color) -> void:
	draw_line(Vector2(14.0, 6.0), Vector2(14.0, 17.0), ink, 2.0, true)
	draw_line(Vector2(14.0, 6.0), Vector2(22.0, 4.0), ink, 2.0, true)
	draw_line(Vector2(22.0, 4.0), Vector2(22.0, 15.0), ink, 2.0, true)
	draw_circle(Vector2(10.5, 18.0), 3.0, ink)
	draw_circle(Vector2(18.5, 16.0), 3.0, ink)


func _draw_sound(ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(3.0, 9.0), Vector2(8.0, 9.0), Vector2(14.0, 5.0),
		Vector2(14.0, 21.0), Vector2(8.0, 17.0), Vector2(3.0, 17.0),
	]), ink)
	draw_polyline(PackedVector2Array([
		Vector2(17.0, 9.0), Vector2(20.0, 11.0), Vector2(20.0, 15.0), Vector2(17.0, 17.0),
	]), ink, 1.8, true)
	draw_polyline(PackedVector2Array([
		Vector2(20.0, 6.0), Vector2(24.0, 9.0), Vector2(24.0, 17.0), Vector2(20.0, 20.0),
	]), ink, 1.8, true)
