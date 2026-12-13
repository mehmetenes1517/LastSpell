extends Node
## Global ses kısayolları (tüm sahnelerde ve pause menüsünde çalışır).
## F6: Müzik sesini aç/kapat (Music bus mute toggle).

var _toast_layer: CanvasLayer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_toast()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_F6 or kev.physical_keycode == KEY_F6:
		var muted: bool = HorrorUI.toggle_music_mute()
		_show_toast("MUSIC: MUTED" if muted else "MUSIC: ON")
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _setup_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "AudioHotkeyToast"
	_toast_layer.layer = 95
	add_child(_toast_layer)

	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_label.offset_left = -140.0
	_toast_label.offset_right = -8.0
	_toast_label.offset_top = 8.0
	_toast_label.offset_bottom = 24.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.add_theme_font_override("font", HorrorUI.FONT_TITLE)
	_toast_label.add_theme_font_size_override("font_size", 9)
	_toast_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_toast_label.add_theme_constant_override("outline_size", 3)
	_toast_label.modulate.a = 0.0
	_toast_layer.add_child(_toast_label)


func _show_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	var muted: bool = HorrorUI.is_music_muted()
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.42, 0.42) if muted else Color(0.72, 0.96, 0.88))
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(1.1)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)
