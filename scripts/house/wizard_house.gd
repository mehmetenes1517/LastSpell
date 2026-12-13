class_name WizardHouse
extends Node2D
## Yaşlı Büyücünün Evi (1. Kat + Bodrum).
## Oyunun başlangıç alanı: 1. Katta uyku odası ve örümcek ağlı 2. kat merdiveni,
## bodrumda ise yanlış giden ritüelin izleri ve 1. Zindan'a açılan Boşluk Portalı bulunur.

const DUNGEON_SCENE: String = "res://scenes/dungeon.tscn"
const VILLAGE_SCENE: String = "res://scenes/village.tscn"
const TITLE_SCENE: String = "res://scenes/title_screen.tscn"
const TILESET_TEX: Texture2D = preload("res://Assets/Wizard_House/wizards_house_tileset_256x256.png")

const TILE: int = 32
const SRC_ID: int = 0
const VOID_COLOR: Color = Color(0.055, 0.06, 0.082, 1.0)

# --- 1. Kat (Ahşap) karo koordinatları ---
const T_WOOD_FLOOR_A: Vector2i = Vector2i(0, 0)
const T_WOOD_FLOOR_B: Vector2i = Vector2i(1, 0)
const T_WOOD_FLOOR_C: Vector2i = Vector2i(0, 6)
const T_CARPET: Vector2i = Vector2i(2, 0)
const T_VOID: Vector2i = Vector2i(3, 0)
const T_WOOD_TOP: Vector2i = Vector2i(4, 0)
const T_WOOD_WALL: Vector2i = Vector2i(5, 0)
const T_WOOD_WALL_CRACK: Vector2i = Vector2i(6, 0)
const T_WOOD_WINDOW: Vector2i = Vector2i(7, 0)
const T_WOOD_DOOR: Vector2i = Vector2i(0, 1)
const T_STAIRS_UP_WEB: Vector2i = Vector2i(1, 1)
const T_TRAPDOOR_DOWN: Vector2i = Vector2i(2, 1)
const T_WOOD_SIDE_L: Vector2i = Vector2i(6, 6)
const T_WOOD_SIDE_R: Vector2i = Vector2i(7, 6)
const T_WOOD_BOTTOM: Vector2i = Vector2i(2, 7)

# --- Bodrum (Koyu Taş) karo koordinatları ---
const T_STONE_FLOOR_A: Vector2i = Vector2i(0, 3)
const T_STONE_FLOOR_B: Vector2i = Vector2i(1, 3)
const T_STONE_FLOOR_C: Vector2i = Vector2i(2, 3)
const T_STONE_FLOOR_D: Vector2i = Vector2i(1, 6)
const T_FLOOR_VOID_CRACK: Vector2i = Vector2i(3, 3)
const T_STONE_TOP: Vector2i = Vector2i(4, 3)
const T_STONE_WALL: Vector2i = Vector2i(5, 3)
const T_STONE_WALL_MOSS: Vector2i = Vector2i(6, 3)
const T_STONE_GRATE: Vector2i = Vector2i(7, 3)
const T_STAIRS_UP_STONE: Vector2i = Vector2i(0, 4)
const T_STONE_SIDE_L: Vector2i = Vector2i(0, 7)
const T_STONE_SIDE_R: Vector2i = Vector2i(1, 7)
const T_STONE_BOTTOM: Vector2i = Vector2i(3, 7)

## Bodrumun ızgaradaki yatay ofseti (1. Kattan kamera dışında tamamen ayrı)
const BASEMENT_OX: int = 24

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $World/WallLayer
@onready var content: Node2D = $World/Content
@onready var player: Player = $World/Player
@onready var hud: HUD = $HUD

static var _intro_dialogue_played: bool = false

var _stairs_down: HouseStairs
var _stairs_up: HouseStairs
var _front_door: HouseStairs
var _portal: BasementPortal
var _fade_rect: ColorRect
var _transitioning: bool = false


