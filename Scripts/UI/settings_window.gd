class_name SettingsWindow
extends Control
## Volume sliders, fullscreen, screen shake and hit numbers for the pause menu. Every change is
## applied and saved immediately through GameSettings (same values the main menu uses).

signal closed

@onready var _sliders: Dictionary = {
	"master": [$Content/Rows/MasterRow/MasterSlider, $Content/Rows/MasterRow/MasterValue],
	"music": [$Content/Rows/MusicRow/MusicSlider, $Content/Rows/MusicRow/MusicValue],
	"sfx": [$Content/Rows/SfxRow/SfxSlider, $Content/Rows/SfxRow/SfxValue],
}
@onready var _fullscreen: CheckBox = $Content/Rows/FullscreenCheck
@onready var _shake: CheckBox = $Content/Rows/ShakeCheck
@onready var _numbers: CheckBox = $Content/Rows/NumbersCheck
@onready var _back: Button = $Content/Rows/BackButton
@onready var _close_x: Button = $CloseX


func _ready() -> void:
	visible = false
	# Phones and browsers manage their own window, so hide the fullscreen toggle there.
	_fullscreen.visible = not (OS.has_feature("mobile") or OS.has_feature("web"))
	for key: String in _sliders:
		var slider: HSlider = _sliders[key][0]
		var value_label: Label = _sliders[key][1]
		slider.value_changed.connect(_on_slider_changed.bind(key, value_label))
	_fullscreen.toggled.connect(func(on: bool) -> void: GameSettings.set_value("fullscreen", on))
	_shake.toggled.connect(func(on: bool) -> void: GameSettings.set_value("screen_shake", on))
	_numbers.toggled.connect(func(on: bool) -> void: GameSettings.set_value("hit_numbers", on))
	_back.pressed.connect(close)
	_close_x.pressed.connect(close)


func open() -> void:
	# no_signal variants: filling the controls must not re-save the values we just read.
	for key: String in _sliders:
		var slider: HSlider = _sliders[key][0]
		var value_label: Label = _sliders[key][1]
		slider.set_value_no_signal(float(GameSettings.get_value(key)))
		value_label.text = str(int(slider.value))
	_fullscreen.set_pressed_no_signal(bool(GameSettings.get_value("fullscreen")))
	_shake.set_pressed_no_signal(bool(GameSettings.get_value("screen_shake")))
	_numbers.set_pressed_no_signal(bool(GameSettings.get_value("hit_numbers")))
	visible = true
	(_sliders["master"][0] as HSlider).grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _on_slider_changed(value: float, key: String, value_label: Label) -> void:
	value_label.text = str(int(value))
	GameSettings.set_value(key, int(value))
