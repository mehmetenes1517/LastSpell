class_name Bonfire
extends StaticBody2D
## Dark Souls tarzı dinlenme noktası. E ile yak -> checkpoint olur, karanlık barı sıfırlanır.

signal lit(bonfire: Bonfire)

@export var spawn_offset: Vector2 = Vector2(0, 20)

const FIRE_TEX: Texture2D = preload("res://Assets/Tiles/fire_animation.png")

var is_lit: bool = false:
	set(value):
		is_lit = value
		_refresh_sprite()
var _t: float = 0.0
var _flare: float = 0.0
var _sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("bonfire")
	# fire_animation.png: mangal sütunu (x 80..128), 6 kare x 48 px
	var frames: SpriteFrames = SpriteFrames.new()
	frames.set_animation_speed("default", 9.0)
	for i: int in 6:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = FIRE_TEX
		at.region = Rect2(80, i * 48, 48, 48)
		frames.add_frame("default", at)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(0, -14)   # mangalın tabanı node orijininde
	add_child(_sprite)
	_refresh_sprite()


func _refresh_sprite() -> void:
	if _sprite == null:
		return
	if is_lit:
		_sprite.modulate = Color.WHITE
		_sprite.play()
	else:
		# Sönük: soğuk, karanlık mangal
		_sprite.stop()
		_sprite.frame = 0
		_sprite.modulate = Color(0.32, 0.3, 0.38)


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta, 0.0)
	if _sprite != null and is_lit:
		_sprite.scale = Vector2.ONE * (1.0 + _flare * 0.35)
	queue_redraw()


## Yanan ateşler yanık kalır ama sadece SON yakılan doğma noktasıdır.
var is_active: bool = false


## Her ateş yalnızca bir kez yakılabilir.
func interact(player: Node) -> void:
	var p: Player = player as Player
	if p == null:
		return
	if is_lit:
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("show_message"):
			hud.show_message("Bu ateş zaten yandı", 1.2)
		return
	is_lit = true
	_flare = 0.6
	# Sadece bu ateş aktif doğma noktası
	for b: Node in get_tree().get_nodes_in_group("bonfire"):
		if b is Bonfire:
			(b as Bonfire).is_active = (b == self)
	p.set_checkpoint(global_position + spawn_offset)
	lit.emit(self)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.35)


func _draw() -> void:
	draw_rect(Rect2(-9, -2, 18, 4), Color(0, 0, 0, 0.3))
	if is_lit:
		# Yerde titreşen sıcak ışık halesi
		var f: float = sin(_t * 9.0) * 0.8 + sin(_t * 5.3) * 0.6
		# Aktif (son yakılan) ateşin halesi daha geniş
		var halo: float = 26.0 if is_active else 18.0
		draw_circle(Vector2(0, -2), halo + f + _flare * 10.0, Color(1.0, 0.55, 0.2, 0.08))
		draw_circle(Vector2(0, -2), 12.0 + f * 0.5, Color(1.0, 0.6, 0.25, 0.1))
