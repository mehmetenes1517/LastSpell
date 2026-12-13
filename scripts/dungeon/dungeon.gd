@warning_ignore_start("integer_division")
class_name Dungeon
extends Node2D
## DungeonGenerator'ın ürettiği yerleşimi TileMapLayer'lara ve oda içeriklerine dönüştürür.
## 5 seviye: her seviye yeni bir zindan. Seviye sonunda portal, 5. seviyede boss.
## G: yeni oyun (1. seviye) | R: son yaktığın kontrol noktasında yeniden doğ

signal generated(layout: DungeonLayout)
signal level_started(level: int)
signal game_completed()

const TILE: int = 16
## Her oda bu boyutta bir ızgara hücresinin ortasına yerleşir (tile cinsinden)
const CELL: Vector2i = Vector2i(30, 20)

const SRC_ID: int = 0
const TILES_TEX: Texture2D = preload("res://Assets/Tiles/walls_floor.png")
## Dungeon_1/walls_floor.png (272x464) içindeki karo koordinatları (16x16)
## Zemin: sakin koyu eski parke taşı (okunabilirliği yüksek), ara sıra çatlaklı soluk ay ışığı yamaları
const T_FLOOR_SET: Array[Vector2i] = [Vector2i(12, 13), Vector2i(12, 14), Vector2i(12, 14), Vector2i(12, 13)]
## Çatlaklı ay ışığı dokulu eski döşeme yamaları (rastgele 2x2)
const T_FLOOR_ALT_SET: Array[Vector2i] = [Vector2i(7, 13), Vector2i(8, 13), Vector2i(7, 14), Vector2i(8, 14)]
## Duvar üstü: karanlık boşluk (2,2)
const T_WALL_TOP: Vector2i = Vector2i(2, 2)
## Duvarın odaya bakan ön yüzü (koyu taş 2,4)
const T_WALL_FACE: Vector2i = Vector2i(2, 4)
## Ön yüzün üstündeki taş kenar (dekor, çarpışmasız 2,3)
const T_WALL_RIM: Vector2i = Vector2i(2, 3)
## Alt duvar (üstünde zemin olan 2,1): üst kenarında taş bordür.
const T_WALL_BOTTOM: Vector2i = Vector2i(2, 1)
## Yan duvarlar (oda içi opak kenarlar) ve köşe karoları
const T_WALL_SIDE_L: Vector2i = Vector2i(5, 2)       ## odanın sol duvarı (zemin sağda)
const T_WALL_SIDE_R: Vector2i = Vector2i(7, 2)       ## odanın sağ duvarı (zemin solda)
const T_WALL_INNER_TL: Vector2i = Vector2i(5, 1)     ## iç sol-üst köşe (dekor kenarı)
const T_WALL_INNER_TR: Vector2i = Vector2i(7, 1)     ## iç sağ-üst köşe (dekor kenarı)
const T_WALL_INNER_BL: Vector2i = Vector2i(5, 4)     ## iç sol-alt köşe
const T_WALL_INNER_BR: Vector2i = Vector2i(7, 4)     ## iç sağ-alt köşe
const T_WALL_OUTER_BL: Vector2i = Vector2i(3, 1)     ## dış alt köşe (zemin üstte ve sağda)
const T_WALL_OUTER_BR: Vector2i = Vector2i(1, 1)     ## dış alt köşe (zemin üstte ve solda)
const T_WALL_CAP_L: Vector2i = Vector2i(12, 2)       ## dış kapı köşesi: sol duvar -> sola dönen üst kenar
const T_WALL_CAP_R: Vector2i = Vector2i(15, 2)       ## dış kapı köşesi: sağ duvar -> sağa dönen üst kenar
## T_WALL_RIM'in çarpışmalı alternatifi (dışa dönen köşelerde yedek)
const RIM_SOLID_ALT: int = 1
## Arka plan = walls_floor.png (2,2) boşluk karosuyla birebir aynı RGB (19,19,26)
const VOID_COLOR: Color = Color(0.0745, 0.0745, 0.102)
const TORCH_SCENE_TEX: Texture2D = preload("res://Assets/Tiles/fire_animation.png")
const TORCH_SMOLDER_TEX: Texture2D = preload("res://Assets/Tiles/fire_smoldering_animation_176x288.png")
const TORCH_VARIANTS_TEX: Texture2D = preload("res://Assets/Tiles/decors/dungeon_wall_torch_variants_96x32.png")
const WALL_VARS_TEX: Texture2D = preload("res://Assets/Tiles/dungeon_wall_variations_sheet.png")
const BANNERS_TEX: Texture2D = preload("res://Assets/Tiles/decors/dungeon_banners_sheet_96x32.png")
const SCONCES_TEX: Texture2D = preload("res://Assets/Tiles/decors/dungeon_broken_sconces_48x16.png")
const DECALS_TEX: Texture2D = preload("res://Assets/Tiles/decors/dungeon_decals_sheet_96x32.png")
const SFX_GATE_SLAM_CLANG: AudioStream = preload("res://Assets/SFX/SwordSounds/Sword Blocked 1.wav")
const SFX_GATE_SLAM_THUD: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_GATE_OPEN: AudioStream = preload("res://Assets/SFX/SwordSounds/Sword Blocked 2.wav")

## Meşale sprite'ındaki gömülü donuk haleden sadece net alev/meşale gövdesini bırakır;
## gerçek ışık parıltısı en dış katmanda (z_index = 30, additive glow) çizilir.
const TORCH_FLAME_ONLY_SHADER: String = """
shader_type canvas_item;
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float keep = smoothstep(0.45, 0.72, c.a);
	COLOR = vec4(c.rgb, c.a * keep) * v_modulate;
}
"""

const MAX_LEVELS: int = 5
const LEVEL_MUSIC: Array[AudioStream] = [
	preload("res://Assets/Music/Levels/01_BLUE_PALE_ABYSS.ogg"),
	preload("res://Assets/Music/Levels/02_GREEN_VERDIGRIS_ROT.ogg"),
	preload("res://Assets/Music/Levels/03_BROWN_FORGOTTEN_CROWN.ogg"),
	preload("res://Assets/Music/Levels/04_YELLOW_GILDED_OATH.ogg"),
	preload("res://Assets/Music/Levels/05_RED_CINDER_OATH.ogg"),
]
const BGM_VOLUME_DB: float = -4.0

const SCN_PALE: PackedScene = preload("res://scenes/enemies/pale.tscn")
const SCN_WOE: PackedScene = preload("res://scenes/enemies/seething_woe.tscn")
const SCN_RECIPROCANT: PackedScene = preload("res://scenes/enemies/still_reciprocant.tscn")
const SCN_CAJOLER: PackedScene = preload("res://scenes/enemies/smiling_cajoler.tscn")
const SCN_WITNESS: PackedScene = preload("res://scenes/enemies/still_witness.tscn")
const SCN_BOSS_UNSEVERED: PackedScene = preload("res://scenes/enemies/unsevered_boss.tscn")
const SCN_BOSS_ARDOR: PackedScene = preload("res://scenes/enemies/ardor_boss.tscn")

## Düşman havuzu: [sahne, ağırlık, ilk görüleceği min. etkin derinlik, oda başına en fazla]
## Etkin derinlik = odanın başlangıca uzaklığı + (seviye - 1) * 2  -> ileri seviyelerde güçlüler erken çıkar
const ENEMY_TABLE: Array = [
	[SCN_PALE, 5.0, 0, 4],           # Solgun Yalvaran
	[SCN_WOE, 3.0, 1, 3],            # Kaynayan Keder
	[SCN_RECIPROCANT, 2.0, 4, 2],    # Durağan Karşılıkçı
	[SCN_CAJOLER, 1.6, 6, 2],        # Gülümseyen Ayartıcı
	[SCN_WITNESS, 1.2, 8, 1],        # Durağan Tanık
]
## Elit odalarının ve portal bekçilerinin zorunlu güçlü düşmanı: [sahne, min etkin derinlik]
const ELITE_POOL: Array = [[SCN_CAJOLER, 6], [SCN_WITNESS, 8], [SCN_RECIPROCANT, 3]]

## Oda tipi seçimi: [tip, ağırlık, başlangıca min. uzaklık, seviye başına en fazla oda]
const ROOM_TYPE_TABLE: Array = [
	[DungeonLayout.RoomType.PASSAGE, 3.2, 1, 99],    # Çoğu oda boş, soluk ay ışıklı ve sessiz
	[DungeonLayout.RoomType.ARENA, 2.8, 2, 99],
	[DungeonLayout.RoomType.HALL, 2.2, 1, 99],
	[DungeonLayout.RoomType.STOREROOM, 2.4, 1, 4],   # Kırılabilir sandık & eski vazolar
	[DungeonLayout.RoomType.LIBRARY, 2.2, 1, 4],     # Okunamayan uğursuz kitaplıklar (kırılmaz)
	[DungeonLayout.RoomType.ELITE, 2.4, 3, 3],
]

## Odaların zemin tonu (grim-dark soluk ay ışığı dokunuşu)
const ROOM_TINTS: Dictionary = {
	DungeonLayout.RoomType.START: Color(0.75, 0.9, 1.0, 0.04),
	DungeonLayout.RoomType.CHECKPOINT: Color(0.55, 0.85, 1.0, 0.06),
	DungeonLayout.RoomType.BOSS: Color(0.85, 0.14, 0.2, 0.12),
	DungeonLayout.RoomType.PORTAL: Color(0.55, 0.45, 0.95, 0.09),
	DungeonLayout.RoomType.MERCHANT: Color(0.32, 0.88, 0.92, 0.08),
	DungeonLayout.RoomType.ARENA: Color(0.85, 0.9, 1.0, 0.03),
	DungeonLayout.RoomType.HALL: Color(0.7, 0.82, 0.98, 0.04),
	DungeonLayout.RoomType.STOREROOM: Color(0.72, 0.62, 0.45, 0.04),
	DungeonLayout.RoomType.LIBRARY: Color(0.52, 0.65, 0.88, 0.06),
	DungeonLayout.RoomType.ELITE: Color(0.68, 0.35, 0.92, 0.08),
}

@export var seed_value: int = 0           ## 0 = her seferinde rastgele
@export var min_rooms: int = 15
@export var max_rooms: int = 20
@export_range(0.0, 1.0) var barrier_gate_chance: float = 0.3
@export_range(0.0, 1.0) var crate_gate_chance: float = 0.25
## Alt duvarların collision'ı tile'ın üst kenarından bu kadar piksel aşağıdan başlar
@export_range(0, 15) var bottom_wall_margin: int = 6
## Yan duvarların y-sort noktası tile merkezinden bu kadar aşağıda (karakter sprite yüksekliği kadar)
@export var side_wall_sort_offset: int = 32

@export_group("Düşmanlar")
## Oda başına düşman sayısı çarpanı (1.0 = varsayılan)
@export_range(0.5, 3.0, 0.1) var enemy_density: float = 1.0

@onready var floor_layer: TileMapLayer = $FloorLayer
@onready var wall_layer: TileMapLayer = $World/WallLayer
@onready var content: Node2D = $World/Content
@onready var player: Player = $World/Player
@onready var hud: HUD = $HUD

var layout: DungeonLayout
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _floor: Dictionary = {}   ## Vector2i -> true
## Duvar yüzlerinin üstündeki taş kenar: y-sort dışında, her şeyin (meşale, karakter başı) arkasında
var decor_layer: TileMapLayer
var _current_cell: Vector2i = Vector2i(9999, 9999)
var level: int = 1
var room_overlay: RoomOverlay
var portal: Portal
## Oyuncunun seviyeye ilk geldiği yer: görsel giriş portalı
var entry_portal: Portal
var _guards_left: int = 0
var _fade_rect: ColorRect
var _transitioning: bool = false
var _last_portal_hint_ms: int = 0
var _cleared_rooms: Dictionary = {}         ## Vector2i -> true
var _pending_encounters: Dictionary = {}    ## Vector2i -> Array[Dictionary] (odaya girince doğacak düşmanlar)
var _encounter_templates: Dictionary = {}   ## Vector2i -> Array[Dictionary] (ölüp doğunca oda sıfırlama yedeği)
var _pending_waves: Dictionary = {}         ## Vector2i -> Array[Array] (Waystone/Hall odaları için 2. ve 3. dalgalar)
var _wave_templates: Dictionary = {}        ## Vector2i -> Array[Array] (ölüp doğunca dalga yedeği)
var _active_wave_idx: int = 0
var _active_wave_total: int = 1
var _wave_delay_timer: float = 0.0
var _active_room_enemies: Array[Enemy] = [] ## Şu an kilitli odada aktif olan düşmanlar
var _locked_cell: Vector2i = Vector2i(9999, 9999)
var _is_room_locked: bool = false
var _lock_gates: Array[RoomLockGate] = []
var _boss_merchant_gate: RoomLockGate = null
var _run_start_ms: int = 0
var _run_deaths: int = 0
var _puzzle_placed_this_level: bool = false
var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween
var _bgm_level: int = -1