func _ready() -> void:
	var bg: ColorRect = get_node_or_null("Background/ColorRect") as ColorRect
	if bg != null:
		# Tileset'in (3,0) boşluk karosuyla birebir aynı arka plan rengi (sıfır dikiş)
		var img: Image = TILESET_TEX.get_image()
		bg.color = img.get_pixel(100, 10) if img != null else VOID_COLOR

	_setup_tileset()
	_build_first_floor()
	_build_basement()
	_setup_fade_overlay()

	# Evde prosedürel zindan haritası yok
	if hud != null and hud.minimap != null:
		hud.minimap.visible = false

	# Oyuncuyu 1. Katta yatağının yanına (veya dış köyden döndüyse ön kapıya) yerleştir
	var start_pos: Vector2 = _tile_center(3, 3) + Vector2(-8, 12)
	if GameConfig.house_spawn_at_door:
		GameConfig.house_spawn_at_door = false
		start_pos = Vector2(144, 92)
		if _front_door != null:
			_front_door.start_cooldown(0.9, true)
	player.global_position = start_pos
	player.respawn_point = start_pos
	player.facing = Vector2.DOWN
	player.reset_physics_interpolation()
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.snap_to_target()

	# Giriş kararmasından yumuşak açılış
	_fade_rect.color.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.45)
	if not _intro_dialogue_played and hud != null and hud.dialogue_ui != null:
		_intro_dialogue_played = true
		tw.tween_callback(func() -> void:
			if is_inside_tree() and hud != null and hud.dialogue_ui != null:
				hud.show_dialogue([
					{
						"speaker": "ELDER MAGE",
						"portrait": "wizard",
						"voice": "wizard",
						"text": "My head... That last incantation tore something open. I can still feel him breathing inside my ribs.",
					},
					{
						"speaker": "OVERN",
						"portrait": "warrior",
						"voice": "warrior",
						"text": "You dragged me out of the dark, old man. Descend to the basement rift—and let me carve a path back.",
					},
				]))


func _tile_center(tx: int, ty: int) -> Vector2:
	return Vector2((float(tx) + 0.5) * TILE, (float(ty) + 0.5) * TILE)


## 1. Kat ahşap, Bodrum taş zemin adım sesleri için yüzey döndürür
func get_footstep_surface(world_pos: Vector2) -> String:
	return "stone" if world_pos.x >= float(BASEMENT_OX * TILE) else "wood"


