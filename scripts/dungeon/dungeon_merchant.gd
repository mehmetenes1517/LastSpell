class_name DungeonMerchant
extends StaticBody2D
## Zindan Tüccarı (dungeon_merchant_sheet.png: 128x64, 2 satır x 4 kare 32x32).
## Satır 0: sakin bekleme (parlayan beyaz gözler ve küçük kesesi).
## Satır 1: saldırıya uğrarsa barışçıldır — karşılık vermez, beyaz sisin içinde kaybolur!

signal vanished()

const SHEET_TEX: Texture2D = preload("res://Assets/Animations/dungeon_merchant_sheet.png")
const FRAME_SIZE: int = 32
const IDLE_FRAMES: int = 4
const VANISH_FRAMES: int = 4
const VANISH_DURATION: float = 0.56
## Second melee hit inside this window (seconds) makes him vanish
const WARN_WINDOW: float = 2.5

var _t: float = 0.0
var _player_near: bool = false
var _vanishing: bool = false
var _vanish_t: float = 0.0
var _col: CollisionShape2D
var _hint: Label
var _warn_t: float = 0.0
var _flinch: float = 0.0
var _greeted: bool = false


func _ready() -> void:
	add_to_group("merchant")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 1
	collision_mask = 0
	_t = randf() * TAU

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(18, 10)
	_col.shape = rect
	_col.position = Vector2(0, -5)
	add_child(_col)

	_hint = Label.new()
	_hint.text = "[E]"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-16, -34)
	_hint.size = Vector2(32, 12)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.modulate.a = 0.0
	add_child(_hint)


func _process(delta: float) -> void:
	_t += delta
	_warn_t = maxf(_warn_t - delta, 0.0)
	_flinch = maxf(_flinch - delta * 4.0, 0.0)
	if _vanishing:
		_vanish_t += delta
		_hint.modulate.a = 0.0
		if _vanish_t >= VANISH_DURATION:
			queue_free()
			return
		queue_redraw()
		return

	var p: Player = get_tree().get_first_node_in_group("player") as Player
	if p != null and is_instance_valid(p):
		_player_near = global_position.distance_to(p.global_position) < 42.0
	else:
		_player_near = false
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _player_near else 0.0, delta * 5.0)
	queue_redraw()


func interact(_player: Node) -> void:
	if _vanishing:
		return
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if not _greeted and h.dialogue_ui != null:
			_greeted = true
			h.dialogue_ui.dialogue_finished.connect(func() -> void:
				if is_instance_valid(self) and not _vanishing and not h.dialogue_ui.was_dismissed and h.merchant_ui != null:
					h.merchant_ui.open_shop(), CONNECT_ONE_SHOT)
			h.show_dialogue([{
				"speaker": "DUNGEON MERCHANT",
				"portrait": "merchant",
				"voice": "merchant",
				"text": "Two souls stitched into one trembling shell... Show me your coin and Hollow remnants.",
			}])
			return
		if h.merchant_ui != null:
			h.merchant_ui.open_shop()


## He never fights back. A deliberate melee strike makes him flinch and warn you;
## a second strike within the warning window and he dissolves into white mist for good.
## Spells (Soul Tether clicks) and AoE skills (Whirl, Shatter, Razor Chain...) are ignored,
## so the only shop of the run can't be lost to a stray click or splash.
func hit_by_melee(_attacker: Node) -> void:
	if _vanishing:
		return
	if _warn_t > 0.0:
		_vanish_into_fog()
		return
	_warn_t = WARN_WINDOW
	_flinch = 1.0
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -12), Color(0.92, 0.96, 1.0), 4)
		DamageNumber.spawn(get_parent(), global_position + Vector2(0, -34), "DON'T!", Color(0.85, 0.95, 1.0), 8)


func hit_by_spell(_spell: Node) -> void:
	pass


func take_skill_damage(_amount: int, _knockback: Vector2, _source: String = "skill", _attacker: Node = null) -> bool:
	return false


func _vanish_into_fog() -> void:
	if _vanishing:
		return
	_vanishing = true
	_vanish_t = 0.0
	collision_layer = 0
	if _col != null:
		_col.set_deferred("disabled", true)
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node is HUD:
		var h: HUD = hud_node as HUD
		if h.merchant_ui != null and h.merchant_ui.is_open:
			h.merchant_ui.close_shop()
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -12), Color(0.92, 0.96, 1.0), 10)
	vanished.emit()


func _draw() -> void:
	if _vanishing:
		var k: float = clampf(_vanish_t / VANISH_DURATION, 0.0, 1.0)
		var f: int = mini(int(floor(k * float(VANISH_FRAMES))), VANISH_FRAMES - 1)
		var src_v: Rect2 = Rect2(float(f * FRAME_SIZE), float(FRAME_SIZE), float(FRAME_SIZE), float(FRAME_SIZE))
		var alpha: float = clampf(1.0 - maxf(k - 0.65, 0.0) / 0.35, 0.0, 1.0)
		draw_texture_rect_region(SHEET_TEX, Rect2(-16.0, -30.0, 32.0, 32.0), src_v, Color(1, 1, 1, alpha))
		return

	var pulse: float = 0.85 + 0.15 * sin(_t * 3.0)
	# Hafif soğuk beyaz aura
	var glow_r: float = 24.0 * pulse
	draw_texture_rect(HouseProp.get_soft_glow_texture(),
		Rect2(Vector2(-glow_r, -glow_r - 12.0), Vector2(glow_r * 2.0, glow_r * 2.0)),
		false, Color(0.75, 0.92, 1.0, 0.16 * pulse))

	# Satır 0: 4 kare sakin bekleme animasyonu (32x32)
	var idx: int = int(floor(_t * 4.5)) % IDLE_FRAMES
	var src: Rect2 = Rect2(float(idx * FRAME_SIZE), 0.0, float(FRAME_SIZE), float(FRAME_SIZE))
	# Flinch: small shake + pale flash right after a warning hit
	var shake: float = sin(_t * 70.0) * 1.5 * _flinch
	var tint: Color = Color.WHITE.lerp(Color(1.4, 1.4, 1.6), _flinch)
	draw_texture_rect_region(SHEET_TEX, Rect2(-16.0 + shake, -30.0, 32.0, 32.0), src, tint)
