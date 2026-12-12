@tool
extends RefCounted
## Room Forge asset layer: loads the compiled manifest, builds the shared TileSet and the
## SpriteFrames resources (animations) and creates sprite nodes for manifest objects.
## Godot 4.x TileMapLayer API only (no legacy TileMap).

const MANIFEST_PATH := "res://addons/room_forge/data/asset_manifest.json"
const TYPES_PATH := "res://addons/room_forge/data/room_types.json"
const GEN_DIR := "res://addons/room_forge/generated/"
const TILESET_PATH := GEN_DIR + "room_forge_tileset.tres"
const FRAMES_DIR := GEN_DIR + "frames/"
const T := 16

var manifest: Dictionary = {}
var room_types: Dictionary = {}
var tileset: TileSet
var source_ids: Dictionary = {}


func _init() -> void:
	reload()


func reload() -> void:
	manifest = read_json(MANIFEST_PATH)
	room_types = read_json(TYPES_PATH)


static func read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("RoomForge: cannot open " + path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("RoomForge: invalid JSON in " + path)
	return {}


func object_ids() -> Array:
	return manifest.get("objects", {}).keys()


func get_tileset(rebuild: bool = false) -> TileSet:
	if tileset != null and not rebuild:
		return tileset
	var keys: Array = manifest.get("tileset_atlases", [])
	if not rebuild and ResourceLoader.exists(TILESET_PATH):
		tileset = ResourceLoader.load(TILESET_PATH, "", ResourceLoader.CACHE_MODE_REUSE) as TileSet
	if tileset == null:
		tileset = _build_tileset(keys)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GEN_DIR))
		var err := ResourceSaver.save(tileset, TILESET_PATH)
		if err != OK:
			push_error("RoomForge: cannot save tileset (%d)" % err)
		else:
			tileset = ResourceLoader.load(TILESET_PATH, "", ResourceLoader.CACHE_MODE_REPLACE) as TileSet
	for i in keys.size():
		source_ids[keys[i]] = i
	return tileset


func _build_tileset(keys: Array) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	for i in keys.size():
		var tex := load(manifest.atlases[keys[i]]) as Texture2D
		if tex == null:
			push_error("RoomForge: cannot load atlas " + String(keys[i]))
			continue
		var img := tex.get_image()
		var src := TileSetAtlasSource.new()
		src.texture = tex
		src.texture_region_size = Vector2i(T, T)
		for cy in range(img.get_height() / T):
			for cx in range(img.get_width() / T):
				if _cell_has_pixels(img, cx, cy):
					src.create_tile(Vector2i(cx, cy))
		ts.add_source(src, i)
	return ts


static func _cell_has_pixels(img: Image, cx: int, cy: int) -> bool:
	for y in range(T):
		for x in range(T):
			if img.get_pixel(cx * T + x, cy * T + y).a > 0.03:
				return true
	return false


func source_id(atlas_key: String) -> int:
	get_tileset()
	return int(source_ids.get(atlas_key, -1))


func has_tile(atlas_key: String, coords: Vector2i) -> bool:
	var ts := get_tileset()
	var sid := source_id(atlas_key)
	if sid < 0:
		return false
	var src := ts.get_source(sid) as TileSetAtlasSource
	return src != null and src.has_tile(coords)


func object_def(id: String) -> Dictionary:
	return manifest.get("objects", {}).get(id, {})


func object_size(id: String) -> Vector2:
	var d := object_def(id)
	if d.is_empty():
		return Vector2.ZERO
	return Vector2(d.rect[2], d.rect[3])


static func anchor_offset(anchor: String, size: Vector2) -> Vector2:
	match anchor:
		"center":
			return Vector2(-floorf(size.x / 2.0), -floorf(size.y / 2.0))
		"topleft":
			return Vector2.ZERO
		"topright":
			return Vector2(-size.x, 0)
		_:  # bottom (bottom-centre)
			return Vector2(-floorf(size.x / 2.0), -size.y)


func get_frames(id: String, rebuild: bool = false) -> SpriteFrames:
	var path := FRAMES_DIR + id + ".tres"
	if not rebuild and ResourceLoader.exists(path):
		return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) as SpriteFrames
	var d := object_def(id)
	var a: Dictionary = d.anim
	var r: Array = d.rect
	var base_ms := float(manifest.get("base_ms", 150))
	var atlas := load(d.atlas) as Texture2D
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim_name in a.anims.keys():
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, 1000.0 / base_ms)
		sf.set_animation_loop(anim_name, anim_name == "loop")
		for entry in a.anims[anim_name]:
			var idx: int = int(entry[0])
			var ms: float = float(entry[1])
			var tex := AtlasTexture.new()
			tex.atlas = atlas
			tex.region = Rect2(r[0] + idx * a.step[0], r[1] + idx * a.step[1], r[2], r[3])
			tex.filter_clip = true
			sf.add_frame(anim_name, tex, ms / base_ms)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAMES_DIR))
	var err := ResourceSaver.save(sf, path)
	if err != OK:
		push_error("RoomForge: cannot save frames for %s (%d)" % [id, err])
		return sf
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as SpriteFrames


## Creates the node for a manifest object (AnimatedSprite2D when animated, otherwise a region Sprite2D).
func make_sprite(id: String) -> Node2D:
	var d := object_def(id)
	if d.is_empty():
		push_error("RoomForge: unknown object id '%s'" % id)
		return null
	var r: Array = d.rect
	var off := anchor_offset(d.get("anchor", "bottom"), Vector2(r[2], r[3]))
	var node: Node2D
	if d.has("anim"):
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = get_frames(id)
		spr.animation = d.anim.default
		spr.centered = false
		spr.offset = off
		spr.autoplay = d.anim.default
		spr.play(d.anim.default)
		node = spr
	else:
		var s := Sprite2D.new()
		s.texture = load(d.atlas) as Texture2D
		s.region_enabled = true
		s.region_rect = Rect2(r[0], r[1], r[2], r[3])
		s.centered = false
		s.offset = off
		node = s
	node.name = id
	node.set_meta("rf_object", id)
	return node
