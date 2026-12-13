class_name Village
extends Node2D
## Controller for the Outer Village of Oakhaven (res://scenes/village.tscn).
## Everything visual & collidable is painted directly on TileMapLayers:
##   - GroundLayer: Grass, Wildflowers, Dirt Path, Cobble Road (Terrain Set 0)
##   - World/BuildingsLayer: 1-click Premade Buildings & Modular Building tiles
##   - World/ObjectsLayer: Trees, Bushes, Lamps, Benches, Flowers, Signs, Autotile Fences (Terrain Set 1)
## Lights for streetlamps and building windows are generated automatically from painted tiles!

const TITLE_SCENE: String = "res://scenes/title_screen.tscn"
const KANZI_TEX: Texture2D = preload("res://Assets/Animations/kanzi.png")
const KANZI_POS: Vector2 = Vector2(304.0, 140.0)
const WARM_LAMP: Color = Color(1.0, 0.72, 0.30, 0.44)
const WARM_WIN: Color = Color(1.0, 0.76, 0.36, 0.36)
const FORGE_WIN: Color = Color(1.0, 0.54, 0.20, 0.40)
const CYAN_WARD: Color = Color(0.28, 0.90, 1.0, 0.46)

@export var map_size_pixels: Vector2i = Vector2i(1024, 704)

@onready var ground_layer: TileMapLayer = get_node_or_null("GroundLayer") as TileMapLayer
@onready var buildings_layer: TileMapLayer = get_node_or_null("World/BuildingsLayer") as TileMapLayer
@onready var objects_layer: TileMapLayer = get_node_or_null("World/ObjectsLayer") as TileMapLayer
@onready var player: Player = $World/Player
@onready var hud: HUD = $HUD

var _npc_spawns: Dictionary = {}   ## npc_id -> Marker2D
var _routes: Dictionary = {}       ## route_name -> Array[Vector2]
var _fade_rect: ColorRect
var _transitioning: bool = false
var _lights: Array[Dictionary] = []
var _light_overlay: Node2D = null
var _light_t: float = 0.0


func _ready() -> void:
	_setup_fade_overlay()
	_index_npc_markers()
	_connect_building_doors()
	_build_tile_lights()
	_spawn_kanzi()

	# Evden köye çıkarken ileri (W) basılı tutulduğunda kapıya yanlışlıkla geri girmesin
	var wiz_door: Node = get_node_or_null("World/Doors/WizardCottageDoor")
	if wiz_door != null and wiz_door.has_method("start_cooldown"):
		wiz_door.call("start_cooldown", 0.9, true)

	if hud != null:
		if hud.minimap != null:
			hud.minimap.visible = false
		if hud.skill_bar != null:
			hud.skill_bar.visible = false

	if player != null:
		player.peaceful_zone = true
		player.respawn_point = player.global_position
		player.facing = Vector2.DOWN
		player.reset_physics_interpolation()
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.limit_left = 0
			cam.limit_top = 0
			cam.limit_right = map_size_pixels.x
			cam.limit_bottom = map_size_pixels.y
			cam.snap_to_target()

	_fade_rect.color.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.4)


func _process(delta: float) -> void:
	if _light_overlay != null and not _lights.is_empty():
		_light_t += delta
		_light_overlay.queue_redraw()


func _spawn_kanzi() -> void:
	var world: Node = get_node_or_null("World")
	if world == null or KANZI_TEX == null:
		return
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Kanzi"
	body.position = KANZI_POS
	body.collision_layer = 1
	body.collision_mask = 0

	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 9.0
	col.shape = shape
	col.position = Vector2(0.0, -4.0)
	body.add_child(col)

	var shadow: Node2D = Node2D.new()
	shadow.z_index = -1
	shadow.scale = Vector2(1.0, 0.48)
	shadow.position = Vector2(0.0, -2.0)
	shadow.draw.connect(func() -> void:
		shadow.draw_circle(Vector2.ZERO, 13.0, Color(0.0, 0.0, 0.0, 0.24))
	)
	body.add_child(shadow)

	var cw: int = int(KANZI_TEX.get_width() / 4)
	var ch: int = int(KANZI_TEX.get_height() / 2)
	var frame_tex: AtlasTexture = AtlasTexture.new()
	frame_tex.atlas = KANZI_TEX
	frame_tex.region = Rect2(cw, ch, cw, ch)

	var spr: Sprite2D = Sprite2D.new()
	spr.name = "KanziSprite"
	spr.texture = frame_tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.offset = Vector2(0.0, -325.0)
	spr.scale = Vector2(0.056, 0.056)
	body.add_child(spr)
	world.add_child(body)


func get_npc_spawn(npc_id: String) -> Marker2D:
	return _npc_spawns.get(npc_id, null) as Marker2D


## Arnavut kaldırımı (terrain 2) üstünde taş, çim/toprak yolda toprak adım sesi döndürür
func get_footstep_surface(world_pos: Vector2) -> String:
	if ground_layer != null:
		var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(world_pos))
		var td: TileData = ground_layer.get_cell_tile_data(cell)
		if td != null and td.terrain == 2:
			return "stone"
	return "dirt"


