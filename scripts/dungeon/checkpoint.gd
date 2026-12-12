class_name Checkpoint
extends StaticBody2D
## Kontrol noktası (kafatası mangal). E ile yakılır; her nokta yalnızca bir kez yakılabilir.
## Ölünce / R ile doğma noktası SON yakılan kontrol noktasıdır. Yanmış eskiler yanık kalır ama sönükleşir.

signal lit(checkpoint: Checkpoint)

const FRAMES: SpriteFrames = preload("res://Assets/Animations/checkpoint_frames.tres")
const FEET_OFFSET: float = -19.0   ## 24x40 karede ayaklar alt kenardan 1 px yukarıda

@export var spawn_offset: Vector2 = Vector2(0, 18)

var is_lit: bool = false
var is_active: bool = false   ## son yakılan = doğma noktası

var _sprite: AnimatedSprite2D
var _t: float = 0.0
var _flare: float = 0.0


func _ready() -> void:
	add_to_group("checkpoint")
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(0, FEET_OFFSET)
	add_child(_sprite)
	_sprite.animation_finished.connect(_on_animation_finished)
	_sprite.play("off")
	if get_node_or_null("CollisionShape2D") == null:
		var cs: CollisionShape2D = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = Vector2(14, 6)
		cs.shape = shape
		cs.position = Vector2(0, -3)
		add_child(cs)


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta, 0.0)
	if _sprite != null and is_lit and not _sprite.animation == &"ignite":
		# Aktif olmayan eski noktalar biraz sönük
		var target: Color = Color.WHITE if is_active else Color(0.72, 0.8, 0.9)
		_sprite.modulate = _sprite.modulate.lerp(target, 0.15)
		_sprite.scale = Vector2.ONE * (1.0 + _flare * 0.3)
	queue_redraw()


## Her kontrol noktası yalnızca bir kez yakılabilir.
func interact(player: Node) -> void:
	var p: Player = player as Player
	if p == null:
		return
	if is_lit:
		var hud: Node = get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("show_message"):
			hud.show_message("Bu kontrol noktası zaten yandı", 1.2)
		return
	is_lit = true
	_flare = 0.6
	_sprite.play("ignite")
	for c: Node in get_tree().get_nodes_in_group("checkpoint"):
		if c is Checkpoint:
			(c as Checkpoint).is_active = (c == self)
	p.set_checkpoint(global_position + spawn_offset)
	lit.emit(self)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.35)


func _on_animation_finished() -> void:
	if _sprite.animation == &"ignite":
		_sprite.play("burn")


func _draw() -> void:
	draw_rect(Rect2(-9, -2, 18, 4), Color(0, 0, 0, 0.3))
	if is_lit:
		# Zemine yayılan soğuk mavi ışık halesi (aktif nokta daha geniş)
		var f: float = sin(_t * 8.0) * 0.8 + sin(_t * 4.7) * 0.6
		var halo: float = 26.0 if is_active else 17.0
		draw_circle(Vector2(0, -3), halo + f + _flare * 10.0, Color(0.35, 0.7, 1.0, 0.07))
		draw_circle(Vector2(0, -3), halo * 0.55 + f * 0.5, Color(0.5, 0.85, 1.0, 0.08))
