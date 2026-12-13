class_name KanziNpc
extends StaticBody2D
## Oakhaven'daki etkileşimli Kanzi NPC'si (kanzi.png: 4x2 sprite sheet).
## Oyuncu yaklaşıp [E] bastığında el sallar, kalp çıkarır ve köyde nerede ne olduğunu anlatır.

const KANZI_TEX: Texture2D = preload("res://Assets/Animations/kanzi.png")
const CHIME_SFX: AudioStream = preload("res://Assets/SFX/Dialogue/blip_default.wav")

const SPRITE_SCALE: Vector2 = Vector2(0.056, 0.056)
const SPRITE_OFFSET: Vector2 = Vector2(0.0, -325.0)
const PROMPT_DIST: float = 38.0
const INTERACT_COOLDOWN: float = 0.22
const WAVE_DURATION: float = 1.25

var _spr: Sprite2D
var _frames: Array[AtlasTexture] = [] # [sit(1,1), kick(2,1), wave(3,1)]
var _portrait_tex: AtlasTexture
var _hint: Label
var _hearts_layer: Node2D
var _hearts: Array[Dictionary] = []
var _heart_tex: ImageTexture
var _sfx: AudioStreamPlayer

var _t: float = 0.0
var _wave_t: float = 0.0
var _bounce_t: float = 0.0
var _cooldown: float = 0.0
var _player_near: bool = false
var _talking: bool = false


func _ready() -> void:
	add_to_group("kanzi")
	collision_layer = 1
	collision_mask = 0

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 9.0
	col.shape = shape
	col.position = Vector2(0.0, -4.0)
	add_child(col)

	# Oyuncu yaklaşıp [E] bastığında açı hassasiyeti olmadan rahatça etkileşime girebilsin
	var sensor: _InteractProxy = _InteractProxy.new()
	sensor.target = self
	sensor.collision_layer = 1
	sensor.collision_mask = 0
	var s_col: CollisionShape2D = CollisionShape2D.new()
	var s_shape: CircleShape2D = CircleShape2D.new()
	s_shape.radius = 24.0
	s_col.shape = s_shape
	s_col.position = Vector2(0.0, -8.0)
	sensor.add_child(s_col)
	add_child(sensor)

	var shadow: Node2D = Node2D.new()
	shadow.z_index = -1
	shadow.scale = Vector2(1.0, 0.48)
	shadow.position = Vector2(0.0, -2.0)
	shadow.draw.connect(func() -> void:
		shadow.draw_circle(Vector2.ZERO, 13.0, Color(0.0, 0.0, 0.0, 0.24))
	)
	add_child(shadow)

	_build_frames()

	_spr = Sprite2D.new()
	_spr.name = "KanziSprite"
	if not _frames.is_empty():
		_spr.texture = _frames[0]
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.offset = SPRITE_OFFSET
	_spr.scale = SPRITE_SCALE
	add_child(_spr)

	_hint = Label.new()
	_hint.text = "[E]"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-16.0, -44.0)
	_hint.size = Vector2(32.0, 12.0)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.82, 0.88))
	_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.modulate.a = 0.0
	add_child(_hint)

	_heart_tex = _build_pixel_heart_texture()
	_hearts_layer = Node2D.new()
	_hearts_layer.name = "HeartsLayer"
	_hearts_layer.z_index = 20
	_hearts_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hearts_layer.draw.connect(_draw_hearts)
	add_child(_hearts_layer)

	_sfx = AudioStreamPlayer.new()
	_sfx.stream = CHIME_SFX
	_sfx.volume_db = -9.0
	add_child(_sfx)


func _build_frames() -> void:
	_frames.clear()
	if KANZI_TEX == null:
		return
	var cw: int = int(KANZI_TEX.get_width() / 4)
	var ch: int = int(KANZI_TEX.get_height() / 2)
	for col_idx: int in [1, 2, 3]:
		var tex: AtlasTexture = AtlasTexture.new()
		tex.atlas = KANZI_TEX
		tex.region = Rect2(col_idx * cw, ch, cw, ch)
		_frames.append(tex)
	# Gülümseyip el sallayan kareden (3, 1) portre kırpımı
	_portrait_tex = AtlasTexture.new()
	_portrait_tex.atlas = KANZI_TEX
	_portrait_tex.region = Rect2(3 * cw + 80, ch + 50, 440, 440)