func _setup_tileset() -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = TILESET_TEX
	src.texture_region_size = Vector2i(TILE, TILE)
	# Kaynak önce TileSet'e eklenmeli ki physics layer 0 TileData üzerinde hazır olsun
	ts.add_source(src, SRC_ID)

	var h: float = TILE * 0.5
	var full_box: PackedVector2Array = PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var bottom_box: PackedVector2Array = PackedVector2Array([
		Vector2(-h, -6.0), Vector2(h, -6.0), Vector2(h, h), Vector2(-h, h)])
	var stairs_top_box: PackedVector2Array = PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, 0.0), Vector2(-h, 0.0)])

	var floor_tiles: Array[Vector2i] = [
		T_WOOD_FLOOR_A, T_WOOD_FLOOR_B, T_WOOD_FLOOR_C, T_CARPET, T_VOID, T_TRAPDOOR_DOWN,
		T_WOOD_TOP, T_STONE_TOP,
		T_STONE_FLOOR_A, T_STONE_FLOOR_B, T_STONE_FLOOR_C, T_STONE_FLOOR_D, T_FLOOR_VOID_CRACK,
	]
	for t: Vector2i in floor_tiles:
		src.create_tile(t)

	var solid_walls: Array[Vector2i] = [
		T_WOOD_WALL, T_WOOD_WALL_CRACK, T_WOOD_WINDOW, T_WOOD_DOOR, T_STAIRS_UP_WEB,
		T_WOOD_SIDE_L, T_WOOD_SIDE_R,
		T_STONE_WALL, T_STONE_WALL_MOSS, T_STONE_GRATE,
		T_STONE_SIDE_L, T_STONE_SIDE_R,
	]
	for t: Vector2i in solid_walls:
		src.create_tile(t)
		var td: TileData = src.get_tile_data(t, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, full_box)

	for t: Vector2i in [T_WOOD_BOTTOM, T_STONE_BOTTOM]:
		src.create_tile(t)
		var td: TileData = src.get_tile_data(t, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, bottom_box)

	# Bodrum merdiveninde oyuncunun alt basamağa basabilmesi için üst yarı çarpışmalı
	src.create_tile(T_STAIRS_UP_STONE)
	var td_st: TileData = src.get_tile_data(T_STAIRS_UP_STONE, 0)
	td_st.add_collision_polygon(0)
	td_st.set_collision_polygon_points(0, 0, stairs_top_box)

	floor_layer.tile_set = ts
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall_layer.tile_set = ts
	wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _build_first_floor() -> void:
	# 1. Kat: x = 0..9, y = 0..6 (iç alan x = 1..8, y = 2..5)
	for x: int in range(1, 9):
		floor_layer.set_cell(Vector2i(x, 0), SRC_ID, T_WOOD_TOP)
		wall_layer.set_cell(Vector2i(x, 6), SRC_ID, T_WOOD_BOTTOM)

	# Kuzey duvarı: pencere, ön kapı, örümcek ağlı 2. kat merdiveni
	var north_row: Array[Vector2i] = [
		T_WOOD_WALL, T_WOOD_WINDOW, T_WOOD_WALL_CRACK, T_WOOD_DOOR,
		T_WOOD_WALL, T_WOOD_WINDOW, T_STAIRS_UP_WEB, T_WOOD_WALL,
	]
	for i: int in north_row.size():
		wall_layer.set_cell(Vector2i(1 + i, 1), SRC_ID, north_row[i])

	# Yan ahşap duvarlar
	for y: int in range(1, 6):
		wall_layer.set_cell(Vector2i(0, y), SRC_ID, T_WOOD_SIDE_L)
		wall_layer.set_cell(Vector2i(9, y), SRC_ID, T_WOOD_SIDE_R)

	# Ahşap zemin + ortada halı + sağ altta bodrum kapağı
	for y: int in range(2, 6):
		for x: int in range(1, 9):
			var tile: Vector2i = T_WOOD_FLOOR_A
			if (x + y) % 3 == 0:
				tile = T_WOOD_FLOOR_B
			elif (x * 7 + y * 13) % 5 == 0:
				tile = T_WOOD_FLOOR_C
			floor_layer.set_cell(Vector2i(x, y), SRC_ID, tile)

	# Ortada tek bordo halı + altında püsküllü kilim
	floor_layer.set_cell(Vector2i(4, 3), SRC_ID, T_CARPET)

	# Bodrum kapağı (x = 7, y = 4)
	floor_layer.set_cell(Vector2i(7, 4), SRC_ID, T_TRAPDOOR_DOWN)

	# --- 1. Kat Dekor & Mobilyalar ---
	# Püsküllü halı (zemin üstünde, çarpışmasız)
	_add_prop([Vector2i(6, 2)], 1, 1, _tile_center(4, 4) + Vector2(0, 14), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, -3)

	# Köşe örümcek ağları (sol üst köşe ve 2. kat merdiven köşesi)
	_add_prop([Vector2i(0, 2)], 1, 1, Vector2(48, 64), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, 2)
	_add_prop([Vector2i(1, 2)], 1, 1, Vector2(240, 64), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, 2)

	# Duvar mumları (sıcak kehribar ışık — dolap üstüne binmeyecek düz duvarlarda)
	var warm: Color = Color(1.0, 0.68, 0.28, 0.45)
	_add_prop([Vector2i(7, 2)], 1, 1, Vector2(48, 62), false, Vector2.ZERO, "", false, warm, 32.0, 1)
	_add_prop([Vector2i(7, 2)], 1, 1, Vector2(272, 62), false, Vector2.ZERO, "", false, warm, 32.0, 1)

	# Bed (top-left, 1x2)
	_add_prop([Vector2i(3, 1), Vector2i(4, 1)], 1, 2, Vector2(49, 130), true, Vector2(24, 34),
		"Only ever come back here to sleep.")
	# Nightstand & candle
	_add_prop([Vector2i(5, 1)], 1, 1, Vector2(82, 92), true, Vector2(22, 14), "", false, warm, 28.0)
	# Tall wardrobe (1x2)
	_add_prop([Vector2i(4, 2), Vector2i(5, 2)], 1, 2, Vector2(114, 102), true, Vector2(24, 16))
	# Writing desk + stool + King's decree
	_add_prop([Vector2i(6, 1)], 1, 1, Vector2(176, 94), true, Vector2(26, 14),
		"Royal Decree: 'Go to the border town, cast a simple ward.' ...Another errand.")
	_add_prop([Vector2i(7, 1)], 1, 1, Vector2(176, 114), true, Vector2(14, 10))
	_add_prop([Vector2i(2, 2)], 1, 1, Vector2(176, 62), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, 1)
	# Chest (bottom-left)
	_add_prop([Vector2i(3, 2)], 1, 1, Vector2(52, 182), true, Vector2(22, 12))

	# Front Door (exits to Outer Village) & 2nd Floor Stairs
	_front_door = HouseStairs.new()
	_front_door.position = Vector2(144, 68)
	_front_door.configure(Vector2.ZERO, "OAKHAVEN VILLAGE", false, Vector2(24, 14))
	_front_door.triggered.connect(_on_front_door_triggered)
	content.add_child(_front_door)
	_add_invisible_interact(Vector2(240, 68), Vector2(26, 14),
		"Never went up to the second floor. Don't care to.")

	# Trapdoor to Basement (seeping pale Hollow mist!)
	_stairs_down = HouseStairs.new()
	_stairs_down.position = _tile_center(7, 4)
	_stairs_down.configure(_tile_center(BASEMENT_OX + 1, 2) + Vector2(0, 14), "BASEMENT", true, Vector2(20, 20))
	_stairs_down.triggered.connect(_on_stairs_triggered)
	content.add_child(_stairs_down)