func _ready() -> void:
	add_to_group("dungeon")
	var ts: TileSet = _build_tileset()
	floor_layer.tile_set = ts
	wall_layer.tile_set = ts
	decor_layer = TileMapLayer.new()
	decor_layer.name = "DecorLayer"
	decor_layer.tile_set = ts
	decor_layer.z_index = -4   # zeminin (-5) üstünde, y-sort'lu dünyanın altında
	add_child(decor_layer)
	move_child(decor_layer, floor_layer.get_index() + 1)
	room_overlay = RoomOverlay.new()
	room_overlay.name = "RoomOverlay"
	room_overlay.z_index = -4
	add_child(room_overlay)
	move_child(room_overlay, decor_layer.get_index() + 1)
	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 50
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(_fade_rect)
	add_child(fade_layer)
	var bg: ColorRect = get_node_or_null("Background/ColorRect") as ColorRect
	if bg != null:
		bg.color = VOID_COLOR
	if player != null and not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)
	if player != null:
		player.died.connect(func() -> void: _run_deaths += 1)
	_setup_level_music()
	_run_start_ms = Time.get_ticks_msec()
	var start_lvl: int = MAX_LEVELS if GameConfig.dungeon_mode == GameConfig.DungeonMode.BOSS_DEBUG else 1
	generate(seed_value, start_lvl)
	_play_arrival()


func _setup_level_music() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "LevelMusic"
	_bgm_player.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -24.0
	add_child(_bgm_player)