func _process(delta: float) -> void:
	_t += delta
	_cooldown = maxf(_cooldown - delta, 0.0)

	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p != null and is_instance_valid(p):
		_player_near = global_position.distance_to(p.global_position) < PROMPT_DIST
	else:
		_player_near = false
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if (_player_near and not _talking) else 0.0, delta * 6.0)

	if _wave_t > 0.0:
		_wave_t = maxf(_wave_t - delta, 0.0)
	if _bounce_t > 0.0:
		_bounce_t = maxf(_bounce_t - delta, 0.0)

	_update_sprite_pose()
	_update_hearts(delta)


func _update_sprite_pose() -> void:
	if _spr == null or _frames.size() < 3:
		return
	if _talking:
		_spr.texture = _frames[2]
	elif _wave_t > 0.0:
		var elapsed: float = WAVE_DURATION - _wave_t
		if elapsed < 0.07 or _wave_t < 0.09:
			_spr.texture = _frames[1]
		else:
			_spr.texture = _frames[2]
	else:
		_spr.texture = _frames[0]

	# Etkileşimde tatlı zıplama (squash & stretch), boştayken hafif nefes alma
	var sx: float = 1.0
	var sy: float = 1.0
	if _bounce_t > 0.0:
		var k: float = _bounce_t / 0.28
		var wave: float = sin(k * PI)
		sx = 1.0 - 0.08 * wave
		sy = 1.0 + 0.10 * wave
	else:
		var breathe: float = sin(_t * 2.4) * 0.015
		sx = 1.0 + breathe
		sy = 1.0 - breathe
	_spr.scale = Vector2(SPRITE_SCALE.x * sx, SPRITE_SCALE.y * sy)


func interact(_player: Node) -> void:
	if _cooldown > 0.0 or _talking:
		return
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if h.dialogue_ui != null and h.dialogue_ui.is_open:
			return
		_cooldown = INTERACT_COOLDOWN
		_wave_t = WAVE_DURATION
		_bounce_t = 0.28
		_spawn_heart_burst()
		if _sfx != null and _sfx.stream != null:
			_sfx.pitch_scale = randf_range(1.42, 1.62)
			_sfx.play()
		if h.dialogue_ui != null:
			_talking = true
			h.dialogue_ui.dialogue_finished.connect(func() -> void:
				if is_instance_valid(self):
					_talking = false
					_wave_t = 0.45, CONNECT_ONE_SHOT)
			h.show_dialogue(_build_village_guide_lines())
			return

	_cooldown = INTERACT_COOLDOWN
	_wave_t = WAVE_DURATION
	_bounce_t = 0.28
	_spawn_heart_burst()
	if _sfx != null and _sfx.stream != null:
		_sfx.pitch_scale = randf_range(1.42, 1.62)
		_sfx.play()


func _build_village_guide_lines() -> Array[Dictionary]:
	var base: Dictionary = {
		"speaker": "KANZI",
		"portrait": _portrait_tex,
		"voice": "default",
		"pitch": 1.24,
		"name_color": Color(1.0, 0.86, 0.34),
		"border_color": Color(0.28, 0.56, 0.88),
	}
	var texts: Array[String] = [
		"Hey there, old friend! Just down the path to the south is your Cottage — head into the basement inside whenever you're ready for the Hollow Portal.",
		"Follow the road east to reach Oakhaven Square. Our Town Merchant waits by the cobblestones to trade Gold, Shards, and Souls for new spells and upgrades.",
		"The Notice Board stands right in the middle of the square. The Hollow Crown Inn to the north and the Smithy further east have been locked tight since the curfew.",
		"Straight south down the main road is the Capital Gate — sealed until the rift is closed. Stop by my stump anytime you want a reminder!",
	]
	var lines: Array[Dictionary] = []
	for txt: String in texts:
		var entry: Dictionary = base.duplicate()
		entry["text"] = txt
		lines.append(entry)
	return lines