func _build_basement() -> void:
	# Bodrum: x = BASEMENT_OX .. BASEMENT_OX + 11, y = 0..7
	# İç alan: x = BASEMENT_OX + 1 .. BASEMENT_OX + 10, y = 2..6
	var ox: int = BASEMENT_OX
	for x: int in range(ox + 1, ox + 11):
		floor_layer.set_cell(Vector2i(x, 0), SRC_ID, T_STONE_TOP)
		wall_layer.set_cell(Vector2i(x, 7), SRC_ID, T_STONE_BOTTOM)

	# Kuzey taş duvarı: sol başta yukarı merdiven + mazgallar
	var north_row: Array[Vector2i] = [
		T_STAIRS_UP_STONE, T_STONE_WALL, T_STONE_GRATE, T_STONE_WALL_MOSS,
		T_STONE_WALL, T_STONE_WALL_MOSS, T_STONE_GRATE, T_STONE_WALL,
		T_STONE_WALL_MOSS, T_STONE_WALL,
	]
	for i: int in north_row.size():
		wall_layer.set_cell(Vector2i(ox + 1 + i, 1), SRC_ID, north_row[i])

	# Yan taş duvarlar
	for y: int in range(1, 7):
		wall_layer.set_cell(Vector2i(ox, y), SRC_ID, T_STONE_SIDE_L)
		wall_layer.set_cell(Vector2i(ox + 11, y), SRC_ID, T_STONE_SIDE_R)

	# Taş zemin döşemesi
	for y: int in range(2, 7):
		for x: int in range(ox + 1, ox + 11):
			var tile: Vector2i = T_STONE_FLOOR_A
			if (x + y) % 4 == 0:
				tile = T_STONE_FLOOR_B
			elif (x * 5 + y * 11) % 7 == 0:
				tile = T_STONE_FLOOR_C
			elif (x + y * 3) % 5 == 0:
				tile = T_STONE_FLOOR_D
			floor_layer.set_cell(Vector2i(x, y), SRC_ID, tile)

	# Ritüel çatlağı (ters giden büyünün izi)
	floor_layer.set_cell(Vector2i(ox + 6, 4), SRC_ID, T_FLOOR_VOID_CRACK)

	# --- Bodrum Dekor & Ritüel Eşyaları ---
	var cyan_glow: Color = Color(0.28, 0.88, 0.98, 0.42)
	var warm_glow: Color = Color(1.0, 0.65, 0.25, 0.32)

	# Zemin rünü (Grimoire kürsüsünün tam altında ritüel çemberi), dağınık notlar ve çatlak işaret
	_add_prop([Vector2i(3, 5)], 1, 1, Vector2((ox + 4.3) * TILE, 178), false, Vector2.ZERO, "", false, cyan_glow, 28.0, -3)
	_add_prop([Vector2i(5, 7)], 1, 1, _tile_center(ox + 3, 4) + Vector2(4, 16), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, -3)
	_add_prop([Vector2i(7, 7)], 1, 1, _tile_center(ox + 5, 5) + Vector2(0, 12), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, -3)

	# Demir zincirler ve mavi Boşluk meşaleleri (mazgal üstüne binmeden düz taş duvarlarda)
	_add_prop([Vector2i(6, 5)], 1, 1, Vector2((ox + 8.1) * TILE, 64), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, 1)
	_add_prop([Vector2i(6, 5)], 1, 1, Vector2((ox + 10.0) * TILE, 64), false, Vector2.ZERO, "", false, Color.TRANSPARENT, 0.0, 1)
	_add_prop([Vector2i(7, 5)], 1, 1, Vector2((ox + 4.5) * TILE, 60), false, Vector2.ZERO, "", false, cyan_glow, 34.0, 1)
	_add_prop([Vector2i(7, 5)], 1, 1, Vector2((ox + 9.0) * TILE, 60), false, Vector2.ZERO, "", false, cyan_glow, 34.0, 1)

	# Kitaplıklar (1x2)
	_add_prop([Vector2i(1, 4), Vector2i(2, 4)], 1, 2, Vector2((ox + 2.6) * TILE, 94), true, Vector2(26, 16))
	_add_prop([Vector2i(1, 4), Vector2i(2, 4)], 1, 2, Vector2((ox + 3.6) * TILE, 94), true, Vector2(26, 16))

	# Long Alchemy / Ritual Table (2x1)
	_add_prop([Vector2i(3, 4), Vector2i(4, 4)], 2, 1, Vector2((ox + 5.8) * TILE, 90), true, Vector2(56, 16),
		"Where the spell went wrong... The ink is still cold.", false, warm_glow, 22.0)

	# Grimoire Pedestal ([E] opens Hollow Grimoire!)
	_add_prop([Vector2i(5, 4)], 1, 1, Vector2((ox + 4.3) * TILE, 170), true, Vector2(20, 14),
		"Hollow Grimoire [TAB]", true, cyan_glow, 26.0)

	# Boiling Hollow Cauldron
	_add_prop([Vector2i(6, 4)], 1, 1, Vector2((ox + 2.6) * TILE, 192), true, Vector2(20, 14),
		"My old spells are useless on the Hollow Side...", false, cyan_glow, 24.0)

	# Bottom-left book stack, barrel, potion chest
	_add_prop([Vector2i(0, 5)], 1, 1, Vector2((ox + 1.5) * TILE, 212), true, Vector2(18, 12))
	_add_prop([Vector2i(1, 5)], 1, 1, Vector2((ox + 2.4) * TILE, 216), true, Vector2(18, 12))
	_add_prop([Vector2i(2, 5)], 1, 1, Vector2((ox + 3.4) * TILE, 216), true, Vector2(20, 12))

	# Mana crystals, candles, stone pillars around portal
	_add_prop([Vector2i(5, 5)], 1, 1, Vector2((ox + 6.9) * TILE, 114), true, Vector2(16, 10), "", false, cyan_glow, 24.0)
	_add_prop([Vector2i(4, 5)], 1, 1, Vector2((ox + 6.9) * TILE, 186), true, Vector2(14, 10), "", false, warm_glow, 20.0)
	_add_prop([Vector2i(7, 4)], 1, 1, Vector2((ox + 10.2) * TILE, 100), true, Vector2(18, 14))
	_add_prop([Vector2i(7, 4)], 1, 1, Vector2((ox + 10.2) * TILE, 212), true, Vector2(18, 14))

	# Stairs back to 1st Floor
	_stairs_up = HouseStairs.new()
	_stairs_up.position = Vector2((ox + 1.5) * TILE, 64)
	_stairs_up.configure(_tile_center(7, 4) + Vector2(-26, 4), "1ST FLOOR", false, Vector2(24, 14))
	_stairs_up.triggered.connect(_on_stairs_triggered)
	content.add_child(_stairs_up)

	# 1. Zindan'a açılan animasyonlu Boşluk Portalı (64x64)
	_portal = BasementPortal.new()
	_portal.position = Vector2((ox + 8.6) * TILE, 148)
	_portal.entered.connect(_on_portal_entered)
	content.add_child(_portal)