func _play_level_music(p_level: int) -> void:
	if _bgm_player == null or LEVEL_MUSIC.is_empty():
		return
	var idx: int = clampi(p_level - 1, 0, LEVEL_MUSIC.size() - 1)
	var track: AudioStream = LEVEL_MUSIC[idx]
	if track is AudioStreamOggVorbis:
		(track as AudioStreamOggVorbis).loop = true
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if _bgm_level == p_level and _bgm_player.stream == track and _bgm_player.playing:
		_bgm_tween = create_tween()
		_bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_bgm_tween.tween_property(_bgm_player, "volume_db", BGM_VOLUME_DB, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return
	_bgm_level = p_level
	_bgm_player.stream = track
	_bgm_player.volume_db = -24.0
	_bgm_player.play()
	_bgm_tween = create_tween()
	_bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_tween.tween_property(_bgm_player, "volume_db", BGM_VOLUME_DB, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Giriş portalı açılır, oyuncu içinden çıkar
func _play_arrival() -> void:
	if entry_portal != null:
		entry_portal.arrive()
	player.arrive()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("regenerate_dungeon"):
		if player.hollow_skills != null:
			player.hollow_skills.reset_progression()
		var regen_lvl: int = MAX_LEVELS if GameConfig.dungeon_mode == GameConfig.DungeonMode.BOSS_DEBUG else 1
		generate(0, regen_lvl)
		player.reset_inventory()
		_play_arrival()
		return
	var cell: Vector2i = world_to_cell(player.global_position)
	if cell != _current_cell:
		_current_cell = cell
		if hud != null and hud.minimap != null:
			hud.minimap.set_current(cell)
	_update_room_lockdown(cell, delta)


func generate(p_seed: int, p_level: int = 1) -> void:
	level = clampi(p_level, 1, MAX_LEVELS)
	if p_seed == 0:
		rng.randomize()
	else:
		rng.seed = p_seed
	print("Zindan seed: ", rng.seed, "  seviye: ", level)

	var gen: DungeonGenerator = DungeonGenerator.new(rng)
	if GameConfig.dungeon_mode == GameConfig.DungeonMode.BOSS_DEBUG:
		layout = gen.generate_boss_debug()
	elif GameConfig.dungeon_mode == GameConfig.DungeonMode.RUSH:
		layout = gen.generate_rush()
	else:
		gen.min_rooms = min_rooms
		gen.max_rooms = max_rooms
		layout = gen.generate()
	# Boss katında, boss'un hemen ardına yalnızca boss yenilince açılan Tüccar odası ekle
	if level >= MAX_LEVELS:
		gen.attach_merchant_room(layout)

	_clear()
	_puzzle_placed_this_level = false
	_assign_room_types()
	_assign_room_rects()
	_carve_floor()
	_paint_tiles()
	_build_room_overlays()
	_populate_rooms()
	_place_gates()
	_check_portal_open()

	var start_room: DungeonLayout.Room = layout.get_room(layout.start_pos)
	# Giriş portalının hemen önünde doğar; bir kontrol noktası yakılana kadar doğma noktası burasıdır
	player.global_position = tile_to_world(_room_center(start_room)) + Vector2(0, 14)
	player.respawn_point = player.global_position
	player.respawn()
	_current_cell = layout.start_pos
	if hud != null:
		if hud.minimap != null:
			hud.minimap.setup(layout)
		hud.set_level(level, MAX_LEVELS)
	if player.hollow_skills != null and player.hollow_skills.grimoire != null:
		player.hollow_skills.grimoire.unlock_for_level(level)
	if GameConfig.dungeon_mode == GameConfig.DungeonMode.BOSS_DEBUG and player.boss_cores.is_empty():
		player.add_boss_core("debug_warden_1", "Warden Core")
		player.add_boss_core("debug_warden_2", "Warden Core")
		if player.hollow_souls < 3:
			player.add_hollow_souls(3 - player.hollow_souls)
	_play_level_music(level)
	generated.emit(layout)
	level_started.emit(level)


# ---------- Yardımcılar ----------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	var t: Vector2 = world_pos / float(TILE)
	return Vector2i(floori(t.x / CELL.x), floori(t.y / CELL.y))


## Verilen noktanın bulunduğu oda hücresinin dünya koordinatlı sınırı.
## Hücre, odayı ve koridorların yarısını kapsar; yani savaşçı koridorun ortasına kadar gidebilir
## ama komşu odaya geçemez.
func get_room_bounds(world_pos: Vector2) -> Rect2:
	var cell: Vector2i = world_to_cell(world_pos)
	return Rect2(Vector2(cell * CELL * TILE), Vector2(CELL * TILE))


func tile_to_world(t: Vector2i) -> Vector2:
	return Vector2(t * TILE) + Vector2(TILE * 0.5, TILE * 0.5)


func _room_center(r: DungeonLayout.Room) -> Vector2i:
	return r.grid_pos * CELL + CELL / 2


func _clear() -> void:
	floor_layer.clear()
	wall_layer.clear()
	decor_layer.clear()
	_floor.clear()
	portal = null
	entry_portal = null
	_guards_left = 0
	_cleared_rooms.clear()
	_pending_encounters.clear()
	_encounter_templates.clear()
	_pending_waves.clear()
	_wave_templates.clear()
	_active_wave_idx = 0
	_active_wave_total = 1
	_wave_delay_timer = 0.0
	_active_room_enemies.clear()
	_locked_cell = Vector2i(9999, 9999)
	_is_room_locked = false
	_lock_gates.clear()
	_boss_merchant_gate = null
	for c: Node in content.get_children():
		c.queue_free()


func _on_player_respawned() -> void:
	# Oyuncu kilitli odada ölürse kapıları aç ve o odanın henüz bitmemiş düşmanlarını tekrar girişte doğacak şekilde sıfırla
	if _is_room_locked:
		var failed_cell: Vector2i = _locked_cell
		_unlock_current_room(false)
		for e: Enemy in _active_room_enemies:
			if is_instance_valid(e):
				e.queue_free()
		_active_room_enemies.clear()
		if _encounter_templates.has(failed_cell):
			_pending_encounters[failed_cell] = (_encounter_templates[failed_cell] as Array).duplicate(true)
		if _wave_templates.has(failed_cell):
			_pending_waves[failed_cell] = (_wave_templates[failed_cell] as Array).duplicate(true)
		_active_wave_idx = 0
		_active_wave_total = 1
		_wave_delay_timer = 0.0
		if hud != null and hud.minimap != null:
			hud.minimap.set_room_cleared(failed_cell, false)


func _mark_room_cleared(cell: Vector2i) -> void:
	_cleared_rooms[cell] = true
	if hud != null and hud.minimap != null:
		hud.minimap.set_room_cleared(cell, true)


func _count_living_enemies_in_cell(cell: Vector2i) -> int:
	var n: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		if world_to_cell(e.global_position) == cell:
			n += 1
	return n


func _has_living_locked_enemies() -> bool:
	for e: Enemy in _active_room_enemies:
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.is_alive():
			return true
	return _count_living_enemies_in_cell(_locked_cell) > 0


func _update_room_lockdown(cell: Vector2i, delta: float = 0.0) -> void:
	if layout == null or player == null or player.is_dead or _transitioning:
		return
	if _is_room_locked:
		_enforce_locked_room_bounds()
		if not _has_living_locked_enemies():
			var rem_waves: Array = _pending_waves.get(_locked_cell, []) as Array
			if not rem_waves.is_empty():
				if _wave_delay_timer <= 0.0:
					_wave_delay_timer = 2.0
				else:
					_wave_delay_timer -= delta
					if _wave_delay_timer <= 0.0:
						var next_entries: Array = rem_waves.pop_front() as Array
						if rem_waves.is_empty():
							_pending_waves.erase(_locked_cell)
						_active_wave_idx += 1
						var locked_r: DungeonLayout.Room = layout.get_room(_locked_cell)
						if locked_r != null:
							_spawn_wave_entries(locked_r, next_entries)
							var cam_w: GameCamera = GameCamera.get_current(player)
							if cam_w != null:
								cam_w.add_trauma(0.24)
				return
			_mark_room_cleared(_locked_cell)
			_active_room_enemies.clear()
			_active_wave_idx = 0
			_active_wave_total = 1
			_wave_delay_timer = 0.0
			_unlock_current_room(true)
		return
	if _cleared_rooms.has(cell):
		return
	var r: DungeonLayout.Room = layout.get_room(cell)
	if r == null:
		return
	if r.type == DungeonLayout.RoomType.START or r.type == DungeonLayout.RoomType.CHECKPOINT or r.type == DungeonLayout.RoomType.MERCHANT:
		_mark_room_cleared(cell)
		return
	# Oyuncu kapı eşiğini güvenle geçip odanın içine girince kapıları kilitle ve düşmanları doğur
	var inner_world: Rect2 = Rect2(
		Vector2(r.rect.position * TILE) + Vector2(18.0, 18.0),
		Vector2(r.rect.size * TILE) - Vector2(36.0, 36.0)
	)
	if inner_world.size.x <= 0.0 or inner_world.size.y <= 0.0:
		return
	if not inner_world.has_point(player.global_position):
		return
	if player.has_frozen_mage() and not inner_world.has_point(player.get_frozen_mage_pos()):
		return
	var has_pending: bool = _pending_encounters.has(cell) and not (_pending_encounters[cell] as Array).is_empty()
	var has_living: bool = _count_living_enemies_in_cell(cell) > 0
	if has_pending or has_living:
		_lock_room(r)
		if has_pending:
			_spawn_room_encounter(r)
	else:
		_mark_room_cleared(cell)


## Kilitli odadaki düşmanların savrulma/köşe itmesiyle oda dışına kaçıp softlock yapmasını engeller!
func _enforce_locked_room_bounds() -> void:
	var r: DungeonLayout.Room = layout.get_room(_locked_cell)
	if r == null:
		return
	var room_rect_w: Rect2 = Rect2(
		Vector2(r.rect.position * TILE) + Vector2(6.0, 6.0),
		Vector2(r.rect.size * TILE) - Vector2(12.0, 12.0)
	)
	var clamp_min: Vector2 = Vector2((r.rect.position + Vector2i(1, 1)) * TILE) + Vector2(8.0, 8.0)
	var clamp_max: Vector2 = Vector2((r.rect.end - Vector2i(1, 1)) * TILE) - Vector2(8.0, 8.0)
	if clamp_min.x > clamp_max.x or clamp_min.y > clamp_max.y:
		return
	var room_mid: Vector2 = tile_to_world(_room_center(r))
	for e: Enemy in _active_room_enemies:
		if not is_instance_valid(e) or e.is_queued_for_deletion() or not e.is_alive():
			continue
		if not room_rect_w.has_point(e.global_position):
			e.global_position = e.global_position.clamp(clamp_min, clamp_max)
			e.velocity = Vector2.ZERO
			e._knockback = Vector2.ZERO
			e.reset_physics_interpolation()
			continue
		# Kilit kapısına (RoomLockGate) sıkışan düşmanı odanın içine it
		for g: RoomLockGate in _lock_gates:
			if not is_instance_valid(g):
				continue
			var g_rect: Rect2 = Rect2(g.global_position - g.gate_size * 0.5, g.gate_size).grow(8.0)
			if g_rect.has_point(e.global_position + Vector2(0, -8)):
				var inward: Vector2 = (room_mid - e.global_position).normalized()
				if inward == Vector2.ZERO:
					inward = Vector2.DOWN
				e.global_position = (e.global_position + inward * 14.0).clamp(clamp_min, clamp_max)
				e._knockback = Vector2.ZERO
				e.reset_physics_interpolation()
				break


func _spawn_room_encounter(r: DungeonLayout.Room) -> void:
	var cell: Vector2i = r.grid_pos
	var entries: Array = _pending_encounters.get(cell, [])
	_pending_encounters.erase(cell)
	_active_room_enemies.clear()
	_wave_delay_timer = 0.0
	var extra_waves: Array = _pending_waves.get(cell, []) as Array
	_active_wave_idx = 1
	_active_wave_total = 1 + extra_waves.size()
	if r.type == DungeonLayout.RoomType.PORTAL:
		_guards_left = entries.size()
	_spawn_wave_entries(r, entries)


func _spawn_wave_entries(r: DungeonLayout.Room, entries: Array) -> void:
	var safe_min: Vector2 = Vector2((r.rect.position + Vector2i(2, 2)) * TILE)
	var safe_max: Vector2 = Vector2((r.rect.end - Vector2i(2, 2)) * TILE)
	var room_mid: Vector2 = tile_to_world(_room_center(r))
	if safe_min.x > safe_max.x:
		safe_min.x = room_mid.x
		safe_max.x = room_mid.x
	if safe_min.y > safe_max.y:
		safe_min.y = room_mid.y
		safe_max.y = room_mid.y
	var chosen_positions: Array[Vector2] = []
	for item: Dictionary in entries:
		var scene: PackedScene = item["scene"] as PackedScene
		var preferred: Vector2 = (item["pos"] as Vector2).clamp(safe_min, safe_max)
		var pos: Vector2 = _find_safe_enemy_spawn(r, preferred, safe_min, safe_max, room_mid, chosen_positions)
		chosen_positions.append(pos)
		var is_guard: bool = bool(item.get("is_guard", false))
		var enemy: Enemy = scene.instantiate() as Enemy
		enemy.position = pos
		enemy._spawn_grace = 0.36
		content.add_child(enemy)
		enemy.home = enemy.global_position
		enemy.reset_physics_interpolation()
		if is_guard:
			enemy.died.connect(_on_guard_died)
		_active_room_enemies.append(enemy)
		# Boşluk sisinden belirme efekti
		HitSparks.spawn(content, pos + Vector2(0, -10), Color(0.62, 0.94, 1.0), 7)
		enemy.modulate.a = 0.0
		enemy.scale = Vector2(0.65, 1.25)
		var tw: Tween = enemy.create_tween().set_parallel(true)
		tw.tween_property(enemy, "modulate:a", 1.0, 0.25)
		tw.tween_property(enemy, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Düşman doğma noktasını kapı kilitlerinden (RoomLockGate), duvar/sütun çarpışmalarından
## ve oyuncunun hemen üstünden uzak tutarak takılmayı tamamen önler.
func _is_clear_enemy_spawn(pos: Vector2, r: DungeonLayout.Room, min_player_dist: float, chosen: Array[Vector2]) -> bool:
	if player != null and pos.distance_to(player.global_position) < min_player_dist:
		return false
	if player != null and player.has_frozen_mage() and pos.distance_to(player.get_frozen_mage_pos()) < min_player_dist * 0.75:
		return false
	# Koridor kapı ağızları / RoomLockGate etrafında geniş güvenli tampon (takılma önleme)
	var center_tile: Vector2i = _room_center(r)
	for nb: Vector2i in r.connections:
		var dir: Vector2i = nb - r.grid_pos
		var door_pos: Vector2
		if dir == Vector2i.UP:
			door_pos = Vector2(center_tile.x * TILE + TILE * 0.5, r.rect.position.y * TILE)
		elif dir == Vector2i.DOWN:
			door_pos = Vector2(center_tile.x * TILE + TILE * 0.5, r.rect.end.y * TILE)
		elif dir == Vector2i.LEFT:
			door_pos = Vector2(r.rect.position.x * TILE, center_tile.y * TILE + TILE * 0.5)
		elif dir == Vector2i.RIGHT:
			door_pos = Vector2(r.rect.end.x * TILE, center_tile.y * TILE + TILE * 0.5)
		else:
			continue
		if pos.distance_to(door_pos) < 44.0:
			return false
	for g: RoomLockGate in _lock_gates:
		if not is_instance_valid(g):
			continue
		var g_rect: Rect2 = Rect2(g.global_position - g.gate_size * 0.5, g.gate_size).grow(28.0)
		if g_rect.has_point(pos) or g_rect.has_point(pos + Vector2(0, -8)):
			return false
	if _boss_merchant_gate != null and is_instance_valid(_boss_merchant_gate):
		var bg_rect: Rect2 = Rect2(_boss_merchant_gate.global_position - _boss_merchant_gate.gate_size * 0.5, _boss_merchant_gate.gate_size).grow(28.0)
		if bg_rect.has_point(pos) or bg_rect.has_point(pos + Vector2(0, -8)):
			return false
	for prev: Vector2 in chosen:
		if pos.distance_to(prev) < 20.0:
			return false
	# Fizik çakışma kontrolü (duvarlar, kapı kilitleri, sütunlar, kitaplıklar, sandıklar)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space != null:
		var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		var circ: CircleShape2D = CircleShape2D.new()
		circ.radius = 12.0
		q.shape = circ
		q.collision_mask = 1
		q.transform = Transform2D(0.0, pos + Vector2(0, -8))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true


func _find_safe_enemy_spawn(r: DungeonLayout.Room, preferred: Vector2, safe_min: Vector2, safe_max: Vector2, room_mid: Vector2, chosen: Array[Vector2]) -> Vector2:
	if _is_clear_enemy_spawn(preferred, r, 56.0, chosen):
		return preferred
	# Önce oyuncudan uzak yönde dene, sonra oda içinde serbest nokta ara
	if player != null:
		var away: Vector2 = room_mid - player.global_position
		if away.length_squared() < 4.0:
			away = Vector2.UP
		var pushed: Vector2 = (player.global_position + away.normalized() * 72.0).clamp(safe_min, safe_max)
		if _is_clear_enemy_spawn(pushed, r, 56.0, chosen):
			return pushed
	for min_dist: float in [56.0, 32.0, 0.0]:
		for attempt: int in 28:
			var cand: Vector2 = Vector2(
				rng.randf_range(safe_min.x, safe_max.x),
				rng.randf_range(safe_min.y, safe_max.y)
			)
			if _is_clear_enemy_spawn(cand, r, min_dist, chosen):
				return cand
	return room_mid


func _lock_room(r: DungeonLayout.Room) -> void:
	_is_room_locked = true
	_locked_cell = r.grid_pos
	_lock_gates.clear()
	var center: Vector2i = _room_center(r)
	var boss_room: bool = r.type == DungeonLayout.RoomType.BOSS
	for nb: Vector2i in r.connections:
		# Boss -> Tüccar kapısı zaten boss yenilene kadar mühürlü (_boss_merchant_gate)
		if boss_room and layout.has_merchant and nb == layout.merchant_pos and _boss_merchant_gate != null and is_instance_valid(_boss_merchant_gate):
			continue
		var gate: RoomLockGate = _create_door_gate(r, nb, boss_room)
		if gate != null:
			_lock_gates.append(gate)
	var cam: GameCamera = GameCamera.get_current(player)
	if cam != null:
		cam.add_trauma(0.22)
	if not _lock_gates.is_empty():
		var sfx_pos: Vector2 = player.global_position if player != null else _lock_gates[0].global_position
		Sfx.play_at(self, sfx_pos, SFX_GATE_SLAM_CLANG, -1.5, 0.04, 0.58)
		Sfx.play_at(self, sfx_pos, SFX_GATE_SLAM_THUD, -2.5, 0.04, 0.72)


func _create_door_gate(r: DungeonLayout.Room, nb: Vector2i, boss_room: bool, magic_barrier: bool = false) -> RoomLockGate:
	var center: Vector2i = _room_center(r)
	var dir: Vector2i = nb - r.grid_pos
	var gate: RoomLockGate = RoomLockGate.new()
	if dir == Vector2i.UP:
		gate.configure(Vector2(3 * TILE, TILE), boss_room, magic_barrier)
		gate.position = Vector2(center.x * TILE + TILE * 0.5, (r.rect.position.y - 1) * TILE + TILE * 0.5)
	elif dir == Vector2i.DOWN:
		gate.configure(Vector2(3 * TILE, TILE), boss_room, magic_barrier)
		gate.position = Vector2(center.x * TILE + TILE * 0.5, r.rect.end.y * TILE + TILE * 0.5)
	elif dir == Vector2i.LEFT:
		gate.configure(Vector2(TILE, 3 * TILE), boss_room, magic_barrier)
		gate.position = Vector2((r.rect.position.x - 1) * TILE + TILE * 0.5, center.y * TILE + TILE * 0.5)
	elif dir == Vector2i.RIGHT:
		gate.configure(Vector2(TILE, 3 * TILE), boss_room, magic_barrier)
		gate.position = Vector2(r.rect.end.x * TILE + TILE * 0.5, center.y * TILE + TILE * 0.5)
	else:
		gate.queue_free()
		return null
	content.add_child(gate)
	return gate


func _unlock_current_room(play_fx: bool) -> void:
	_is_room_locked = false
	_locked_cell = Vector2i(9999, 9999)
	for g: RoomLockGate in _lock_gates:
		if is_instance_valid(g):
			g.unlock_and_free(play_fx)
	_lock_gates.clear()
	if play_fx:
		if player != null:
			Sfx.play_at(self, player.global_position, SFX_GATE_OPEN, -4.0, 0.05, 0.92)
		var cam: GameCamera = GameCamera.get_current(player)
		if cam != null:
			cam.add_trauma(0.18)
		_check_portal_open()


## Katın tamamında (hem bekleyen odalarda hem sahnede) yaşayan düşman kaldı mı?
func _has_remaining_stage_enemies() -> bool:
	for cell: Vector2i in _pending_encounters:
		var arr: Array = _pending_encounters[cell] as Array
		if arr != null and not arr.is_empty():
			return true
	for cell: Vector2i in _pending_waves:
		var warr: Array = _pending_waves[cell] as Array
		if warr != null and not warr.is_empty():
			return true
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.has_method("is_alive") and not e.is_alive():
			continue
		return true
	return false


func _check_portal_open() -> void:
	if portal == null or portal.is_open:
		return
	if not _has_remaining_stage_enemies():
		portal.open()


# ---------- Geometri ----------

## Başlangıç/boss dışındaki odalara tip verir. Son oda: son seviyede boss, diğerlerinde portal odası;
## ondan hemen önceki oda her seviyede bir kontrol noktası odasıdır.
func _assign_room_types() -> void:
	var counts: Dictionary = {}
	var last_level: bool = level >= MAX_LEVELS
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		match r.type:
			DungeonLayout.RoomType.START:
				continue
			DungeonLayout.RoomType.BOSS:
				if not last_level:
					r.type = DungeonLayout.RoomType.PORTAL
				continue
			DungeonLayout.RoomType.CHECKPOINT:
				continue
			DungeonLayout.RoomType.MERCHANT:
				continue
		r.type = _pick_room_type(r, counts)


func _pick_room_type(r: DungeonLayout.Room, counts: Dictionary) -> DungeonLayout.RoomType:
	var pool: Array = []
	var total: float = 0.0
	for entry: Array in ROOM_TYPE_TABLE:
		if r.distance < entry[2] or counts.get(entry[0], 0) >= entry[3]:
			continue
		# Aynı tip arka arkaya çok çıkmasın: tekrar ettikçe ağırlığı düşer
		var w: float = float(entry[1]) / (1.0 + 0.4 * float(counts.get(entry[0], 0)))
		pool.append([entry[0], w, entry[2], entry[3]])
		total += w
	if pool.is_empty():
		return DungeonLayout.RoomType.HALL
	var roll: float = rng.randf() * total
	for entry: Array in pool:
		roll -= entry[1]
		if roll <= 0.0:
			counts[entry[0]] = counts.get(entry[0], 0) + 1
			return entry[0]
	var last: Array = pool[pool.size() - 1]
	counts[last[0]] = counts.get(last[0], 0) + 1
	return last[0]


func _assign_room_rects() -> void:
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		var size: Vector2i
		match r.type:
			DungeonLayout.RoomType.START: size = Vector2i(14, 10)
			DungeonLayout.RoomType.CHECKPOINT: size = Vector2i(12, 10)
			DungeonLayout.RoomType.BOSS: size = Vector2i(24, 16)
			DungeonLayout.RoomType.PORTAL: size = Vector2i(22, 14)
			DungeonLayout.RoomType.MERCHANT: size = Vector2i(14, 10)
			DungeonLayout.RoomType.ARENA: size = Vector2i(rng.randi_range(20, 24), rng.randi_range(13, 16))
			DungeonLayout.RoomType.HALL: size = Vector2i(22, 14)
			DungeonLayout.RoomType.STOREROOM: size = Vector2i(rng.randi_range(16, 18), rng.randi_range(11, 12))
			DungeonLayout.RoomType.LIBRARY: size = Vector2i(rng.randi_range(18, 22), rng.randi_range(12, 14))
			DungeonLayout.RoomType.PASSAGE: size = Vector2i(rng.randi_range(12, 15), rng.randi_range(9, 11))
			DungeonLayout.RoomType.ELITE: size = Vector2i(20, 14)
			_: size = Vector2i(rng.randi_range(14, 22), rng.randi_range(10, 15))
		# Rush: the single combat room also hosts the Bond puzzle, so give it room for a 4+ pack
		if GameConfig.dungeon_mode == GameConfig.DungeonMode.RUSH and r.distance == 1:
			size = Vector2i(maxi(size.x, 18), maxi(size.y, 12))
		r.rect = Rect2i(p * CELL + (CELL - size) / 2, size)


func _build_room_overlays() -> void:
	room_overlay.clear_rects()
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		var col: Color = ROOM_TINTS.get(r.type, Color(0, 0, 0, 0))
		if col.a > 0.0:
			room_overlay.add_rect(Rect2(Vector2(r.rect.position * TILE), Vector2(r.rect.size * TILE)), col)


func _carve_floor() -> void:
	for p: Vector2i in layout.rooms:
		var rect: Rect2i = layout.get_room(p).rect
		for x: int in range(rect.position.x, rect.end.x):
			for y: int in range(rect.position.y, rect.end.y):
				_floor[Vector2i(x, y)] = true
	for e: Array in layout.get_edges():
		var c: Rect2i = _corridor_rect(e[0], e[1])
		for x: int in range(c.position.x, c.end.x):
			for y: int in range(c.position.y, c.end.y):
				_floor[Vector2i(x, y)] = true


## a solda/üstte, b sağda/altta. Koridor 3 tile genişliğinde.
func _corridor_rect(a: Vector2i, b: Vector2i) -> Rect2i:
	var ra: Rect2i = layout.get_room(a).rect
	var rb: Rect2i = layout.get_room(b).rect
	var center: Vector2i = a * CELL + CELL / 2
	if a.y == b.y:
		return Rect2i(ra.end.x, center.y - 1, rb.position.x - ra.end.x, 3)
	return Rect2i(center.x - 1, ra.end.y, 3, rb.position.y - ra.end.y)


func _paint_tiles() -> void:
	var walls: Dictionary = {}
	var alt_blocks: Dictionary = {}   ## 2x2 blok -> açık tonlu mu
	for t: Vector2i in _floor:
		var block: Vector2i = Vector2i(floori(t.x / 2.0), floori(t.y / 2.0))
		if not alt_blocks.has(block):
			alt_blocks[block] = rng.randf() < 0.22
		var idx: int = posmod(t.x, 2) + posmod(t.y, 2) * 2
		var variants: Array[Vector2i] = T_FLOOR_ALT_SET if alt_blocks[block] else T_FLOOR_SET
		floor_layer.set_cell(t, SRC_ID, variants[idx])
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				var n: Vector2i = t + Vector2i(dx, dy)
				if not _floor.has(n):
					walls[n] = true
	for w: Vector2i in walls:
		var f_n: bool = _floor.has(w + Vector2i.UP)
		var f_s: bool = _floor.has(w + Vector2i.DOWN)
		var f_w: bool = _floor.has(w + Vector2i.LEFT)
		var f_e: bool = _floor.has(w + Vector2i.RIGHT)
		var f_nw: bool = _floor.has(w + Vector2i(-1, -1))
		var f_ne: bool = _floor.has(w + Vector2i(1, -1))
		var f_sw: bool = _floor.has(w + Vector2i(-1, 1))
		var f_se: bool = _floor.has(w + Vector2i(1, 1))
		var atlas: Vector2i = T_WALL_TOP
		var alt: int = 0
		if f_s:
			# Altında zemin olan duvar = ön yüz (3/4 bakış hissi)
			atlas = T_WALL_FACE
		elif f_n:
			# Üstünde zemin olan duvar = alt duvar veya dış koridor köşesi
			if f_e:
				atlas = T_WALL_OUTER_BL
			elif f_w:
				atlas = T_WALL_OUTER_BR
			else:
				atlas = T_WALL_BOTTOM
		elif f_e:
			# Sol duvar (zemin sağda): altında ön yüz sırası başlıyorsa dış kapı köşesi
			if _floor.has(w + Vector2i(0, 2)):
				atlas = T_WALL_CAP_L
			else:
				atlas = T_WALL_SIDE_L
		elif f_w:
			# Sağ duvar (zemin solda): altında ön yüz sırası başlıyorsa dış kapı köşesi
			if _floor.has(w + Vector2i(0, 2)):
				atlas = T_WALL_CAP_R
			else:
				atlas = T_WALL_SIDE_R
		else:
			# Sadece çapraz komşusu zemin olan iç köşeler
			if f_ne and not f_nw and not f_se and not f_sw:
				atlas = T_WALL_INNER_BL
			elif f_nw and not f_ne and not f_se and not f_sw:
				atlas = T_WALL_INNER_BR
			elif f_se and not f_sw and not f_ne and not f_nw:
				atlas = T_WALL_SIDE_L
			elif f_sw and not f_se and not f_ne and not f_nw:
				atlas = T_WALL_SIDE_R
			elif _is_convex_corner_cap(w):
				atlas = T_WALL_RIM
				alt = RIM_SOLID_ALT
		wall_layer.set_cell(w, SRC_ID, atlas, alt)
	# Ön yüzlerin ve iç üst köşelerin üstüne taş kenar (boş hücreye; çarpışmasız dekor)
	for w: Vector2i in walls:
		var above: Vector2i = w + Vector2i.UP
		if walls.has(above) or _floor.has(above):
			continue
		if _floor.has(w + Vector2i.DOWN):
			decor_layer.set_cell(above, SRC_ID, T_WALL_RIM)
		else:
			var cur: Vector2i = wall_layer.get_cell_atlas_coords(w)
			if cur == T_WALL_SIDE_L and _floor.has(w + Vector2i(1, 1)) and walls.has(w + Vector2i.RIGHT) and not _floor.has(w + Vector2i.RIGHT):
				decor_layer.set_cell(above, SRC_ID, T_WALL_INNER_TL)
			elif cur == T_WALL_SIDE_R and _floor.has(w + Vector2i(-1, 1)) and walls.has(w + Vector2i.LEFT) and not _floor.has(w + Vector2i.LEFT):
				decor_layer.set_cell(above, SRC_ID, T_WALL_INNER_TR)
	_place_torches(walls)


## Ön yüz sırasının ucundaki köşe tuğlasının hemen üstündeki hücre mi?
## (yanında zemin var, altında zemin olmayan bir ön yüz hücresi var)
func _is_convex_corner_cap(c: Vector2i) -> bool:
	if _floor.has(c):
		return false
	var below: Vector2i = c + Vector2i.DOWN
	if _floor.has(below) or not _floor.has(below + Vector2i.DOWN):
		return false
	return _floor.has(c + Vector2i.LEFT) or _floor.has(c + Vector2i.RIGHT)


## Hücre bir yan duvar mı? (zemin değil, yanında zemin var, ön yüz/alt duvar değil)
func _is_side_wall(c: Vector2i, side: Vector2i) -> bool:
	if _floor.has(c) or not _floor.has(c + side):
		return false
	return not _floor.has(c + Vector2i.DOWN) and not _floor.has(c + Vector2i.UP)


func _is_clean_front_wall(w: Vector2i, walls: Dictionary) -> bool:
	if not _floor.has(w + Vector2i.DOWN):
		return false
	# Sol ve sağ komşular da düz ön yüz duvarı olmalı (köşe / yan duvar / kapı ağzı değil)
	if not (walls.has(w + Vector2i.LEFT) and _floor.has(w + Vector2i(-1, 1))):
		return false
	if not (walls.has(w + Vector2i.RIGHT) and _floor.has(w + Vector2i(1, 1))):
		return false
	# Üstünde başka bir WallLayer duvarı veya zemin olmamalı (aksi halde y-sort ile sancak/meşale duvarın arkasına düşer)
	if walls.has(w + Vector2i.UP) or _floor.has(w + Vector2i.UP):
		return false
	if walls.has(w + Vector2i(-1, -1)) or walls.has(w + Vector2i(1, -1)):
		return false
	return true


## Ön yüz duvarlarına çeşitli dekorlar: hayalet meşaleler, tüten sönük meşaleler, kırık şamdanlar,
## yırtık sancaklar ve çatlak/parmaklıklı duvar taş varyasyonları!
func _place_torches(walls: Dictionary) -> void:
	var lit_frames: SpriteFrames = SpriteFrames.new()
	lit_frames.set_animation_speed("default", 9.0)
	var smolder_frames: SpriteFrames = SpriteFrames.new()
	smolder_frames.set_animation_speed("default", 6.5)
	for i: int in 6:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = TORCH_SCENE_TEX
		at.region = Rect2(0, i * 48, 32, 48)
		lit_frames.add_frame("default", at)
		var st: AtlasTexture = AtlasTexture.new()
		st.atlas = TORCH_SMOLDER_TEX
		st.region = Rect2(0, i * 48, 32, 48)
		smolder_frames.add_frame("default", st)

	var torch_sh: Shader = Shader.new()
	torch_sh.code = TORCH_FLAME_ONLY_SHADER
	var torch_mat: ShaderMaterial = ShaderMaterial.new()
	torch_mat.shader = torch_sh

	var glow_grad: Gradient = Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	glow_grad.colors = PackedColorArray([
		Color(0.55, 0.94, 1.0, 0.32),
		Color(0.28, 0.78, 0.95, 0.16),
		Color(0.14, 0.45, 0.72, 0.05),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var glow_tex: GradientTexture2D = GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.width = 48
	glow_tex.height = 48
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)
	var glow_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var placed_x: Dictionary = {}
	for w: Vector2i in walls:
		if not _is_clean_front_wall(w, walls):
			continue
		var base_pos: Vector2 = Vector2(w * TILE) + Vector2(TILE * 0.5, TILE)

		# %18 olasılıkla duvar ön yüzüne benzersiz çatlak/parmaklık/halka/yosun taş varyasyonu ekle
		if rng.randf() < 0.18:
			var wv: Sprite2D = Sprite2D.new()
			wv.texture = WALL_VARS_TEX
			wv.region_enabled = true
			# Satır 3 (y=48): 8 adet 16x16 ön yüz taş varyasyonu (çatlak, eksik taş, parlayan yarık, parmaklık, halka)
			var col_i: int = rng.randi_range(1, 7)
			wv.region_rect = Rect2(float(col_i * 16), 48.0, 16.0, 16.0)
			wv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			wv.position = base_pos + Vector2(0, -1)
			wv.offset = Vector2(0, -7)
			content.add_child(wv)

		var row_key: int = w.y
		var last_x: int = int(placed_x.get(row_key, -9999))
		if absi(w.x - last_x) < 4:
			continue
		var roll: float = rng.randf()
		if roll > 0.52:
			continue
		placed_x[row_key] = w.x
		if roll < 0.14:
			# Yanmakta olan hayalet meşale + en dış katmanda (z_index = 30) additive glow
			var torch: AnimatedSprite2D = AnimatedSprite2D.new()
			torch.sprite_frames = lit_frames
			torch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			torch.material = torch_mat
			torch.position = base_pos + Vector2(0, -1)
			torch.offset = Vector2(0, -9)
			torch.frame = rng.randi_range(0, 5)
			torch.play()
			content.add_child(torch)
			var glow: Sprite2D = Sprite2D.new()
			glow.name = "TorchGlow"
			glow.texture = glow_tex
			glow.material = glow_mat
			glow.z_as_relative = false
			glow.z_index = 30
			glow.position = Vector2(0, -8)
			torch.add_child(glow)
		elif roll < 0.25:
			# Tüten, sönmeye yüz tutmuş dumanlı meşale + en dış katmanda yumuşak kısık glow
			var sm: AnimatedSprite2D = AnimatedSprite2D.new()
			sm.sprite_frames = smolder_frames
			sm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sm.material = torch_mat
			sm.position = base_pos + Vector2(0, -1)
			sm.offset = Vector2(0, -9)
			sm.frame = rng.randi_range(0, 5)
			sm.play()
			content.add_child(sm)
			var sm_glow: Sprite2D = Sprite2D.new()
			sm_glow.name = "TorchGlow"
			sm_glow.texture = glow_tex
			sm_glow.material = glow_mat
			sm_glow.z_as_relative = false
			sm_glow.z_index = 30
			sm_glow.position = Vector2(0, -7)
			sm_glow.scale = Vector2(0.62, 0.62)
			sm_glow.modulate = Color(1.0, 1.0, 1.0, 0.45)
			sm.add_child(sm_glow)
		elif roll < 0.36:
			# Sönük, kırık veya boş duvar meşale varyantı (dungeon_wall_torch_variants_96x32)
			var tv: Sprite2D = Sprite2D.new()
			tv.texture = TORCH_VARIANTS_TEX
			tv.region_enabled = true
			var v_idx: int = rng.randi_range(1, 5)
			tv.region_rect = Rect2(float(v_idx * 16), 0.0, 16.0, 32.0)
			tv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tv.position = base_pos + Vector2(0, -1)
			tv.offset = Vector2(0, -11)
			content.add_child(tv)
		elif roll < 0.45:
			# Yırtık krallık / hollow duvar sancağı (16px duvar ön yüzüne tam oturur)
			var banner: Sprite2D = Sprite2D.new()
			banner.texture = BANNERS_TEX
			banner.region_enabled = true
			banner.region_rect = Rect2(float((rng.randi() % 4) * 24), 0.0, 24.0, 32.0)
			banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			banner.scale = Vector2(0.58, 0.54)
			banner.position = base_pos + Vector2(0, -1)
			banner.offset = Vector2(0, -13.5)
			content.add_child(banner)
		else:
			# Kırık şamdan veya asılı paslı zincir (3 varyant)
			var sconce: Sprite2D = Sprite2D.new()
			sconce.texture = SCONCES_TEX
			sconce.region_enabled = true
			sconce.region_rect = Rect2(float((rng.randi() % 3) * 16), 0.0, 16.0, 16.0)
			sconce.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sconce.position = base_pos + Vector2(0, -1)
			sconce.offset = Vector2(0, -9)
			content.add_child(sconce)


# ---------- İçerik ----------

func _effective_depth(r: DungeonLayout.Room) -> int:
	var rush_bonus: int = 2 if GameConfig.dungeon_mode == GameConfig.DungeonMode.RUSH else 0
	return r.distance + (level - 1) * 2 + rush_bonus


func _populate_rooms() -> void:
	for p: Vector2i in layout.rooms:
		var r: DungeonLayout.Room = layout.get_room(p)
		var c: Vector2 = tile_to_world(_room_center(r))
		match r.type:
			DungeonLayout.RoomType.START:
				# Oyuncu giriş portalından çıkar; ilk kontrol noktası otomatik yanar
				entry_portal = Portal.new()
				entry_portal.entry = true
				entry_portal.position = c + Vector2(0, -6)
				content.add_child(entry_portal)
				_spawn_checkpoint(c + Vector2(40, 2), true)
			DungeonLayout.RoomType.CHECKPOINT:
				_spawn_checkpoint(c + Vector2(0, 4))
			DungeonLayout.RoomType.BOSS:
				_build_boss_room(r, c)
			DungeonLayout.RoomType.PORTAL:
				_build_portal_room(r, c)
			DungeonLayout.RoomType.MERCHANT:
				_spawn_merchant(c + Vector2(0, 6))
			_:
				_populate_typed_room(r)


func _spawn_checkpoint(pos: Vector2, auto_lit: bool = false) -> void:
	var cp: Checkpoint = Checkpoint.new()
	cp.start_lit = auto_lit
	cp.position = pos
	content.add_child(cp)


func _spawn_merchant(pos: Vector2) -> void:
	_build_merchant_chamber(pos - Vector2(0, 6))
	var m: DungeonMerchant = DungeonMerchant.new()
	m.position = pos
	content.add_child(m)


## Merchant's Hollow Alcove (14x10 room, walkable interior ~192x128):
## Worn rug, flickering pale candles, trade sacks, corner crates, and soft cyan glow.
func _build_merchant_chamber(c: Vector2) -> void:
	var decor: _MerchantChamberDecor = _MerchantChamberDecor.new()
	decor.position = c
	content.add_child(decor)
	for v: Vector2 in [Vector2(-74, -40), Vector2(74, -40), Vector2(-74, 42), Vector2(74, 42)]:
		_spawn_block(TestBlock.Kind.CRATE, c + v, Vector2(14, 14))
	var dec_pos: Array[Vector2] = [Vector2(-52, -24), Vector2(54, 22), Vector2(-50, 32), Vector2(48, -30)]
	for i: int in dec_pos.size():
		var dec: Sprite2D = Sprite2D.new()
		dec.texture = DECALS_TEX
		dec.region_enabled = true
		dec.region_rect = Rect2(float((i % 3) * 32), 0.0, 32.0, 32.0)
		dec.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dec.position = c + dec_pos[i]
		dec.z_index = -2
		dec.modulate = Color(0.82, 0.9, 0.96, 0.6)
		content.add_child(dec)


class _MerchantChamberDecor extends Node2D:
	var _t: float = 0.0

	func _ready() -> void:
		z_index = -3
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# Worn charcoal rug with pale-cyan trim under the merchant
		draw_rect(Rect2(-46, -22, 92, 52), Color(0.10, 0.11, 0.15, 0.80))
		draw_rect(Rect2(-46, -22, 92, 52), Color(0.42, 0.78, 0.86, 0.52), false, 1.5)
		draw_rect(Rect2(-39, -16, 78, 40), Color(0.36, 0.64, 0.74, 0.28), false, 1.0)
		for i: int in 5:
			var x: float = -30.0 + float(i) * 15.0
			draw_line(Vector2(x, -10), Vector2(x + 6.0, 18.0), Color(0.34, 0.6, 0.7, 0.16), 1.0)
		# Flickering pale candle pools near the four corners + soft cyan haze at center
		var glow: Texture2D = HouseProp.get_soft_glow_texture()
		for p: Vector2 in [Vector2(-68, -36), Vector2(68, -36), Vector2(-68, 38), Vector2(68, 38)]:
			var fl: float = 0.85 + 0.15 * sin(_t * 5.0 + p.x)
			draw_texture_rect(glow, Rect2(p - Vector2(24, 24), Vector2(48, 48)), false, Color(0.7, 0.9, 1.0, 0.28 * fl))
			draw_rect(Rect2(p + Vector2(-1, -2), Vector2(2, 4)), Color(0.92, 0.96, 1.0, 0.92))
		var pulse: float = 0.8 + 0.2 * sin(_t * 1.6)
		draw_texture_rect(glow, Rect2(Vector2(-56, -38), Vector2(112, 76)), false, Color(0.5, 0.88, 0.98, 0.18 * pulse))
		# Sacks and glinting coins beside the rug
		draw_rect(Rect2(-42, 12, 10, 8), Color(0.34, 0.3, 0.26, 0.95))
		draw_rect(Rect2(-40, 10, 6, 3), Color(0.44, 0.4, 0.34, 0.95))
		draw_rect(Rect2(34, 13, 9, 7), Color(0.3, 0.28, 0.26, 0.95))
		for k: Vector2 in [Vector2(26, 5), Vector2(30, 8), Vector2(-26, 9), Vector2(-22, 6)]:
			draw_rect(Rect2(k, Vector2(2, 2)), Color(0.95, 0.82, 0.38, 0.9))


func _build_boss_room(r: DungeonLayout.Room, c: Vector2) -> void:
	var boss_scene: PackedScene = _pick_boss_scene()
	if boss_scene == SCN_BOSS_ARDOR:
		_build_ardor_arena(c)
	else:
		_build_unsevered_arena(c)
	# Boss'un ardındaki Tüccar odası kapısını boss yenilene kadar büyülü bariyerle mühürle
	if layout.has_merchant and r.is_connected_to(layout.merchant_pos):
		_boss_merchant_gate = _create_door_gate(r, layout.merchant_pos, true, true)
	var boss: Enemy = boss_scene.instantiate() as Enemy
	boss.position = c + Vector2(0, 6)
	content.add_child(boss)
	boss.connect("defeated", func() -> void:
		_mark_room_cleared(r.grid_pos)
		if _boss_merchant_gate != null and is_instance_valid(_boss_merchant_gate):
			_boss_merchant_gate.unlock_and_free(true)
			_boss_merchant_gate = null
		game_completed.emit()
		_spawn_severing_portal(c + Vector2(0, -20)))


## Bespoke Weeping Sanctum arena for The Unsevered:
## - Ruined colonnade of 4 inner sanctum pillars + 4 outer aisle pillars (all casting clean shockwave shadows!)
## - Cracked moonlit-cyan stone dais, concentric severing seal rings, radial fractures, and corner crates
func _build_unsevered_arena(c: Vector2) -> void:
	var decor: _UnseveredArenaDecor = _UnseveredArenaDecor.new()
	decor.position = c
	content.add_child(decor)

	# 4 inner sanctum pillars around the weeping statue (prime cover against Shockwaves & Soul Barrage)
	for s: Vector2 in [Vector2(-82, -50), Vector2(82, -50), Vector2(-82, 50), Vector2(82, 50)]:
		_spawn_block(TestBlock.Kind.WALL, c + s, Vector2(18, 24))

	# 4 outer nave colonnade pillars (keeps all 4 door approaches completely wide open!)
	for s: Vector2 in [Vector2(-142, -50), Vector2(142, -50), Vector2(-142, 50), Vector2(142, 50)]:
		_spawn_block(TestBlock.Kind.WALL, c + s, Vector2(16, 24))

	# Corner crates tucked neatly into the ruined sanctum corners
	for v: Vector2 in [Vector2(-164, -96), Vector2(164, -96), Vector2(-164, 96), Vector2(164, 96)]:
		_spawn_block(TestBlock.Kind.CRATE, c + v, Vector2(14, 14))

	# Cold moonlit-slate floor decals around the sanctum nave
	var decal_offsets: Array[Vector2] = [
		Vector2(-112, -82), Vector2(112, -82), Vector2(-112, 82), Vector2(112, 82),
		Vector2(-46, -86), Vector2(46, 86),
	]
	for i: int in decal_offsets.size():
		var dec: Sprite2D = Sprite2D.new()
		dec.texture = DECALS_TEX
		dec.region_enabled = true
		dec.region_rect = Rect2(float((i % 3) * 32), 0.0, 32.0, 32.0)
		dec.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dec.position = c + decal_offsets[i]
		dec.z_index = -2
		dec.modulate = Color(0.74, 0.88, 0.96, 0.72)
		content.add_child(dec)


class _UnseveredArenaDecor extends Node2D:
	func _ready() -> void:
		z_index = -3
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		# Moonlit stone sanctum dais beneath the fused weeping statue
		draw_circle(Vector2(0, 4), 56.0, Color(0.08, 0.14, 0.20, 0.34))
		draw_circle(Vector2(0, 4), 34.0, Color(0.14, 0.24, 0.32, 0.42))
		# Concentric pale-cyan severing seal rings
		draw_arc(Vector2(0, 4), 56.0, 0.0, TAU, 40, Color(0.42, 0.82, 0.92, 0.34), 2.0)
		draw_arc(Vector2(0, 4), 48.0, 0.0, TAU, 36, Color(0.58, 0.92, 1.0, 0.18), 1.0)
		draw_arc(Vector2(0, 4), 34.0, 0.0, TAU, 28, Color(0.52, 0.90, 0.98, 0.42), 1.5)
		# Subtle ruined cathedral floor runner lines along N/S & E/W axes
		draw_line(Vector2(-150, 4), Vector2(-62, 4), Color(0.40, 0.76, 0.88, 0.18), 2.0)
		draw_line(Vector2(62, 4), Vector2(150, 4), Color(0.40, 0.76, 0.88, 0.18), 2.0)
		draw_line(Vector2(0, -104), Vector2(0, -56), Color(0.40, 0.76, 0.88, 0.18), 2.0)
		draw_line(Vector2(0, 64), Vector2(0, 108), Color(0.40, 0.76, 0.88, 0.18), 2.0)
		# Radial stone fractures radiating from the cracked statue pedestal toward the 4 inner pillars
		var cracks: Array = [
			[Vector2(-24, -12), Vector2(-68, -40)],
			[Vector2(24, -12), Vector2(68, -40)],
			[Vector2(-24, 20), Vector2(-68, 44)],
			[Vector2(24, 20), Vector2(68, 44)],
		]
		for cr: Array in cracks:
			var a: Vector2 = cr[0] as Vector2
			var b: Vector2 = cr[1] as Vector2
			var mid: Vector2 = a.lerp(b, 0.5) + Vector2(3.0, -4.0)
			draw_line(a, mid, Color(0.05, 0.06, 0.09, 0.72), 2.0)
			draw_line(mid, b, Color(0.05, 0.06, 0.09, 0.58), 1.5)
			draw_line(a, mid, Color(0.48, 0.90, 1.0, 0.28), 1.0)


## Bespoke Hunting Pit arena for The Ardor:
## - Two mid-arena stone cover barricades built for dodging claws & baiting thrown Hollows into WALL SLAMs
## - Four outer pillars for Phase 2/3 thorn volley cover (keeping all 4 door lanes wide open)
## - Floor claw gouges, dried crimson hunting ring, embedded pale thorns, and corner breakables
func _build_ardor_arena(c: Vector2) -> void:
	# Floor claw-scarred hunting pit decor (drawn beneath entities, above floor tiles)
	var decor: _ArdorArenaDecor = _ArdorArenaDecor.new()
	decor.position = c
	content.add_child(decor)

	# 2 solid mid-arena cover walls (ideal for blocking claws & triggering WALL SLAM on thrown Hollows)
	_spawn_block(TestBlock.Kind.WALL, c + Vector2(-86, 0), Vector2(20, 44))
	_spawn_block(TestBlock.Kind.WALL, c + Vector2(86, 0), Vector2(20, 44))

	# 4 outer corner pillars (wide kiting lanes & thorn cover, far from all 4 doors)
	for s: Vector2 in [Vector2(-132, -72), Vector2(132, -72), Vector2(-132, 72), Vector2(132, 72)]:
		_spawn_block(TestBlock.Kind.WALL, c + s, Vector2(16, 24))

	# Corner crates/vases tucked into alcoves (gold + atmosphere, zero obstruction)
	for v: Vector2 in [Vector2(-162, -96), Vector2(162, -96), Vector2(-162, 96), Vector2(162, 96)]:
		_spawn_block(TestBlock.Kind.CRATE, c + v, Vector2(14, 14))

	# Grim-dark floor decals (bones/stains/cracks) around the hunting pit
	var decal_offsets: Array[Vector2] = [
		Vector2(-52, -62), Vector2(54, -58), Vector2(-56, 62), Vector2(48, 66),
		Vector2(-118, -16), Vector2(118, 18), Vector2(0, -82), Vector2(0, 82),
	]
	for i: int in decal_offsets.size():
		var dec: Sprite2D = Sprite2D.new()
		dec.texture = DECALS_TEX
		dec.region_enabled = true
		dec.region_rect = Rect2(float((i % 3) * 32), 0.0, 32.0, 32.0)
		dec.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dec.position = c + decal_offsets[i]
		dec.z_index = -2
		dec.modulate = Color(0.95, 0.72, 0.74, 0.78)
		content.add_child(dec)


class _ArdorArenaDecor extends Node2D:
	func _ready() -> void:
		z_index = -3
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		# Subtle dark crimson hunting pit ring around the center
		draw_circle(Vector2.ZERO, 64.0, Color(0.28, 0.05, 0.08, 0.22))
		draw_arc(Vector2.ZERO, 64.0, 0.0, TAU, 36, Color(0.55, 0.12, 0.16, 0.34), 2.0)
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 28, Color(0.45, 0.10, 0.14, 0.22), 1.0)
		# Deep 3-claw gouges scratched into the stone floor (foreshadowing The Ardor's long claws)
		var gouges: Array = [
			[Vector2(-38, -28), Vector2(-10, -8)],
			[Vector2(14, -36), Vector2(42, -14)],
			[Vector2(-46, 22), Vector2(-18, 42)],
			[Vector2(18, 28), Vector2(48, 12)],
			[Vector2(-68, -4), Vector2(-52, 16)],
			[Vector2(54, -14), Vector2(70, 8)],
		]
		for g: Array in gouges:
			var a: Vector2 = g[0] as Vector2
			var b: Vector2 = g[1] as Vector2
			var perp: Vector2 = (b - a).normalized().orthogonal()
			for k: int in [-1, 0, 1]:
				var off: Vector2 = perp * float(k) * 3.5
				draw_line(a + off, b + off, Color(0.06, 0.04, 0.06, 0.65), 1.5)
				draw_line(a + off + Vector2(0, 1), b + off + Vector2(0, 1), Color(0.62, 0.14, 0.18, 0.42), 1.0)
		# Embedded pale broken neck-thorns near the barricades & hunting circle
		var thorns: Array[Vector2] = [
			Vector2(-62, -32), Vector2(-66, 28), Vector2(62, -26), Vector2(64, 30),
			Vector2(-26, -54), Vector2(28, 52), Vector2(-108, -42), Vector2(106, 44),
		]
		for tp: Vector2 in thorns:
			draw_line(tp, tp + Vector2(4.0, -5.0), Color(0.86, 0.88, 0.92, 0.72), 1.6)
			draw_rect(Rect2(tp - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(0.75, 0.16, 0.22, 0.75))


func _pick_boss_scene() -> PackedScene:
	match GameConfig.boss_choice:
		GameConfig.BossChoice.UNSEVERED:
			return SCN_BOSS_UNSEVERED
		GameConfig.BossChoice.ARDOR:
			return SCN_BOSS_ARDOR
		_:
			return SCN_BOSS_ARDOR if randf() < 0.5 else SCN_BOSS_UNSEVERED


## After the final boss: a Severing Portal rises where it stood. The merchant room behind
## the boss is unsealed at the same time, so the player can shop before stepping through.
func _spawn_severing_portal(pos: Vector2) -> void:
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	var sp: Portal = Portal.new()
	sp.position = pos
	content.add_child(sp)
	sp.open()
	sp.entered.connect(_on_severing_portal_entered)
	if hud != null:
		var msg: String = "THE SEAL BREAKS - step through the portal to sever the bond"
		if layout.has_merchant:
			msg = "THE SEAL BREAKS - the merchant awaits. Step through the portal to end it."
		hud.show_message(msg, 4.0)


func _on_severing_portal_entered(body: Node2D) -> void:
	var p: Player = body as Player
	if _transitioning or p == null or p.is_dead:
		return
	if p.form != Player.Form.WIZARD:
		# Same rule as floor portals: only the Wizard can pass
		return
	_transitioning = true
	player.controls_locked = true
	var secs: int = int((Time.get_ticks_msec() - _run_start_ms) / 1000)
	var stats: Array = [
		["Time", "%d:%02d" % [secs / 60, secs % 60]],
		["Deaths", str(_run_deaths)],
		["Gold", str(player.gold)],
		["Hollow Souls", str(player.hollow_souls)],
	]
	VictoryScreen.show_victory(self, stats)


## Seviye sonu: ortada mühürlü portal, çevresinde bekçiler. Hepsi ölünce portal açılır.
func _build_portal_room(r: DungeonLayout.Room, c: Vector2) -> void:
	portal = Portal.new()
	portal.position = c + Vector2(0, 8)
	content.add_child(portal)
	portal.entered.connect(_on_portal_entered)
	var center: Vector2i = _room_center(r)
	var inner: Rect2i = r.rect.grow(-1)
	var used: Dictionary = {}
	# Portalın çevresi ve kapı şeritleri bekçilerden boş kalsın
	for dx: int in range(-3, 4):
		for dy: int in range(-3, 4):
			used[center + Vector2i(dx, dy)] = true
	for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		_try_spawn_at(center + Vector2i(s.x * 7, s.y * 4), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
	var depth: int = _effective_depth(r) + 2
	var count: int = _scaled_count(2 + level)
	var queued: int = _queue_room_enemies(r.grid_pos, inner, used, count, depth, [_pick_elite(depth)], true)
	_guards_left = queued


func _on_guard_died(_enemy: Enemy) -> void:
	_guards_left = maxi(_guards_left - 1, 0)
	_check_portal_open()


func _on_portal_entered(body: Node2D) -> void:
	if _transitioning:
		return
	var p: Player = body as Player
	if p == null or p.is_dead:
		return
	if p.form != Player.Form.WIZARD:
		# Overn dışarıdayken geçilmez: beden donmuş yerde kalır
		return
	_start_level_transition()


func _start_level_transition() -> void:
	_transitioning = true
	player.controls_locked = true
	var tw_out: Tween = create_tween()
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.45)
	if _bgm_player != null and _bgm_player.playing:
		if _bgm_tween != null and _bgm_tween.is_valid():
			_bgm_tween.kill()
		tw_out.parallel().tween_property(_bgm_player, "volume_db", -32.0, 0.45)
	await tw_out.finished
	generate(0, level + 1)
	await get_tree().create_timer(0.15).timeout
	_play_arrival()
	var tw_in: Tween = create_tween()
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.55)
	await tw_in.finished
	player.controls_locked = false
	_transitioning = false


func _populate_typed_room(r: DungeonLayout.Room) -> void:
	var center: Vector2i = _room_center(r)
	var inner: Rect2i = r.rect.grow(-1)
	var used: Dictionary = {}
	var depth: int = _effective_depth(r)
	var bonus: int = (level - 1) / 2
	var count: int = 0
	var forced: Array = []
	_place_room_cobwebs(r)
	_place_room_floor_decals(r)
	# Her katta en az 1 "THE BOND" mini-bulmacası garantile (Dikilitaş Bağı veya Donmuş Beden Baskı Plakası!)
	var can_puzzle: bool = not _puzzle_placed_this_level and inner.size.x >= 12 and inner.size.y >= 8 and r.type != DungeonLayout.RoomType.LIBRARY
	if can_puzzle and (r.distance == 1 or r.type == DungeonLayout.RoomType.PASSAGE or r.type == DungeonLayout.RoomType.STOREROOM or r.type == DungeonLayout.RoomType.HALL):
		_puzzle_placed_this_level = true
		var p_world: Vector2 = _tile_center(center)
		if (level + int(r.grid_pos.x + r.grid_pos.y)) % 2 == 0:
			BondPuzzle.spawn_body_plate(content, p_world)
		else:
			BondPuzzle.spawn_obelisk_seal(content, p_world)
		# Bulmaca alanını boş bırak (üstüne sandık/sütun düşmesin)
		for dx: int in range(-5, 6):
			for dy: int in range(-2, 3):
				used[center + Vector2i(dx, dy)] = true
	match r.type:
		DungeonLayout.RoomType.ARENA:
			# Geniş dövüş alanı: köşelerde kırılmaz sütunlar, ortası açık; güvenli mesafede tuzaklar
			var ox: int = maxi(4, inner.size.x / 2 - 3)
			var oy: int = maxi(3, inner.size.y / 2 - 3)
			for s: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				_try_spawn_at(center + Vector2i(s.x * ox, s.y * oy), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
			# Geniş arenalarda kenar boşluğunda güvenli dönen bıçak veya kazık tuzakları (asla yol kapatmaz)
			if inner.size.x >= 18 and inner.size.y >= 11 and rng.randf() < 0.5:
				_try_spawn_blade_trap(inner, center, used)
			_try_spawn_traps(inner, center, used, 2)
			for i: int in rng.randi_range(1, 3):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
			count = rng.randi_range(4, 7) + bonus
		DungeonLayout.RoomType.HALL:
			# Sütunlu salon (minimap waystone ikonu): 3 dalgalı yoğun pusulu oda!
			for dy: int in [-4, 4]:
				for dx: int in [-8, -4, 4, 8]:
					_try_spawn_at(center + Vector2i(dx, dy), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
			_try_spawn_traps(inner, center, used, 2)
			for i: int in rng.randi_range(1, 2):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
			var w1_cnt: int = _scaled_count(3 if r.distance <= 1 else rng.randi_range(4, 6) + bonus)
			var w2_cnt: int = _scaled_count(4 if r.distance <= 1 else rng.randi_range(5, 7) + bonus)
			var w3_cnt: int = _scaled_count(4 if r.distance <= 1 else rng.randi_range(5, 7) + bonus)
			var w3_forced: Array = [] if r.distance <= 1 else [_pick_elite(depth)]
			_queue_room_wave_encounter(r.grid_pos, inner, used, [
				{"count": w1_cnt, "forced": []},
				{"count": w2_cnt, "forced": []},
				{"count": w3_cnt, "forced": w3_forced},
			], depth)
			return
		DungeonLayout.RoomType.STOREROOM:
			# Depo: yalnızca sandıklar ve eski vazolar kırılabilir (Altın düşürür)
			for i: int in rng.randi_range(8, 13):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
			count = rng.randi_range(1, 2)
		DungeonLayout.RoomType.LIBRARY:
			# Okunamayan uğursuz kitaplıklar ve okuma masaları (tamamen KIRILMAZ) + birkaç kırılabilir vazo
			_populate_library_props(inner, center, used)
			for i: int in rng.randi_range(2, 4):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
			count = rng.randi_range(1, 2)
		DungeonLayout.RoomType.PASSAGE:
			# Çoğu oda gibi boş, sessiz ve eski taşlı geçit (tuzak yok -> dar odada sıkışma olmaz)
			for i: int in rng.randi_range(0, 2):
				_try_spawn_random(inner, center, used, TestBlock.Kind.CRATE, Vector2(14, 14))
			count = rng.randi_range(1, 3)
		DungeonLayout.RoomType.ELITE:
			# Elit odası: zorunlu güçlü düşman + eskortlar + güvenli kenar tuzakları
			for s: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
				_try_spawn_at(center + Vector2i(s.x * 7, -4), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
				_try_spawn_at(center + Vector2i(s.x * 7, 4), inner, used, TestBlock.Kind.WALL, Vector2(16, 24))
			_try_spawn_traps(inner, center, used, 2)
			forced = [_pick_elite(depth)]
			count = rng.randi_range(3, 4) + bonus
	count = _scaled_count(count)
	if GameConfig.dungeon_mode == GameConfig.DungeonMode.RUSH:
		# Rush: the single combat room is always next to the start, so skip the "near start"
		# softening and guarantee a meaty pack for 4+ link domino chains.
		count = maxi(count, 4)
	elif r.distance <= 1:
		# Rooms next to the start stay a little lighter (no forced elite)
		count = mini(count, 3)
		forced = []
	_queue_room_enemies(r.grid_pos, inner, used, count, depth, forced, false)


## Düşman sayısını yoğunluk çarpanıyla ölçekler. Küçük sayılarda da çarpanın etkisi görünsün diye
## kesirli kısım olasılıkla yukarı yuvarlanır (ör. 2 x 1.2 = 2.4 -> %40 ihtimalle 3).
func _scaled_count(n: int) -> int:
	var x: float = float(n) * enemy_density
	var base: int = floori(x)
	return base + (1 if rng.randf() < x - float(base) else 0)


## Güçlü düşman seçer (etkin derinliğe uygun olanlardan)
func _pick_elite(depth: int) -> PackedScene:
	var options: Array[PackedScene] = []
	for entry: Array in ELITE_POOL:
		if depth >= entry[1]:
			options.append(entry[0])
	if options.is_empty():
		return SCN_PALE
	return options[rng.randi() % options.size()]


## Odaya girildiğinde doğacak düşmanları planlar (oda kilitlenmeden önce dışarı taşamazlar!).
func _plan_enemy_wave(inner: Rect2i, base_used: Dictionary, count: int, depth: int, forced: Array = [], is_guard: bool = false, r: DungeonLayout.Room = null) -> Array[Dictionary]:
	var planned: Array[Dictionary] = []
	var used: Dictionary = base_used.duplicate()
	# Kapı ağızlarının hemen içindeki karoları doğma havuzundan çıkar (kilit kapısına takılmayı önler)
	if r != null:
		var c_tile: Vector2i = _room_center(r)
		for nb: Vector2i in r.connections:
			var d: Vector2i = nb - r.grid_pos
			var door_anchor: Vector2i
			if d == Vector2i.UP:
				door_anchor = Vector2i(c_tile.x, r.rect.position.y + 1)
			elif d == Vector2i.DOWN:
				door_anchor = Vector2i(c_tile.x, r.rect.end.y - 2)
			elif d == Vector2i.LEFT:
				door_anchor = Vector2i(r.rect.position.x + 1, c_tile.y)
			elif d == Vector2i.RIGHT:
				door_anchor = Vector2i(r.rect.end.x - 2, c_tile.y)
			else:
				continue
			for dx: int in range(-2, 3):
				for dy: int in range(-2, 3):
					used[door_anchor + Vector2i(dx, dy)] = true
	var type_counts: Dictionary = {}
	var queue: Array = forced.duplicate()
	for i: int in count + forced.size():
		var scene: PackedScene
		if not queue.is_empty():
			scene = queue.pop_front()
		else:
			scene = _pick_enemy(depth, type_counts)
		if scene == null:
			continue
		var spot: Vector2i = Vector2i(-99999, -99999)
		for attempt: int in 24:
			var t: Vector2i = Vector2i(
				rng.randi_range(inner.position.x + 1, inner.end.x - 2),
				rng.randi_range(inner.position.y + 1, inner.end.y - 2))
			if not used.has(t):
				spot = t
				break
		if spot.x == -99999:
			var free_tiles: Array[Vector2i] = []
			for y: int in range(inner.position.y + 1, inner.end.y - 1):
				for x: int in range(inner.position.x + 1, inner.end.x - 1):
					if not used.has(Vector2i(x, y)):
						free_tiles.append(Vector2i(x, y))
			if free_tiles.is_empty():
				continue
			spot = free_tiles[rng.randi() % free_tiles.size()]
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				used[spot + Vector2i(dx, dy)] = true
		planned.append({
			"scene": scene,
			"pos": Vector2(spot * TILE) + Vector2(TILE * 0.5, TILE),
			"is_guard": is_guard,
		})
	return planned


func _queue_room_enemies(cell: Vector2i, inner: Rect2i, used: Dictionary, count: int, depth: int, forced: Array = [], is_guard: bool = false) -> int:
	var r: DungeonLayout.Room = layout.get_room(cell)
	var planned: Array[Dictionary] = _plan_enemy_wave(inner, used, count, depth, forced, is_guard, r)
	if not planned.is_empty():
		_pending_encounters[cell] = planned
		_encounter_templates[cell] = planned.duplicate(true)
	return planned.size()


func _queue_room_wave_encounter(cell: Vector2i, inner: Rect2i, base_used: Dictionary, wave_specs: Array[Dictionary], depth: int) -> void:
	var r: DungeonLayout.Room = layout.get_room(cell)
	var waves: Array = []
	for spec: Dictionary in wave_specs:
		var w_entries: Array[Dictionary] = _plan_enemy_wave(inner, base_used, int(spec.get("count", 4)), depth, spec.get("forced", []) as Array, false, r)
		if not w_entries.is_empty():
			waves.append(w_entries)
	if waves.is_empty():
		return
	var first_wave: Array = waves.pop_front() as Array
	_pending_encounters[cell] = first_wave
	_encounter_templates[cell] = first_wave.duplicate(true)
	if not waves.is_empty():
		_pending_waves[cell] = waves
		_wave_templates[cell] = waves.duplicate(true)


## Kapı şeritlerini (oda merkezinden geçen 5 tile'lık artı) boş bırakır.
func _is_lane(t: Vector2i, center: Vector2i) -> bool:
	return absi(t.x - center.x) <= 2 or absi(t.y - center.y) <= 2


## Oda derinliğine göre ağırlıklı rastgele düşman seçer (oda başına üst sınırlara uyar)
func _pick_enemy(distance: int, type_counts: Dictionary) -> PackedScene:
	var pool: Array = []
	var total: float = 0.0
	for entry: Array in ENEMY_TABLE:
		if distance < entry[2] or type_counts.get(entry[0], 0) >= entry[3]:
			continue
		pool.append(entry)
		total += entry[1]
	if pool.is_empty():
		return null
	var roll: float = rng.randf() * total
	for entry: Array in pool:
		roll -= entry[1]
		if roll <= 0.0:
			type_counts[entry[0]] = type_counts.get(entry[0], 0) + 1
			return entry[0]
	var last: Array = pool[pool.size() - 1]
	type_counts[last[0]] = type_counts.get(last[0], 0) + 1
	return last[0]


## Güvenli tuzak yerleşimi: kapı şeritlerinden ve duvar/sütunlardan en az 2 karo açıkta (sıfır softlock!).
func _is_safe_trap_tile(t: Vector2i, inner: Rect2i, center: Vector2i, used: Dictionary, clearance: int = 2) -> bool:
	if not inner.grow(-1).has_point(t):
		return false
	if _is_lane(t, center):
		return false
	for dx: int in range(-clearance, clearance + 1):
		for dy: int in range(-clearance, clearance + 1):
			if used.has(t + Vector2i(dx, dy)):
				return false
	return true


func _try_spawn_traps(inner: Rect2i, center: Vector2i, used: Dictionary, count: int) -> void:
	if inner.size.x < 12 or inner.size.y < 8:
		return
	for i: int in count:
		for attempt: int in 20:
			var t: Vector2i = Vector2i(
				rng.randi_range(inner.position.x + 2, inner.end.x - 3),
				rng.randi_range(inner.position.y + 2, inner.end.y - 3))
			if not _is_safe_trap_tile(t, inner, center, used, 2):
				continue
			for dx: int in range(-1, 2):
				for dy: int in range(-1, 2):
					used[t + Vector2i(dx, dy)] = true
			var trap: FloorTrap = FloorTrap.new()
			trap.position = tile_to_world(t)
			content.add_child(trap)
			break


func _try_spawn_blade_trap(inner: Rect2i, center: Vector2i, used: Dictionary) -> void:
	var candidates: Array[Vector2i] = [
		center + Vector2i(-4, -3), center + Vector2i(4, -3),
		center + Vector2i(-4, 3), center + Vector2i(4, 3),
	]
	candidates.shuffle()
	for t: Vector2i in candidates:
		if not _is_safe_trap_tile(t, inner, center, used, 2):
			continue
		for dx: int in range(-2, 3):
			for dy: int in range(-2, 3):
				used[t + Vector2i(dx, dy)] = true
		var blade: RotatingBladeTrap = RotatingBladeTrap.new()
		blade.position = tile_to_world(t)
		content.add_child(blade)
		return


## Kütüphane odası: kuzey duvarı boyunca kırılmaz kitaplıklar + kenarlarda karanlık okuma masaları
func _populate_library_props(inner: Rect2i, center: Vector2i, used: Dictionary) -> void:
	var top_y: int = inner.position.y + 1
	var shelf_xs: Array[int] = []
	var x: int = inner.position.x + 2
	while x <= inner.end.x - 3:
		if absi(x - center.x) > 3:
			shelf_xs.append(x)
		x += 3
	for sx: int in shelf_xs:
		var t: Vector2i = Vector2i(sx, top_y)
		if used.has(t):
			continue
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				used[t + Vector2i(dx, dy)] = true
		var reg: Rect2 = DungeonProp.BOOKSHELF_REGIONS[rng.randi() % DungeonProp.BOOKSHELF_REGIONS.size()]
		var prop: DungeonProp = DungeonProp.new()
		prop.position = Vector2(t * TILE) + Vector2(TILE * 0.5, TILE)
		prop.configure(DungeonProp.OBJECTS2_TEX, reg, true, Vector2(minf(reg.size.x - 4.0, 32.0), 12.0), false,
			"Unreadable twisted script... You don't want to know what was done here.")
		content.add_child(prop)
	# Alt kenarlarda 2 kırılmaz araştırma masası (kapı şeritlerinden tamamen açıkta)
	for side: int in [-1, 1]:
		var tx: int = center.x + side * maxi(4, inner.size.x / 2 - 4)
		var ty: int = inner.end.y - 3
		var t: Vector2i = Vector2i(tx, ty)
		if not inner.has_point(t) or used.has(t) or _is_lane(t, center):
			continue
		for dx: int in range(-2, 3):
			for dy: int in range(-1, 2):
				used[t + Vector2i(dx, dy)] = true
		var reg: Rect2 = DungeonProp.TABLE_REGIONS[rng.randi() % DungeonProp.TABLE_REGIONS.size()]
		var prop: DungeonProp = DungeonProp.new()
		prop.position = Vector2(t * TILE) + Vector2(TILE * 0.5, TILE)
		prop.configure(DungeonProp.OBJECTS2_TEX, reg, true, Vector2(minf(reg.size.x - 4.0, 38.0), 14.0))
		content.add_child(prop)


func _tile_center(t: Vector2i) -> Vector2:
	return Vector2(t * TILE) + Vector2(TILE * 0.5, TILE * 0.5)


## Oda tipine göre zemine benzersiz detaylar (çağırma rünü, kuru kan/ichor, kırık taş yığını) yerleştirir
func _place_room_floor_decals(r: DungeonLayout.Room) -> void:
	var center: Vector2i = _room_center(r)
	var inner: Rect2i = r.rect.grow(-2)
	if inner.size.x < 4 or inner.size.y < 4:
		return
	var decal_idx: int = 0
	var count: int = 1
	match r.type:
		DungeonLayout.RoomType.ARENA, DungeonLayout.RoomType.ELITE:
			decal_idx = 0 if rng.randf() < 0.65 else 1   # Çağırma çemberi / kan gölü
			count = 2
		DungeonLayout.RoomType.HALL:
			decal_idx = 2   # Kırık taş molozu
			count = 2
		DungeonLayout.RoomType.STOREROOM:
			decal_idx = 2
			count = 1
		_:
			decal_idx = rng.randi() % 3
			count = 1
	for i: int in count:
		var d: Sprite2D = Sprite2D.new()
		d.texture = DECALS_TEX
		d.region_enabled = true
		var pick: int = decal_idx if i == 0 else (rng.randi() % 3)
		d.region_rect = Rect2(float(pick * 32), 0.0, 32.0, 32.0)
		d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		d.z_index = -2
		d.modulate = Color(1.0, 1.0, 1.0, 0.78 if pick == 0 else 0.88)
		if i == 0 and pick == 0:
			d.position = _tile_center(center)
		else:
			var tx: int = rng.randi_range(inner.position.x, inner.end.x - 1)
			var ty: int = rng.randi_range(inner.position.y, inner.end.y - 1)
			d.position = _tile_center(Vector2i(tx, ty))
		content.add_child(d)


## Oda üst köşelerine çarpışmasız örümcek ağları (web.png)
func _place_room_cobwebs(r: DungeonLayout.Room) -> void:
	if rng.randf() < 0.65:
		var w1: DungeonProp = DungeonProp.new()
		var reg1: Rect2 = DungeonProp.WEB_REGIONS[rng.randi() % DungeonProp.WEB_REGIONS.size()]
		w1.position = Vector2(r.rect.position.x * TILE + reg1.size.x * 0.45, r.rect.position.y * TILE + reg1.size.y * 0.8)
		w1.configure(DungeonProp.WEB_TEX, reg1, false, Vector2.ZERO, true)
		content.add_child(w1)
	if rng.randf() < 0.65:
		var w2: DungeonProp = DungeonProp.new()
		var reg2: Rect2 = DungeonProp.WEB_REGIONS[rng.randi() % DungeonProp.WEB_REGIONS.size()]
		w2.position = Vector2(r.rect.end.x * TILE - reg2.size.x * 0.45, r.rect.position.y * TILE + reg2.size.y * 0.8)
		w2.configure(DungeonProp.WEB_TEX, reg2, false, Vector2.ZERO, false)
		content.add_child(w2)


func _try_spawn_random(inner: Rect2i, center: Vector2i, used: Dictionary, kind: TestBlock.Kind, size: Vector2) -> void:
	for attempt: int in 12:
		var t: Vector2i = Vector2i(
			rng.randi_range(inner.position.x + 1, inner.end.x - 2),
			rng.randi_range(inner.position.y + 1, inner.end.y - 2))
		if _try_spawn_at(t, inner, used, kind, size, center):
			return


func _try_spawn_at(t: Vector2i, inner: Rect2i, used: Dictionary, kind: TestBlock.Kind, size: Vector2, center: Vector2i = Vector2i(-99999, -99999)) -> bool:
	if not inner.has_point(t) or used.has(t):
		return false
	if center.x != -99999 and _is_lane(t, center):
		return false
	# Komşu tile'ları da işaretle -> blokların arası en az 1 tile açık
	for dx: int in range(-1, 2):
		for dy: int in range(-1, 2):
			used[t + Vector2i(dx, dy)] = true
	_spawn_block(kind, Vector2(t * TILE) + Vector2(TILE * 0.5, TILE), size)
	return true


func _place_gates() -> void:
	for e: Array in layout.get_edges():
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		var ta: DungeonLayout.RoomType = layout.get_room(a).type
		var tb: DungeonLayout.RoomType = layout.get_room(b).type
		# Başlangıç ve boss girişleri açık kalsın
		if ta == DungeonLayout.RoomType.START or tb == DungeonLayout.RoomType.START:
			continue
		if ta == DungeonLayout.RoomType.BOSS or tb == DungeonLayout.RoomType.BOSS:
			continue
		if ta == DungeonLayout.RoomType.PORTAL or tb == DungeonLayout.RoomType.PORTAL:
			continue
		if ta == DungeonLayout.RoomType.MERCHANT or tb == DungeonLayout.RoomType.MERCHANT:
			continue
		var roll: float = rng.randf()
		var kind: int = -1
		if roll < barrier_gate_chance:
			kind = TestBlock.Kind.MAGIC_BARRIER
		elif roll < barrier_gate_chance + crate_gate_chance:
			kind = TestBlock.Kind.CRATE
		if kind == -1:
			continue
		var c: Rect2i = _corridor_rect(a, b)
		var horizontal: bool = a.y == b.y
		if horizontal:
			var mid_x: int = c.position.x + c.size.x / 2
			if kind == TestBlock.Kind.MAGIC_BARRIER:
				_spawn_block(TestBlock.Kind.MAGIC_BARRIER, Vector2(mid_x * TILE + TILE * 0.5, c.end.y * TILE), Vector2(16, 48))
			else:
				for y: int in range(c.position.y, c.end.y):
					_spawn_block(TestBlock.Kind.CRATE, Vector2(mid_x * TILE + TILE * 0.5, (y + 1) * TILE), Vector2(14, 14))
		else:
			var mid_y: int = c.position.y + c.size.y / 2
			if kind == TestBlock.Kind.MAGIC_BARRIER:
				_spawn_block(TestBlock.Kind.MAGIC_BARRIER, Vector2(c.position.x * TILE + c.size.x * TILE * 0.5, (mid_y + 1) * TILE), Vector2(48, 16))
			else:
				for x: int in range(c.position.x, c.end.x):
					_spawn_block(TestBlock.Kind.CRATE, Vector2(x * TILE + TILE * 0.5, (mid_y + 1) * TILE), Vector2(14, 14))


func _spawn_block(kind: TestBlock.Kind, pos: Vector2, size: Vector2, message: String = "") -> TestBlock:
	var block: TestBlock = TestBlock.new()
	var cs: CollisionShape2D = CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	block.add_child(cs)
	block.kind = kind
	block.size = size
	if message != "":
		block.message = message
	block.position = pos
	content.add_child(block)
	return block


func _add_rect_collision(body: CollisionObject2D, size: Vector2, offset: Vector2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = size
	cs.shape = shape
	cs.position = offset
	body.add_child(cs)


# ---------- TileSet (Assets/Tiles/walls_floor.png) ----------

func _build_tileset() -> TileSet:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = TILES_TEX
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, SRC_ID)
	var half: float = TILE * 0.5
	var square: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	var top_y: float = -half + bottom_wall_margin
	var bottom_rect: PackedVector2Array = PackedVector2Array([
		Vector2(-half, top_y), Vector2(half, top_y), Vector2(half, half), Vector2(-half, half)])

	var all: Array[Vector2i] = []
	all.append_array(T_FLOOR_SET)
	all.append_array(T_FLOOR_ALT_SET)
	all.append_array([
		T_WALL_TOP, T_WALL_FACE, T_WALL_RIM, T_WALL_BOTTOM,
		T_WALL_SIDE_L, T_WALL_SIDE_R,
		T_WALL_INNER_TL, T_WALL_INNER_TR, T_WALL_INNER_BL, T_WALL_INNER_BR,
		T_WALL_OUTER_BL, T_WALL_OUTER_BR, T_WALL_CAP_L, T_WALL_CAP_R,
	])
	for coords: Vector2i in all:
		if src.has_tile(coords):
			continue
		src.create_tile(coords)
		var td: TileData = src.get_tile_data(coords, 0)
		match coords:
			T_WALL_SIDE_L, T_WALL_SIDE_R, T_WALL_CAP_L, T_WALL_CAP_R:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
				td.y_sort_origin = side_wall_sort_offset
			T_WALL_INNER_BL, T_WALL_INNER_BR:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
				td.y_sort_origin = int(half)
			T_WALL_TOP, T_WALL_FACE:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
			T_WALL_BOTTOM, T_WALL_OUTER_BL, T_WALL_OUTER_BR:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, bottom_rect)
				# Y-sort noktası tile'ın alt kenarı: karakter duvara taşınca duvarın arkasında kalsın
				td.y_sort_origin = int(half)
	# Çarpışmalı taş kenar alternatifi (dışa dönen köşelerde duvar katmanında kullanılır)
	var alt_id: int = src.create_alternative_tile(T_WALL_RIM, RIM_SOLID_ALT)
	var rim_td: TileData = src.get_tile_data(T_WALL_RIM, alt_id)
	rim_td.add_collision_polygon(0)
	rim_td.set_collision_polygon_points(0, 0, square)
	rim_td.y_sort_origin = side_wall_sort_offset
	return ts