func get_route(route: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _routes.has(route):
		for p: Vector2 in _routes[route]:
			out.append(p)
	return out


func _index_npc_markers() -> void:
	_npc_spawns.clear()
	_routes.clear()
	for n: Node in get_tree().get_nodes_in_group("npc_spawn"):
		var m: Marker2D = n as Marker2D
		if m != null:
			var id: String = String(m.get_meta("npc_id", m.name))
			_npc_spawns[id] = m

	var wp_root: Node = get_node_or_null("World/NpcWaypoints")
	if wp_root != null:
		for route_node: Node in wp_root.get_children():
			var pts: Array[Vector2] = []
			for child: Node in route_node.get_children():
				var marker: Node2D = child as Node2D
				if marker != null:
					pts.append(marker.global_position)
			if not pts.is_empty():
				_routes[route_node.name] = pts


func _connect_building_doors() -> void:
	for n: Node in get_tree().get_nodes_in_group("building_door"):
		if n.has_signal("door_entered") and not n.is_connected("door_entered", _on_door_entered):
			n.connect("door_entered", _on_door_entered)


func _build_tile_lights() -> void:
	_lights.clear()
	var wiz_door: Node2D = get_node_or_null("World/Doors/WizardCottageDoor") as Node2D
	var wiz_pos: Vector2 = wiz_door.global_position if wiz_door != null else Vector2(-9999.0, -9999.0)

	# Streetlamps & Crate Lanterns painted on ObjectsLayer (source 2, 1x1 tiles)
	if objects_layer != null:
		for cell: Vector2i in objects_layer.get_used_cells():
			if objects_layer.get_cell_source_id(cell) != 2:
				continue
			var atlas: Vector2i = objects_layer.get_cell_atlas_coords(cell)
			var world_pos: Vector2 = objects_layer.to_global(objects_layer.map_to_local(cell))
			if atlas == Vector2i(2, 2):
				var is_ward: bool = world_pos.distance_to(wiz_pos) < 115.0
				_lights.append({
					"pos": world_pos + Vector2(0.0, 2.0),
					"color": CYAN_WARD if is_ward else WARM_LAMP,
					"radius": 42.0,
					"phase": float(cell.x * 7 + cell.y * 13),
				})
			elif atlas == Vector2i(3, 2):
				_lights.append({
					"pos": world_pos + Vector2(0.0, 2.0),
					"color": WARM_LAMP,
					"radius": 34.0,
					"phase": float(cell.x * 11 + cell.y * 5),
				})

	# Building window glows painted on BuildingsLayer (source 3, 1x1 tiles)
	if buildings_layer != null:
		for cell: Vector2i in buildings_layer.get_used_cells():
			if buildings_layer.get_cell_source_id(cell) != 3:
				continue
			var atlas: Vector2i = buildings_layer.get_cell_atlas_coords(cell)
			var world_pos: Vector2 = buildings_layer.to_global(buildings_layer.map_to_local(cell))
			var flipped: bool = buildings_layer.is_cell_flipped_h(cell)
			if atlas == Vector2i(3, 8) or atlas == Vector2i(4, 5):
				var is_wiz: bool = world_pos.distance_to(wiz_pos) < 115.0
				_lights.append({"pos": world_pos, "color": CYAN_WARD if is_wiz else WARM_WIN, "radius": 16.0, "phase": float(cell.x)})
			elif atlas == Vector2i(2, 17) or atlas == Vector2i(5, 17) or atlas == Vector2i(8, 17) or atlas == Vector2i(11, 17) or atlas == Vector2i(6, 14):
				_lights.append({"pos": world_pos, "color": WARM_WIN, "radius": 17.0, "phase": float(cell.x)})
			elif atlas == Vector2i(11, 8) or atlas == Vector2i(14, 8) or atlas == Vector2i(12, 5):
				_lights.append({"pos": world_pos, "color": WARM_WIN if flipped else FORGE_WIN, "radius": 17.0, "phase": float(cell.x)})

	if not _lights.is_empty():
		_light_overlay = Node2D.new()
		_light_overlay.name = "_TileLightOverlay"
		_light_overlay.z_index = 10
		_light_overlay.draw.connect(_draw_tile_lights)
		add_child(_light_overlay)


func _draw_tile_lights() -> void:
	if _light_overlay == null:
		return
	var tex: ImageTexture = HouseProp.get_soft_glow_texture()
	for l: Dictionary in _lights:
		var pos: Vector2 = l["pos"] as Vector2
		var col: Color = l["color"] as Color
		var rad: float = float(l["radius"])
		var ph: float = float(l["phase"])
		var flick: float = 0.86 + 0.10 * sin(_light_t * 3.0 + ph) + 0.04 * sin(_light_t * 10.7 + ph * 1.7)
		var r: float = rad * flick
		var c: Color = Color(col.r, col.g, col.b, col.a * flick)
		_light_overlay.draw_texture_rect(tex, Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, c)


func _setup_fade_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)
	add_child(layer)


func _on_door_entered(target_scene: String, spawn_at_house_door: bool) -> void:
	if _transitioning or target_scene == "":
		return
	_transitioning = true
	if player != null and player.form != Player.Form.WIZARD:
		player.switch_form()
	if spawn_at_house_door:
		GameConfig.house_spawn_at_door = true
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.3)
	await tw.finished
	get_tree().change_scene_to_file(target_scene)
