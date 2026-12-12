class_name VictoryScreen
extends CanvasLayer
## End-of-run screen, shown when the Wizard steps through the Severing Portal after the
## final boss. Slow fade to black, logo, three short story lines, run stats, then
## [SPACE] / [ENTER] / click returns to the title. Pauses the tree; runs while paused.

const TITLE_SCENE: String = "res://scenes/title_screen.tscn"
const LOGO_TEX: Texture2D = preload("res://Assets/HUD/title_logo_240x56.png")

const STORY_LINES: Array[String] = [
	"The Unsevered falls. The bond tears loose.",
	"Overn's soul sinks back into the Hollow Side.",
	"The Old Wizard walks home alone - lighter, and older.",
]

var _fade: ColorRect
var _box: VBoxContainer
var _prompt: Label
var _can_leave: bool = false
var _t: float = 0.0


## stats: Array of [label, value] pairs shown under the story text
static func show_victory(host: Node, stats: Array) -> VictoryScreen:
	var v: VictoryScreen = VictoryScreen.new()
	host.get_tree().root.add_child(v)
	v._build(stats)
	return v


func _build(stats: Array) -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.04, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fade)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 4)
	_box.modulate.a = 0.0
	center.add_child(_box)

	var logo: TextureRect = TextureRect.new()
	logo.texture = LOGO_TEX
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	logo.custom_minimum_size = Vector2(240, 56)
	_box.add_child(logo)

	_box.add_child(_label("THE BOND IS SEVERED", 13, Color(1.0, 0.86, 0.5)))
	_box.add_child(_spacer(4))
	for line: String in STORY_LINES:
		_box.add_child(_label(line, 8, Color(0.78, 0.86, 0.95)))
	_box.add_child(_spacer(6))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	var grid_center: CenterContainer = CenterContainer.new()
	grid_center.add_child(grid)
	_box.add_child(grid_center)
	for pair: Array in stats:
		var k: Label = _label(String(pair[0]), 8, Color(0.55, 0.62, 0.72))
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(k)
		var val: Label = _label(String(pair[1]), 8, Color(0.92, 0.96, 1.0))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(val)

	_box.add_child(_spacer(8))
	_prompt = _label("[SPACE] Return to Title", 8, Color(0.55, 0.95, 1.0))
	_prompt.modulate.a = 0.0
	_box.add_child(_prompt)

	var tw: Tween = create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 1.1)
	tw.tween_property(_box, "modulate:a", 1.0, 1.2)
	tw.tween_callback(func() -> void: _can_leave = true)
	tw.tween_property(_prompt, "modulate:a", 1.0, 0.5)


func _label(text: String, size: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 2)
	return l


func _spacer(h: int) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(1, h)
	return c


func _process(delta: float) -> void:
	_t += delta
	if _prompt != null and _can_leave:
		_prompt.modulate.a = 0.65 + 0.35 * sin(_t * 3.0)


func _input(event: InputEvent) -> void:
	if not _can_leave:
		return
	var go: bool = false
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		go = ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_ESCAPE)
	elif event is InputEventMouseButton:
		go = (event as InputEventMouseButton).pressed
	if go:
		_can_leave = false
		get_viewport().set_input_as_handled()
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file(TITLE_SCENE)
		queue_free()
