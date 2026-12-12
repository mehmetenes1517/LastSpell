class_name DungeonProp
extends StaticBody2D
## Zindan 1 kırılmaz dekor ve mobilya bileşeni (kitaplıklar, büyü masaları, örümcek ağları).
## Bilerek hit_by_melee / hit_by_spell içermez: ASLA kırılmaz ve vurulunca kızarmaz!

const OBJECTS2_TEX: Texture2D = preload("res://Assets/Tiles/Objects2.png")
const WEB_TEX: Texture2D = preload("res://Assets/Tiles/web.png")

## Kırılmaz kitaplıklar (Objects2.png)
const BOOKSHELF_REGIONS: Array[Rect2] = [
	Rect2(21, 256, 37, 40),
	Rect2(67, 254, 26, 42),
	Rect2(133, 256, 37, 40),
	Rect2(179, 254, 26, 42),
]

## Kırılmaz karanlık ritüel / okuma masaları (Objects2.png)
const TABLE_REGIONS: Array[Rect2] = [
	Rect2(16, 321, 32, 27),
	Rect2(64, 312, 32, 32),
	Rect2(113, 314, 47, 30),
	Rect2(225, 311, 47, 33),
]

## Köşe örümcek ağları (web.png — çarpışmasız dekor)
const WEB_REGIONS: Array[Rect2] = [
	Rect2(16, 10, 34, 38),
	Rect2(80, 8, 34, 38),
	Rect2(206, 72, 26, 26),
]

var tex: Texture2D = OBJECTS2_TEX
var region: Rect2 = Rect2(21, 256, 37, 40)
var flip_h: bool = false
var solid: bool = true
var col_size: Vector2 = Vector2(28, 12)
var lore_whisper: String = ""


func configure(p_tex: Texture2D, p_region: Rect2, p_solid: bool, p_col_size: Vector2 = Vector2(26, 12), p_flip_h: bool = false, p_whisper: String = "") -> void:
	tex = p_tex
	region = p_region
	solid = p_solid
	col_size = p_col_size
	flip_h = p_flip_h
	lore_whisper = p_whisper


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if solid:
		collision_layer = 1
		collision_mask = 0
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = col_size
		cs.shape = rect
		cs.position = Vector2(0, -col_size.y * 0.5)
		add_child(cs)
	else:
		collision_layer = 0
		collision_mask = 0
		z_index = -2
	queue_redraw()


func interact(_player: Node) -> void:
	if lore_whisper == "":
		return
	var hud_node: Node = get_tree().get_first_node_in_group("hud")
	if hud_node != null and hud_node.has_method("show_message"):
		hud_node.show_message(lore_whisper, 2.6)


func _draw() -> void:
	if tex == null:
		return
	if solid:
		draw_rect(Rect2(-col_size.x * 0.5 - 1.0, -2.0, col_size.x + 2.0, 4.0), Color(0, 0, 0, 0.32))
	var dst: Rect2 = Rect2(-region.size.x * 0.5, -region.size.y, region.size.x, region.size.y)
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect_region(tex, dst, region)
