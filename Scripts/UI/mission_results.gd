class_name MissionResults
extends CanvasLayer
## Mission Results panel (GDD "Mission Results": success shows itemized rewards, failure shows
## what was lost). Built in code so it needs no scene art, and styled by the in-game theme so it
## matches the rest of the UI. It holds no game logic: the level pushes text in and listens
## for `continue_pressed` ("signal up").

signal continue_pressed

const THEME: Theme = preload("res://Assets/Themes/ingame_ui_theme.tres")

var _title: Label
var _body: Label
var _button: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS  # the level pauses the tree while this is open
	hide()

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = THEME
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250.0, 0.0)
	# Solid parchment backing so the text is readable over any level (the themed panel
	# was blending into the dimmed game behind it).
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.96, 0.92, 0.8, 1.0)
	backing.border_color = Color(0.36, 0.22, 0.1, 1.0)
	backing.set_border_width_all(2)
	backing.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", backing)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 14)
	column.add_child(_title)
	column.add_child(HSeparator.new())

	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 8)
	_body.add_theme_color_override("font_color", Color(0.15, 0.09, 0.05, 1.0))  # dark ink on parchment
	column.add_child(_body)

	_button = Button.new()
	_button.text = "Return to Guild"
	_button.pressed.connect(func() -> void: continue_pressed.emit())
	column.add_child(_button)


func show_result(title: String, lines: Array[String], accent: Color = Color.WHITE) -> void:
	_title.text = title
	TextFit.fit(_title, title, 18, 26)
	# Callers pass light accents meant for dark backgrounds; darken them for the parchment.
	_title.add_theme_color_override("font_color", accent.darkened(0.6))
	_body.text = "\n".join(lines)
	show()
	_button.grab_focus()  # Enter / gamepad confirm works without a mouse