func _add_prop(
	tile_list: Array[Vector2i],
	cols: int,
	rows: int,
	pos: Vector2,
	solid: bool = true,
	footprint: Vector2 = Vector2(22, 12),
	msg: String = "",
	grimoire: bool = false,
	glow: Color = Color(0, 0, 0, 0),
	glow_rad: float = 0.0,
	z_override: int = 0
) -> HouseProp:
	var p: HouseProp = HouseProp.new()
	p.position = pos
	if z_override != 0:
		p.z_index = z_override
	p.configure(tile_list, cols, rows, solid, footprint, msg, grimoire, glow, glow_rad)
	content.add_child(p)
	return p


func _add_invisible_interact(pos: Vector2, box_size: Vector2, msg: String) -> void:
	var prop: HouseProp = HouseProp.new()
	prop.position = pos
	prop.configure([], 1, 1, true, box_size, msg)
	content.add_child(prop)


func _setup_fade_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)
	add_child(layer)


func _on_stairs_triggered(stairs: HouseStairs) -> void:
	if _transitioning:
		return
	_transitioning = true
	_stairs_down.start_cooldown(0.85)
	_stairs_up.start_cooldown(0.85)

	# Kat geçişinde Overn formundaysa temizce büyücüye dön
	if player.form != Player.Form.WIZARD:
		player.switch_form()

	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.2)
	await tw.finished

	player.global_position = stairs.target_position
	player.velocity = Vector2.ZERO
	player.facing = Vector2.DOWN if stairs == _stairs_down else Vector2.LEFT
	player.respawn_point = stairs.target_position
	player.reset_physics_interpolation()
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.snap_to_target()

	var tw_in: Tween = create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.25)
	await tw_in.finished
	_transitioning = false


func _on_front_door_triggered(_door: HouseStairs) -> void:
	if _transitioning:
		return
	_transitioning = true
	if player.form != Player.Form.WIZARD:
		player.switch_form()
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.3)
	await tw.finished
	get_tree().change_scene_to_file(VILLAGE_SCENE)


func _on_portal_entered(_p: Player) -> void:
	if _transitioning:
		return
	_transitioning = true
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.add_trauma(0.35)
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.5)
	await tw.finished
	get_tree().change_scene_to_file(DUNGEON_SCENE)
