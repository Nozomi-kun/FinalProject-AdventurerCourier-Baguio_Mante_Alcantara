class_name PauseMenu
extends CanvasLayer
## Esc (or the HUD gear) pauses the game and opens audio toggles / Resume / Controls / Main Menu /
## Close / Quit. process_mode is Always so it keeps working while the tree is paused.
## Drop one instance into any level; it needs nothing else.

signal opened
signal closed

const MAIN_MENU_SCENE: String = "res://Scenes/UI/main.tscn"

@onready var _root: Control = $Root
@onready var _menu: Control = $Root/MenuWindow
@onready var _settings: SettingsWindow = $Root/SettingsWindow
@onready var _controls: Control = $Root/ControlsWindow
@onready var _confirm: Control = $Root/ConfirmWindow
@onready var _resume: Button = $Root/MenuWindow/Content/Buttons/ResumeButton
@onready var _music_button: TextureButton = $Root/MenuWindow/Content/Buttons/AudioButtons/MusicButton
@onready var _sound_button: TextureButton = $Root/MenuWindow/Content/Buttons/AudioButtons/SoundButton
@onready var _controls_button: Button = $Root/MenuWindow/Content/Buttons/ControlsButton
@onready var _close_button: Button = $Root/MenuWindow/Content/Buttons/CloseButton
@onready var _main_menu_button: Button = $Root/MenuWindow/Content/Buttons/MainMenuButton
@onready var _quit_button: Button = $Root/MenuWindow/Content/Buttons/QuitButton
@onready var _controls_back: Button = $Root/ControlsWindow/Content/Rows/BackButton
@onready var _controls_close: Button = $Root/ControlsWindow/CloseX
@onready var _yes: Button = $Root/ConfirmWindow/Content/Rows/Buttons/YesButton
@onready var _no: Button = $Root/ConfirmWindow/Content/Rows/Buttons/NoButton
@onready var _confirm_title: Label = $Root/ConfirmWindow/Title
@onready var _confirm_message: Label = $Root/ConfirmWindow/Content/Rows/Message

const LEVEL_PREFIX: String = "level_"  # Scenes/Levels/level_3_stonehaven.tscn etc.; the guild/training scenes differ

var is_open: bool = false
var _restart_button: Button
var _pending_confirm: StringName = &"menu"  # which action the shared Yes/No window will run
var _menu_grown: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"pause_menu")
	_root.hide()
	_add_character_button()
	_add_settings_button()
	_add_restart_button()
	GameSettings.ensure_loaded()
	# Closing a quit button on web/phones: the browser tab or the OS owns that.
	_quit_button.visible = not (OS.has_feature("web") or OS.has_feature("mobile"))
	_resume.pressed.connect(close_menu)
	_music_button.toggled.connect(_on_music_toggled)
	_sound_button.toggled.connect(_on_sound_toggled)
	var music_bus: int = AudioServer.get_bus_index("Music")
	var sfx_bus: int = AudioServer.get_bus_index("SFX")
	_music_button.set_pressed_no_signal(music_bus >= 0 and not AudioServer.is_bus_mute(music_bus))
	_sound_button.set_pressed_no_signal(sfx_bus >= 0 and not AudioServer.is_bus_mute(sfx_bus))
	_update_audio_button(_music_button, "Music", _music_button.button_pressed)
	_update_audio_button(_sound_button, "Sound", _sound_button.button_pressed)
	_controls_button.pressed.connect(_show_only.bind(_controls))
	_close_button.pressed.connect(close_menu)
	_main_menu_button.pressed.connect(_ask_confirm.bind(&"menu"))
	_quit_button.pressed.connect(func() -> void: get_tree().quit())
	_controls_back.pressed.connect(_show_only.bind(_menu))
	_controls_close.pressed.connect(_show_only.bind(_menu))
	_settings.closed.connect(_show_only.bind(_menu))
	_no.pressed.connect(_show_only.bind(_menu))
	_yes.pressed.connect(_on_confirm_yes)


func _on_music_toggled(enabled: bool) -> void:
	_set_audio_enabled("Music", enabled)
	_update_audio_button(_music_button, "Music", enabled)


func _on_sound_toggled(enabled: bool) -> void:
	_set_audio_enabled("SFX", enabled)
	_update_audio_button(_sound_button, "Sound", enabled)


func _set_audio_enabled(bus_name: String, enabled: bool) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus >= 0:
		AudioServer.set_bus_mute(bus, not enabled)


func _update_audio_button(button: TextureButton, label: String, enabled: bool) -> void:
	button.modulate = Color.WHITE
	button.tooltip_text = "%s on - click to mute" % label if enabled else "%s muted - click to enable" % label
	button.queue_redraw()


