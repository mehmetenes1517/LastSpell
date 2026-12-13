class_name HouseProp
extends StaticBody2D
## Büyücünün Evi dekoratif ve etkileşimli eşya bileşeni (wizards_house_tileset_256x256.png).
## Tek veya çok karolu (1x2 yatak/dolap/kitaplık, 2x1 simya masası) mobilyaları Y-sort'a uygun çizer.

const TILESET_TEX: Texture2D = preload("res://Assets/Wizard_House/wizards_house_tileset_256x256.png")
const TILE_SIZE: int = 32
static var _glow_tex: ImageTexture


static func get_soft_glow_texture() -> ImageTexture:
	if _glow_tex == null:
		var sz: int = 64
		var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var half: float = float(sz) * 0.5
		for y: int in sz:
			for x: int in sz:
				var dx: float = (float(x) + 0.5 - half) / half
				var dy: float = (float(y) + 0.5 - half) / half
				var d: float = sqrt(dx * dx + dy * dy)
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				a = a * a * a
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex

## Çizilecek karo koordinatları (32x32 ızgara): [Vector2i(col, row), ...]
var tiles: Array[Vector2i] = []
## Karo dizilimi: grid genişliği (ör. masa = 2, yatak = 1)
var grid_cols: int = 1
var grid_rows: int = 1

var collidable: bool = true
var col_size: Vector2 = Vector2(24, 12)
var col_offset: Vector2 = Vector2(0, -6)

var interact_message: String = ""
var opens_grimoire: bool = false

var glow_color: Color = Color(0, 0, 0, 0)
var glow_radius: float = 0.0
var glow_offset: Vector2 = Vector2(0, -16)

var _t: float = 0.0
var _col_shape: CollisionShape2D


func configure(
	tile_list: Array[Vector2i],
	cols: int = 1,
	rows: int = 1,
	is_solid: bool = true,
	footprint: Vector2 = Vector2(24, 12),
	msg: String = "",
	grimoire: bool = false,
	glow: Color = Color(0, 0, 0, 0),
	glow_rad: float = 0.0
) -> void:
	tiles = tile_list
	grid_cols = maxi(cols, 1)
	grid_rows = maxi(rows, 1)
	collidable = is_solid
	col_size = footprint
	col_offset = Vector2(0, -footprint.y * 0.5)
	interact_message = msg
	opens_grimoire = grimoire
	glow_color = glow
	glow_radius = glow_rad


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_t = randf() * TAU
	if collidable or interact_message != "" or opens_grimoire:
		_col_shape = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = col_size
		_col_shape.shape = rect
		_col_shape.position = col_offset
		add_child(_col_shape)
		if not collidable:
			# Çarpışma olmasın ama etkileşim alanı (mask 1) yakalasın
			collision_layer = 0
			collision_mask = 0
			var area: Area2D = Area2D.new()
			area.collision_layer = 1
			area.collision_mask = 0
			var acs: CollisionShape2D = CollisionShape2D.new()
			var arect: RectangleShape2D = RectangleShape2D.new()
			arect.size = col_size
			acs.shape = arect
			acs.position = col_offset
			area.add_child(acs)
			add_child(area)
			area.set_meta("prop_owner", self)
			_col_shape.disabled = true
	else:
		collision_layer = 0
		collision_mask = 0
	queue_redraw()


func _process(delta: float) -> void:
	if glow_radius > 0.0:
		_t += delta
		queue_redraw()


func interact(_player: Node) -> void:
	if opens_grimoire:
		var hud_node: Node = get_tree().get_first_node_in_group("hud")
		if hud_node != null and hud_node is HUD:
			var h: HUD = hud_node as HUD
			if h.grimoire_ui != null:
				h.grimoire_ui.toggle()
			if interact_message != "":
				h.show_message(interact_message, 2.5)
		return
	if interact_message != "":
		var hud_node: Node = get_tree().get_first_node_in_group("hud")
		if hud_node != null and hud_node is HUD:
			var h: HUD = hud_node as HUD
			if h.dialogue_ui != null:
				h.say("ELDER MAGE", interact_message, "wizard", "wizard")
				return
		if hud_node != null and hud_node.has_method("show_message"):
			hud_node.show_message(interact_message, 2.8)


func _draw() -> void:
	var total_w: float = float(grid_cols * TILE_SIZE)
	var total_h: float = float(grid_rows * TILE_SIZE)

	# Yumuşak zemin gölgesi (sadece görünür katı mobilyalarda)
	if collidable and not tiles.is_empty():
		draw_rect(Rect2(-col_size.x * 0.5 - 1.0, -3.0, col_size.x + 2.0, 5.0), Color(0, 0, 0, 0.28))

	# Yumuşak radyal ortam ışığı (mum veya Boşluk parıltısı)
	if glow_radius > 0.0 and glow_color.a > 0.0:
		var flicker: float = 0.9 + 0.1 * sin(_t * 5.2)
		var r: float = glow_radius * flicker
		var col: Color = Color(glow_color.r, glow_color.g, glow_color.b, glow_color.a * flicker)
		draw_texture_rect(get_soft_glow_texture(), Rect2(glow_offset - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, col)

	# Karoları orijin alt-orta olacak şekilde çiz
	var start_x: float = -total_w * 0.5
	var start_y: float = -total_h
	for i: int in tiles.size():
		var col: int = i % grid_cols
		var row: int = i / grid_cols
		var tile_coord: Vector2i = tiles[i]
		var src: Rect2 = Rect2(tile_coord.x * TILE_SIZE, tile_coord.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		var dst: Rect2 = Rect2(start_x + col * TILE_SIZE, start_y + row * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		draw_texture_rect_region(TILESET_TEX, dst, src)
