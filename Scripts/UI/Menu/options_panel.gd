extends Control
## Options popup: volume sliders, fullscreen, screen shake, hit numbers.
## Every change is applied and saved immediately through GameSettings.

signal closed

@onready var _master: HSlider = $Panel/Margin/VBox/Sliders/MasterRow/Slider
@onready var _master_value: Label = $Panel/Margin/VBox/Sliders/MasterRow/Value
@onready var _music: HSlider = $Panel/Margin/VBox/Sliders/MusicRow/Slider
@onready var _music_value: Label = $Panel/Margin/VBox/Sliders/MusicRow/Value
@onready var _sfx: HSlider = $Panel/Margin/VBox/Sliders/SfxRow/Slider
@onready var _sfx_value: Label = $Panel/Margin/VBox/Sliders/SfxRow/Value
@onready var _fullscreen: Button = $Panel/Margin/VBox/Grid/FullscreenButton
@onready var _shake: Button = $Panel/Margin/VBox/Grid/ShakeButton
@onready var _hits: Button = $Panel/Margin/VBox/Grid/HitNumbersButton
@onready var _back: Button = $Panel/Margin/VBox/Grid/BackButton
@onready var _grid: GridContainer = $Panel/Margin/VBox/Grid
@onready var _title: Label = $Panel/Margin/VBox/TitleLabel
@onready var _controls_text: Label = $Panel/Margin/VBox/ControlsText
@onready var _sliders_box: VBoxContainer = $Panel/Margin/VBox/Sliders
@onready var _close_x: Button = $CloseX


func _ready() -> void:
	visible = false
	_fullscreen.visible = not (OS.has_feature("mobile") or OS.has_feature("web"))
	_master.value_changed.connect(_on_slider_changed.bind("master", _master_value))
	_music.value_changed.connect(_on_slider_changed.bind("music", _music_value))
	_sfx.value_changed.connect(_on_slider_changed.bind("sfx", _sfx_value))
	_fullscreen.toggled.connect(func(on: bool) -> void: GameSettings.set_value("fullscreen", on))
	_shake.toggled.connect(func(on: bool) -> void: GameSettings.set_value("screen_shake", on))
	_hits.toggled.connect(func(on: bool) -> void: GameSettings.set_value("hit_numbers", on))
	_back.pressed.connect(close)
	_close_x.pressed.connect(close)


func open() -> void:
	# no_signal variants: filling the controls must not re-save the same values.
	_set_slider(_master, _master_value, "master")
	_set_slider(_music, _music_value, "music")
	_set_slider(_sfx, _sfx_value, "sfx")
	_fullscreen.set_pressed_no_signal(bool(GameSettings.get_value("fullscreen")))
	_shake.set_pressed_no_signal(bool(GameSettings.get_value("screen_shake")))
	_hits.set_pressed_no_signal(bool(GameSettings.get_value("hit_numbers")))
	visible = true
	_master.grab_focus()


# Same panel, reused as a "How to Play" screen: sliders hidden, controls shown.
func show_how_to_play() -> void:
	_title.text = "HOW TO PLAY"
	_controls_text.visible = true
	_sliders_box.visible = false
	_grid.visible = false
	_back.text = "CLOSE"
	_back.grab_focus()


func close() -> void:
	visible = false
	_title.text = "OPTIONS"
	_controls_text.visible = false
	_sliders_box.visible = true
	_grid.visible = true
	_back.text = "BACK"
	closed.emit()


func _set_slider(slider: HSlider, label: Label, key: String) -> void:
	slider.set_value_no_signal(float(GameSettings.get_value(key)))
	label.text = "%d" % int(slider.value)


func _on_slider_changed(value: float, key: String, label: Label) -> void:
	label.text = "%d" % int(value)
	GameSettings.set_value(key, int(value))