# The Character screen lives in an autoload; this just adds a Pause > Character shortcut.
func _add_character_button() -> void:
	var buttons: Control = _resume.get_parent()
	var button := Button.new()
	button.text = "Character"
	button.custom_minimum_size = Vector2(0, 24)
	buttons.add_child(button)
	buttons.move_child(button, _resume.get_index() + 1)
	_menu.offset_top -= 30.0   # room for the audio row and Character shortcut
	_menu.offset_bottom += 30.0
	button.pressed.connect(func() -> void:
		close_menu()
		CharacterMenu.open())


# Pause > Settings opens the volume / fullscreen / screen shake window (SettingsWindow).
func _add_settings_button() -> void:
	var buttons: Control = _resume.get_parent()
	var button := Button.new()
	button.text = "Settings"
	button.custom_minimum_size = Vector2(0, 24)
	buttons.add_child(button)
	buttons.move_child(button, _controls_button.get_index())  # right above Controls
	# Close does the same as Resume, so Settings takes its slot and the window stays on screen
	# (it is already almost the full 270 px viewport height).
	_close_button.visible = false
	button.pressed.connect(_show_only.bind(_settings))


# Pause > Restart Mission: only shown while a delivery mission is running (see _refresh_restart_button).
func _add_restart_button() -> void:
	var buttons: Control = _resume.get_parent()
	_restart_button = Button.new()
	_restart_button.text = "Restart Mission"
	_restart_button.custom_minimum_size = Vector2(0, 24)
	_restart_button.visible = false
	buttons.add_child(_restart_button)
	buttons.move_child(_restart_button, _main_menu_button.get_index())  # right above Main Menu
	_restart_button.pressed.connect(_ask_confirm.bind(&"restart"))


func _in_mission() -> bool:
	return GameState.in_mission()


# Evaluated each time the menu opens, because the current scene is not known yet in _ready().
# The window is nearly the full 270 px height, so the extra row is paid for by tighter spacing.
func _refresh_restart_button() -> void:
	var show_it: bool = _in_mission()
	_restart_button.visible = show_it
	if show_it == _menu_grown:
		return
	_menu_grown = show_it
	var buttons: VBoxContainer = _resume.get_parent() as VBoxContainer
	buttons.add_theme_constant_override("separation", 3 if show_it else 6)
	var grow: float = 4.5 if show_it else -4.5
	_menu.offset_top -= grow
	_menu.offset_bottom += grow


# One Yes/No window serves both "Main Menu" and "Restart Mission"; only the texts differ.
func _ask_confirm(action: StringName) -> void:
	_pending_confirm = action
	if action == &"restart":
		_confirm_title.text = "RESTART MISSION"
		_confirm_message.text = "Restart this mission from the beginning? Gold, XP and gems earned so far this run will be lost."
		_yes.text = "Restart"
		_no.text = "Cancel"
	else:
		_confirm_title.text = "MAIN MENU"
		_confirm_message.text = "Return to the main menu? Progress since your last save will be lost."
		_yes.text = "Leave"
		_no.text = "Stay"
	_show_only(_confirm)


func _on_confirm_yes() -> void:
	if _pending_confirm == &"restart":
		_restart_mission()
	else:
		_leave_to_main_menu()


# Reloading the level scene resets everything the level script keeps itself (enemies, letter
# condition, caches, objectives). GameState rolls gold/XP/gems/potions back to the mission start,
# so a restart never pays out anything (same outcome as abandoning the mission).
func _restart_mission() -> void:
	get_tree().paused = false
	is_open = false
	GameState.restart_active_quest()
	get_tree().reload_current_scene()


# Public so the HUD gear (via the "pause_menu" group) and other scenes can open it.
func open_menu() -> void:
	if is_open or _other_modal_open():
		return
	is_open = true
	get_tree().paused = true
	_refresh_restart_button()
	_root.show()
	_show_only(_menu)
	opened.emit()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	get_tree().paused = false
	_root.hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if is_open:
		get_viewport().set_input_as_handled()
		if _menu.visible:
			close_menu()
		else:
			_show_only(_menu)  # Esc inside a sub-screen goes back one step
	elif not _other_modal_open():
		get_viewport().set_input_as_handled()
		open_menu()


func _show_only(window: Control) -> void:
	for candidate: Control in [_menu, _controls, _confirm]:
		candidate.visible = candidate == window
	if window == _settings:
		_menu.hide()
		_controls.hide()
		_confirm.hide()
		_settings.open()
		return
	_settings.visible = false
	var first: Button = null
	if window == _menu:
		first = _resume
	elif window == _controls:
		first = _controls_back
	elif window == _confirm:
		first = _no  # the safe choice is pre-selected
	if first != null:
		first.grab_focus()


# Shops, the quest board and dialogs handle Esc themselves; the pause menu must not steal it.
func _other_modal_open() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"modal_panel"):
		if node is CanvasLayer and (node as CanvasLayer).visible:
			return true
	return false


func _leave_to_main_menu() -> void:
	get_tree().paused = false
	is_open = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