func _spawn_heart_burst() -> void:
	# Ana büyük piksel kalp
	_hearts.append({
		"pos": Vector2(0.0, -34.0),
		"vel_y": -24.0,
		"drift": randf_range(-3.0, 3.0),
		"phase": randf() * TAU,
		"age": 0.0,
		"life": 1.15,
		"scale": 1.15,
		"tint": Color(1.0, 0.96, 0.98),
	})
	# İki küçük eşlikçi kalp
	for side: float in [-1.0, 1.0]:
		_hearts.append({
			"pos": Vector2(side * randf_range(6.0, 10.0), randf_range(-31.0, -27.0)),
			"vel_y": -randf_range(18.0, 23.0),
			"drift": side * randf_range(5.0, 9.0),
			"phase": randf() * TAU,
			"age": -randf_range(0.06, 0.14),
			"life": randf_range(0.85, 1.05),
			"scale": randf_range(0.62, 0.78),
			"tint": Color(1.0, 0.78, 0.88),
		})
	if _hearts_layer != null:
		_hearts_layer.queue_redraw()


func _update_hearts(delta: float) -> void:
	if _hearts.is_empty():
		return
	var i: int = _hearts.size() - 1
	while i >= 0:
		var h: Dictionary = _hearts[i]
		h["age"] = float(h["age"]) + delta
		if float(h["age"]) >= float(h["life"]):
			_hearts.remove_at(i)
		else:
			_hearts[i] = h
		i -= 1
	if _hearts_layer != null:
		_hearts_layer.queue_redraw()


func _draw_hearts() -> void:
	if _hearts_layer == null or _heart_tex == null:
		return
	var base_w: float = float(_heart_tex.get_width())
	var base_h: float = float(_heart_tex.get_height())
	for h: Dictionary in _hearts:
		var age: float = float(h["age"])
		if age < 0.0:
			continue
		var life: float = float(h["life"])
		var k: float = clampf(age / life, 0.0, 1.0)
		var origin: Vector2 = h["pos"] as Vector2
		var sway: float = sin(age * 5.2 + float(h["phase"])) * 2.5
		var pos: Vector2 = origin + Vector2(float(h["drift"]) * k + sway, float(h["vel_y"]) * age)
		var pop: float = minf(age / 0.12, 1.0)
		var overshoot: float = 1.0 + 0.22 * sin(pop * PI) if age < 0.18 else 1.0
		var s: float = float(h["scale"]) * pop * overshoot
		var alpha: float = clampf(1.0 - maxf(k - 0.58, 0.0) / 0.42, 0.0, 1.0)
		var tint: Color = h["tint"] as Color
		tint.a = alpha
		var sz: Vector2 = Vector2(base_w * s, base_h * s)
		_hearts_layer.draw_texture_rect(_heart_tex, Rect2(pos - sz * 0.5, sz), false, tint)


static func _build_pixel_heart_texture() -> ImageTexture:
	# 11x10 net piksel-art kalp (koyu dış hat, canlı pembe-kırmızı dolgu, parlak nokta)
	var rows: PackedStringArray = PackedStringArray([
		"..OO...OO..",
		".ORR0.0RRO.",
		"ORWWRORRRRO",
		"ORWWRRRRRRO",
		"ORRRRRRRRRO",
		".ORRRRRRRO.",
		"..ORRRRRO..",
		"...ORRRO...",
		"....ORO....",
		".....O.....",
	])
	var w: int = rows[0].length()
	var h: int = rows.size()
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col_outline: Color = Color(0.28, 0.04, 0.12, 1.0)
	var col_fill: Color = Color(0.96, 0.22, 0.42, 1.0)
	var col_hi: Color = Color(1.0, 0.78, 0.86, 1.0)
	for y: int in range(h):
		var line: String = rows[y]
		for x: int in range(w):
			var ch: String = line.substr(x, 1)
			if ch == "O" or ch == "0":
				img.set_pixel(x, y, col_outline)
			elif ch == "R":
				img.set_pixel(x, y, col_fill)
			elif ch == "W":
				img.set_pixel(x, y, col_hi)
	return ImageTexture.create_from_image(img)


class _InteractProxy extends Area2D:
	var target: KanziNpc

	func interact(player: Node) -> void:
		if target != null and is_instance_valid(target):
			target.interact(player)
