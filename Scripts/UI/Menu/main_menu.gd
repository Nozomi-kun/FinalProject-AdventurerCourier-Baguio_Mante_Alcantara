extends Control
## Main menu: animated pixel-art vista, parchment buttons, options and a new-game confirmation.
## Works with mouse, keyboard/gamepad (focus) and touch.

const GAME_SCENE: String = "res://Scenes/Levels/guild_office.tscn"
const ART_SIZE: Vector2 = Vector2(280.0, 135.0)  # background layers, in art pixels
const ART_SCALE: float = 2.0                     # one art pixel = 2x2 menu pixels
const PARALLAX_PIXELS: float = 5.0               # layer shift at full depth, in art pixels

@onready var _world: Node2D = $World
@onready var _shafts: CanvasItem = $World/Shafts
@onready var _title: Control = $TitleSlot/Title
@onready var _menu: VBoxContainer = $Menu
@onready var _continue: Button = $Menu/ContinueButton
@onready var _new_game: Button = $Menu/NewGameButton
@onready var _options: Button = $Menu/OptionsButton
@onready var _quit: Button = $Menu/QuitButton
@onready var _how_to_play: Button = $Menu/HowToPlayButton
@onready var _options_panel: Control = $OptionsPanel
@onready var _confirm: Control = $ConfirmPanel
@onready var _confirm_yes: Button = $ConfirmPanel/Panel/Margin/VBox/Buttons/YesButton
@onready var _confirm_no: Button = $ConfirmPanel/Panel/Margin/VBox/Buttons/NoButton
@onready var _fade: ColorRect = $Fade

var _layers: Array[Node2D] = []
var _layer_base_x: Dictionary = {}
var _pointer: Vector2 = Vector2.ZERO
var _starting: bool = false


func _ready() -> void:
	GameSettings.ensure_loaded()
	AudioManager.play_track(&"menu")
	_collect_parallax_layers()
	get_viewport().size_changed.connect(_layout_world)
	_layout_world()

	_continue.disabled = not GameState.has_save()
	_quit.visible = not (OS.has_feature("web") or OS.has_feature("ios"))
	_options_panel.visible = false
	_confirm.visible = false

	_continue.pressed.connect(_start_game.bind(false))
	_new_game.pressed.connect(_on_new_game_pressed)
	_options.pressed.connect(_open_options)
	_quit.pressed.connect(func() -> void: get_tree().quit())
	_how_to_play.pressed.connect(_open_how_to_play)
	_confirm_yes.pressed.connect(func() -> void:
		_close_confirm()
		_start_game(true))
	_confirm_no.pressed.connect(_close_confirm)
	_options_panel.connect("closed", _on_panel_closed)

	for button: Button in [_continue, _new_game, _options, _quit, _how_to_play]:
		button.mouse_entered.connect(_on_button_hover.bind(button))
		button.focus_entered.connect(_on_button_focus.bind(button, true))
		button.focus_exited.connect(_on_button_focus.bind(button, false))

	_start_ambient_tweens()
	var fade_in: Tween = create_tween()
	_fade.color.a = 1.0
	fade_in.tween_property(_fade, "color:a", 0.0, 0.9)
	_focus_first_button()


func _process(delta: float) -> void:
	# Mouse parallax: layers slide a little against the pointer, deeper layers more.
	# Touch screens have no hover, so they keep the static composition.
	var target: Vector2 = Vector2.ZERO
	if not DisplayServer.is_touchscreen_available():
		var half: Vector2 = get_viewport_rect().size * 0.5
		target = ((get_local_mouse_position() - half) / half).clamp(Vector2(-1.0, -1.0), Vector2.ONE)
	_pointer = _pointer.lerp(target, 1.0 - exp(-4.0 * delta))
	for layer: Node2D in _layers:
		var depth: float = float(layer.get_meta("depth"))
		# Snapped to whole art pixels so the motion steps cleanly instead of shimmering.
		layer.position.x = float(_layer_base_x[layer]) - roundf(_pointer.x * depth * PARALLAX_PIXELS)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _confirm.visible:
		_close_confirm()
	elif _options_panel.visible:
		_options_panel.call("close")


func _collect_parallax_layers() -> void:
	for child: Node in _world.get_children():
		var layer: Node2D = child as Node2D
		if layer != null and layer.has_meta("depth"):
			_layers.append(layer)
			_layer_base_x[layer] = layer.position.x


# Art is drawn at 280x135 and shown at 2x, pinned to the bottom and centred. Wider or
# taller windows just reveal a bit more sky or margin (SkyFill covers the rest).
func _layout_world() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	_world.scale = Vector2.ONE * ART_SCALE
	_world.position = Vector2(roundf((viewport_size.x - ART_SIZE.x * ART_SCALE) * 0.5), roundf(viewport_size.y - ART_SIZE.y * ART_SCALE))


func _start_ambient_tweens() -> void:
	var bob: Tween = create_tween().set_loops()
	bob.tween_property(_title, "position:y", -2.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(_title, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var pulse: Tween = create_tween().set_loops()
	pulse.tween_property(_shafts, "modulate:a", 0.45, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(_shafts, "modulate:a", 1.0, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _focus_first_button() -> void:
	for button: Button in [_continue, _new_game, _options, _quit, _how_to_play]:
		if button.visible and not button.disabled:
			button.grab_focus()
			return


func _on_button_hover(button: Button) -> void:
	if not button.disabled:
		button.grab_focus()  # hover and keyboard focus share one look


func _on_button_focus(button: Button, focused: bool) -> void:
	button.pivot_offset = button.size * 0.5
	var tween: Tween = create_tween()
	tween.tween_property(button, "scale", Vector2.ONE * (1.04 if focused else 1.0), 0.08)


func _on_new_game_pressed() -> void:
	if GameState.has_save():
		_menu.process_mode = Node.PROCESS_MODE_DISABLED
		_confirm.visible = true
		_confirm_no.grab_focus()  # the safe answer is pre-selected
	else:
		_start_game(true)


func _close_confirm() -> void:
	_confirm.visible = false
	_on_panel_closed()


func _open_how_to_play() -> void:
	_menu.process_mode = Node.PROCESS_MODE_DISABLED
	_options_panel.call("open")
	_options_panel.call("show_how_to_play")


func _open_options() -> void:
	_menu.process_mode = Node.PROCESS_MODE_DISABLED
	_options_panel.call("open")


func _on_panel_closed() -> void:
	_menu.process_mode = Node.PROCESS_MODE_INHERIT
	_focus_first_button()


func _start_game(fresh: bool) -> void:
	if _starting:
		return
	if not ResourceLoader.exists(GAME_SCENE):
		push_warning("Main menu: %s does not exist yet." % GAME_SCENE)
		return
	_starting = true
	# The menu decides new vs continue; GameState holds the data the lobby will read.
	if fresh:
		GameState.delete_save()
		GameState.new_game()
	elif not GameState.load_game():
		push_warning("Main menu: the save could not be read; starting a new game instead.")
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.45)
	# Deferred scene change: this runs from a tween callback, not in the middle of a frame.
	tween.tween_callback(func() -> void: get_tree().change_scene_to_file.call_deferred(GAME_SCENE))
