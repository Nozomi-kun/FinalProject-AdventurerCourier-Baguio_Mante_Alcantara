class_name TextFit
extends RefCounted
## Shrinks a Label/Button font when its text is long, so names like "Adamantite Sword" never
## widen a row past its window. Short text keeps the theme's size. Call it right after setting
## the text; it is safe to call again when the text changes (the override is cleared first).
##   TextFit.fit(label, label.text)               # defaults suit ~120 px wide name columns
##   TextFit.fit(title, title.text, 18, 26)       # custom limits (characters)

const SHORT_SHRINK: int = 2   # text longer than short_limit: theme size - 2
const LONG_SHRINK: int = 3    # text longer than long_limit: theme size - 3
const MIN_SIZE: int = 6


# base_size should match the theme size of that control (10 = the in-game theme default). It is
# explicit because a control that is not in the scene tree yet cannot look its theme size up.
static func fit(control: Control, text: String, short_limit: int = 14, long_limit: int = 18, base_size: int = 10) -> void:
	control.remove_theme_font_size_override("font_size")
	var shrink: int = 0
	if text.length() > long_limit:
		shrink = LONG_SHRINK
	elif text.length() > short_limit:
		shrink = SHORT_SHRINK
	if shrink == 0:
		return
	control.add_theme_font_size_override("font_size", maxi(base_size - shrink, MIN_SIZE))
