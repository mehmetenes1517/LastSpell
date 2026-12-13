class_name Checkpoint
extends StaticBody2D
## Kontrol noktası (kafatası mangal). E ile yakılır; her nokta yalnızca bir kez yakılabilir.
## Ölünce / R ile doğma noktası SON yakılan kontrol noktasıdır. Yanmış eskiler yanık kalır ama sönükleşir.

signal lit(checkpoint: Checkpoint)

const FRAMES: SpriteFrames = preload("res://Assets/Animations/checkpoint_frames.tres")
const SFX_IGNITE: AudioStream = preload("res://Assets/SFX/Spell/MainSpell/Firebuff 1.wav")
const FEET_OFFSET: float = -19.0   ## 24x40 karede ayaklar alt kenardan 1 px yukarıda

@export var spawn_offset: Vector2 = Vector2(0, 18)
@export var start_lit: bool = false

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
	if start_lit:
		is_lit = true
		is_active = true
		_flare = 0.55
		_sprite.play("ignite")
	else:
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
	if not is_lit:
		var p: Player = get_tree().get_first_node_in_group("player") as Player
		if p != null and is_instance_valid(p) and not p.is_dead and _is_player_in_my_room(p):
			ignite_for(p)
	if _sprite != null and is_lit and not _sprite.animation == &"ignite":
		# Aktif olmayan eski noktalar biraz sönük
		var target: Color = Color.WHITE if is_active else Color(0.72, 0.8, 0.9)
		_sprite.modulate = _sprite.modulate.lerp(target, 0.15)
		_sprite.scale = Vector2.ONE * (1.0 + _flare * 0.3)
	queue_redraw()


func _is_player_in_my_room(p: Player) -> bool:
	var d: Dungeon = get_tree().get_first_node_in_group("dungeon") as Dungeon
	if d != null and d.layout != null:
		var my_cell: Vector2i = d.world_to_cell(global_position)
		if d.world_to_cell(p.global_position) != my_cell:
			return false
		var r: DungeonLayout.Room = d.layout.get_room(my_cell)
		if r != null:
			var room_px: Rect2 = Rect2(
				Vector2(r.rect.position * Dungeon.TILE),
				Vector2(r.rect.size * Dungeon.TILE)
			)
			return room_px.has_point(p.global_position)
		return true
	return global_position.distance_to(p.global_position) <= 110.0


## Her kontrol noktası yalnızca bir kez yakılabilir (odaya girince otomatik veya E ile).
func interact(player: Node) -> void:
	var p: Player = player as Player
	if p != null:
		ignite_for(p)


func ignite_for(p: Player) -> void:
	if p == null or is_lit:
		return
	is_lit = true
	_flare = 0.65
	_sprite.play("ignite")
	for c: Node in get_tree().get_nodes_in_group("checkpoint"):
		if c is Checkpoint:
			(c as Checkpoint).is_active = (c == self)
	p.set_checkpoint(global_position + spawn_offset)
	Sfx.play_at(self, global_position, SFX_IGNITE, -4.0, 0.05, 1.1)
	if get_parent() != null:
		HitSparks.spawn(get_parent(), global_position + Vector2(0, -18), Color(0.50, 0.92, 1.0), 10)
		DamageNumber.spawn(get_parent(), global_position + Vector2(0, -24), "CHECKPOINT", Color(0.58, 0.96, 1.0), 8)
	lit.emit(self)
	var cam: GameCamera = GameCamera.get_current(self)
	if cam != null:
		cam.add_trauma(0.30)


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
