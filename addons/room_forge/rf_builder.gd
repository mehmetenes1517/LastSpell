@tool
extends RefCounted
## Room Forge builder: turns (template + parameters + seed) into an editable Node2D room.
## Output structure (draw order, bottom -> top):
##   Backdrop, Floor, FloorDetails, Walls, WallDetails (TileMapLayer)
##   TrapsHazards, WallProps, Objects (Node2D, y-sorted where relevant), Lights, Markers (Node2D)
## Visual layout only: no gameplay logic, enemies, door behaviour or room links.

const RFAssets := preload("res://addons/room_forge/rf_assets.gd")
const RFRoom := preload("res://addons/room_forge/rf_room.gd")
const T := 16
const WALL_Y := 2
const WALL_ROWS := 3
const TILE_LAYERS := ["Backdrop", "Floor", "FloorDetails", "Walls", "WallDetails"]
const NODE_LAYERS := ["TrapsHazards", "WallProps", "Objects", "Lights", "Markers"]

var assets
var _rng := RandomNumberGenerator.new()
var _density := 2
var _W := 28
var _H := 20
var _fx0 := 2
var _fx1 := 25
var _fy0 := 5
var _fy1 := 17
var _fw := 24
var _fh := 13
var _theme: Dictionary = {}
var _sid := 0
var _nodes: Dictionary = {}
var _foot: Array[Rect2] = []
var _clear: Array[Rect2] = []
var _count: Dictionary = {}
var _dais_rect := Rect2i()
var _doors: Array = []
var warnings: Array[String] = []


func _init(a = null) -> void:
	assets = a if a != null else RFAssets.new()


func build(p: Dictionary) -> Node2D:
	warnings.clear()
	_foot.clear()
	_clear.clear()
	_count.clear()
	_dais_rect = Rect2i()
	var types: Dictionary = assets.room_types
	var type_id := String(p.get("type", "combat"))
	if not types.get("types", {}).has(type_id):
		push_error("RoomForge: unknown room type '%s'" % type_id)
		return null
	var td: Dictionary = types.types[type_id].duplicate(true)
	if td.has("variants") and not (td.variants as Array).is_empty():
		var vs: Array = td.variants
		var vi: int = int(p.get("variant", _rng.randi())) % vs.size()
		var v: Dictionary = vs[vi]
		for k in v.keys():
			td[k] = v[k]
		if v.has("extra_core"):
			var c_arr: Array = td.get("core", []).duplicate()
			c_arr.append_array(v.extra_core)
			td["core"] = c_arr
		if v.has("extra_slots"):
			var s_arr: Array = td.get("slots", []).duplicate()
			s_arr.append_array(v.extra_slots)
			td["slots"] = s_arr
	var size: Array = p.get("size", td.get("size", types.defaults.size))
	var min_size: Array = types.get("min_size", [22, 16])
	_W = maxi(int(size[0]), int(min_size[0]))
	_H = maxi(int(size[1]), int(min_size[1]))
	_density = clampi(int(p.get("density", types.defaults.density)), 0, 3)
	_rng.seed = int(p.get("seed", 1))
	var theme_id := String(p.get("theme", "auto"))
	if theme_id == "auto" or not types.themes.has(theme_id):
		theme_id = String(td.get("theme", "light"))
	_theme = types.themes[theme_id]
	_fx0 = 2
	_fx1 = _W - 3
	_fy0 = WALL_Y + WALL_ROWS
	_fy1 = _H - 3
	_fw = _fx1 - _fx0 + 1
	_fh = _fy1 - _fy0 + 1
	_sid = assets.source_id("walls_floor")
	var doors: Array = p.get("doors", [])
	_doors = doors

	var root := Node2D.new()
	root.set_script(RFRoom)
	root.name = String(p.get("name", "Room_" + type_id))
	root.set_meta("room_forge", {
		"type": type_id, "label": td.get("label", type_id), "seed": int(p.get("seed", 1)),
		"size_tiles": [_W, _H], "tile_size": T, "theme": theme_id, "density": _density, "doors": doors,
	})
	var tileset: TileSet = assets.get_tileset()
	for ln in TILE_LAYERS:
		var tl := TileMapLayer.new()
		tl.name = ln
		tl.tile_set = tileset
		root.add_child(tl)
		_nodes[ln] = tl
	for ln in NODE_LAYERS:
		var n := Node2D.new()
		n.name = ln
		if ln == "TrapsHazards" or ln == "Objects":
			n.y_sort_enabled = true
		root.add_child(n)
		_nodes[ln] = n

	_paint_terrain(doors, theme_id, String(td.get("arch", "dark")))
	for r in td.get("keep_clear", []):
		_clear.append(_norm_rect(r))
	if td.has("dais"):
		_stamp_dais(td.dais)
	if td.has("pits"):
		_stamp_pits(td.pits)
	if td.has("pillars"):
		_stamp_pillars(td.pillars)
	_scatter_floor_variants(int(td.get("floor_variants", 0)), theme_id)
	_scatter_wall_cracks(int(td.get("wall_cracks", 0)))

	for e in td.get("wall", []):
		_place_element(e, false)
	for e in td.get("core", []):
		_place_element(e, false)
	for s in td.get("slots", []):
		_fill_slot(s)
	for dr in td.get("dressing", []):
		_dress(dr)

	_own(root, root)
	return root


# ---------------------------------------------------------------- terrain

func _cell(layer: String, x: int, y: int, c: Array, sid_override: int = -1) -> void:
	var s := _sid if sid_override < 0 else sid_override
	(_nodes[layer] as TileMapLayer).set_cell(Vector2i(x, y), s, Vector2i(int(c[0]), int(c[1])))


func _paint_terrain(doors: Array, theme_id: String, arch_style: String) -> void:
	var tr: Dictionary = assets.manifest.terrain
	var fr: Dictionary = tr.floor_rim
	var wl: Dictionary = tr.wall
	var floor_c: Array = _theme.floor
	for y in range(_H):
		for x in range(_W):
			_cell("Backdrop", x, y, tr.void)
	if theme_id == "dark" and tr.has("floor_rim_dark"):
		var fd: Dictionary = tr.floor_rim_dark
		for y in range(_fy0, _fy1 + 1):
			for x in range(_fx0, _fx1 + 1):
				var c: Array = floor_c
				if y == _fy1:
					c = fd.sw if x == _fx0 else (fd.se if x == _fx1 else fd.s)
				elif x == _fx0:
					c = fd.w
				elif x == _fx1:
					c = fd.e
				_cell("Floor", x, y, c)
	else:
		for y in range(_fy0, _fy1 + 1):
			for x in range(_fx0, _fx1 + 1):
				var c: Array = floor_c
				if y == _fy1:
					c = fr.sw if x == _fx0 else (fr.se if x == _fx1 else fr.s)
				elif x == _fx0:
					c = fr.w
				elif x == _fx1:
					c = fr.e
				_cell("Floor", x, y, c)
		for x in range(_fx0, _fx1 + 1):
			var li := 0 if x == _fx0 else (2 if x == _fx1 else 1)
			_cell("Floor", x, _fy1 + 1, fr.ledge[li])
	for x in range(_fx0, _fx1 + 1):
		var col: Array = wl.left if x == _fx0 else (wl.right if x == _fx1 else wl.mid)
		for i in range(WALL_ROWS):
			_cell("Walls", x, WALL_Y + i, [col[0], int(col[1]) + i])
	for side in doors:
		_door_opening(String(side), tr, floor_c, theme_id, arch_style)


func _door_opening(side: String, tr: Dictionary, floor_c: Array, theme_id: String, arch_style: String) -> void:
	var marker := Marker2D.new()
	marker.name = "Door_" + side
	marker.set_meta("side", side)
	var fr: Dictionary = tr.floor_rim
	match side:
		"N":
			var x0 := _fx0 + _fw / 2 - 1
			var arch_map: Dictionary = tr.arch
			var a: Array = arch_map.get(arch_style, arch_map.dark)
			for dy in range(2):
				for dx in range(2):
					_cell("WallDetails", x0 + dx, WALL_Y + 1 + dy, [int(a[0]) + dx, int(a[1]) + dy])
			marker.position = Vector2((x0 + 1) * T, _fy0 * T)
			_clear.append(Rect2((x0 - 1) * T, _fy0 * T, 4 * T, 3.0 * T))
		"S":
			var x0 := _fx0 + _fw / 2 - 1
			for gx in range(x0, x0 + 2):
				for y in range(_fy1, _H):
					_cell("Floor", gx, y, floor_c)
			if theme_id != "dark":
				_cell("Floor", x0 - 1, _fy1 + 1, fr.ledge[2])
				_cell("Floor", x0 + 2, _fy1 + 1, fr.ledge[0])
			marker.position = Vector2((x0 + 1) * T, (_fy1 + 1) * T)
			_clear.append(Rect2((x0 - 1) * T, (_fy1 - 2.0) * T, 4 * T, 3.0 * T))
		"E":
			var y0 := _fy0 + _fh / 2 - 1
			for gy in range(y0, y0 + 2):
				for x in range(_fx1, _W):
					_cell("Floor", x, gy, floor_c)
			if theme_id != "dark":
				if tr.has("side_door"):
					var sd_e: Array = tr.side_door.e
					_cell("FloorDetails", _fx1, y0, sd_e[0])
					_cell("FloorDetails", _fx1, y0 + 1, sd_e[1])
				for x in range(_fx1 + 1, _W):
					_cell("Floor", x, y0 - 1, tr.dais.n)
					_cell("Floor", x, y0 + 2, fr.s)
					_cell("Floor", x, y0 + 3, fr.ledge[1])
			marker.position = Vector2((_fx1 + 1) * T, (y0 + 1) * T)
			_clear.append(Rect2((_fx1 - 2.5) * T, (y0 - 0.5) * T, 3.5 * T, 3.0 * T))
		"W":
			var y0 := _fy0 + _fh / 2 - 1
			for gy in range(y0, y0 + 2):
				for x in range(0, _fx0 + 1):
					_cell("Floor", x, gy, floor_c)
			if theme_id != "dark":
				if tr.has("side_door"):
					var sd_w: Array = tr.side_door.w
					_cell("FloorDetails", _fx0, y0, sd_w[0])
					_cell("FloorDetails", _fx0, y0 + 1, sd_w[1])
				for x in range(0, _fx0):
					_cell("Floor", x, y0 - 1, tr.dais.n)
					_cell("Floor", x, y0 + 2, fr.s)
					_cell("Floor", x, y0 + 3, fr.ledge[1])
			marker.position = Vector2(_fx0 * T, (y0 + 1) * T)
			_clear.append(Rect2(_fx0 * T, (y0 - 0.5) * T, 3.5 * T, 3.0 * T))
		_:
			marker.free()
			return
	_nodes["Markers"].add_child(marker)


func _stamp_9slice(layer: String, x0: int, y0: int, w: int, h: int, pal: Dictionary) -> void:
	for dy in range(h):
		for dx in range(w):
			var top := dy == 0
			var bot := dy == h - 1
			var key := ("nw" if dx == 0 else ("ne" if dx == w - 1 else "n")) if top else (("sw" if dx == 0 else ("se" if dx == w - 1 else "s")) if bot else ("w" if dx == 0 else ("e" if dx == w - 1 else "c")))
			_cell(layer, x0 + dx, y0 + dy, pal[key])


func _stamp_dais(d: Dictionary) -> void:
	var tr: Dictionary = assets.manifest.terrain.dais
	var w := int(d.size[0])
	var h := int(d.size[1])
	var x0 := clampi(roundi(_fx0 + float(d.at[0]) * _fw - w / 2.0), _fx0 + 1, _fx1 - w)
	var y0 := clampi(roundi(_fy0 + float(d.at[1]) * _fh - h / 2.0), _fy0, _fy1 - h - 1)
	_stamp_9slice("FloorDetails", x0, y0, w, h, tr)
	for dx in range(w):
		var li := 0 if dx == 0 else (2 if dx == w - 1 else 1)
		_cell("FloorDetails", x0 + dx, y0 + h, tr.ledge[li])
	if bool(d.get("stairs", true)) and w >= 3 and assets.manifest.terrain.has("stairs"):
		var st: Dictionary = assets.manifest.terrain.stairs
		if w >= 4 and (w % 2 == 0 or bool(d.get("stairs_wide", false))):
			var sx0 := x0 + w / 2 - 1
			for i in range(2):
				_cell("FloorDetails", sx0 + i, y0 + h - 1, st.double.top[i])
				_cell("FloorDetails", sx0 + i, y0 + h, st.double.bot[i])
		else:
			var sx := x0 + w / 2
			_cell("FloorDetails", sx, y0 + h - 1, st.single.top)
			_cell("FloorDetails", sx, y0 + h, st.single.bot)
	_dais_rect = Rect2i(x0, y0, w, h + 1)


func _stamp_pits(pits: Array) -> void:
	if not assets.manifest.terrain.has("pit"):
		return
	var pit_pal: Dictionary = assets.manifest.terrain.pit
	for p in pits:
		if int(p.get("min_density", 0)) > _density:
			continue
		var w := maxi(int(p.size[0]), 2)
		var h := maxi(int(p.size[1]), 2)
		var x0 := clampi(roundi(_fx0 + float(p.at[0]) * _fw - w / 2.0), _fx0 + 1, _fx1 - w)
		var y0 := clampi(roundi(_fy0 + float(p.at[1]) * _fh - h / 2.0), _fy0 + 1, _fy1 - h)
		var rect := Rect2(x0 * T, y0 * T, w * T, h * T)
		if _blocked(rect):
			continue
		if _dais_rect.size != Vector2i.ZERO and Rect2(_dais_rect.position * T, _dais_rect.size * T).grow(6).intersects(rect):
			continue
		_stamp_9slice("FloorDetails", x0, y0, w, h, pit_pal)
		_foot.append(rect)


func _stamp_pillars(pillars: Array) -> void:
	var tr: Dictionary = assets.manifest.terrain.dais
	for pl in pillars:
		if int(pl.get("min_density", 0)) > _density:
			continue
		var w := maxi(int(pl.get("size", [2, 2])[0]), 2)
		var h := maxi(int(pl.get("size", [2, 2])[1]), 2)
		var x0 := clampi(roundi(_fx0 + float(pl.at[0]) * _fw - w / 2.0), _fx0 + 1, _fx1 - w)
		var y0 := clampi(roundi(_fy0 + float(pl.at[1]) * _fh - h / 2.0), _fy0 + 1, _fy1 - h - 1)
		var rect := Rect2(x0 * T, y0 * T, w * T, (h + 1) * T)
		if _blocked(rect):
			continue
		if _dais_rect.size != Vector2i.ZERO and Rect2(_dais_rect.position * T, _dais_rect.size * T).grow(4).intersects(rect):
			continue
		_stamp_9slice("FloorDetails", x0, y0, w, h, tr)
		for dx in range(w):
			var li := 0 if dx == 0 else (2 if dx == w - 1 else 1)
			_cell("FloorDetails", x0 + dx, y0 + h, tr.ledge[li])
		_foot.append(rect)
		var top_id := String(pl.get("top_obj", ""))
		if top_id != "":
			var d: Dictionary = assets.object_def(top_id)
			if not d.is_empty():
				var layer := String(d.get("layer", "Objects"))
				var pos := Vector2(roundi((x0 + w / 2.0) * T), roundi((y0 + h * 0.72) * T))
				_add_sprite(top_id, pos, layer, false)


func _scatter_floor_variants(base_count: int, theme_id: String) -> void:
	var variants: Array = _theme.get("variants", [])
	if variants.is_empty() or base_count <= 0 or _density == 0:
		return
	var n := roundi(base_count * _density / 2.0)
	for i in range(n):
		var x := _rng.randi_range(_fx0 + 1, _fx1 - 1)
		var y := _rng.randi_range(_fy0, _fy1 - 1)
		if _dais_rect.has_point(Vector2i(x, y)):
			continue
		var p := Vector2(x * T + 8, y * T + 8)
		var occupied := false
		for r in _foot:
			if r.has_point(p):
				occupied = true
				break
		if occupied:
			continue
		_cell("FloorDetails", x, y, variants[_rng.randi() % variants.size()])


func _scatter_wall_cracks(base_count: int) -> void:
	if base_count <= 0 or _density == 0:
		return
	var csid: int = assets.source_id("cracks_walls")
	if csid < 0:
		return
	var n := roundi(base_count * _density / 2.0)
	var n_door_x := _fx0 + _fw / 2 - 1
	var pools := [
		[[4, 6], [5, 6], [6, 6]],  # WALL_Y + 0 (cap)
		[[0, 0], [2, 0]],          # WALL_Y + 1 (mid bricks)
		[[4, 0], [5, 0], [6, 0]],  # WALL_Y + 2 (base bricks)
	]
	for i in range(n):
		var x := _rng.randi_range(_fx0 + 2, _fx1 - 2)
		if "N" in _doors and x >= n_door_x - 1 and x <= n_door_x + 2:
			continue
		var row_off := _rng.randi_range(0, WALL_ROWS - 1)
		var pool: Array = pools[row_off]
		_cell("WallDetails", x, WALL_Y + row_off, pool[_rng.randi() % pool.size()], csid)


# ---------------------------------------------------------------- objects

func _floor_px(nx: float, ny: float) -> Vector2:
	return Vector2(roundi(_fx0 * T + nx * _fw * T), roundi(_fy0 * T + ny * _fh * T))


func _norm_rect(r: Array) -> Rect2:
	var a := _floor_px(float(r[0]), float(r[1]))
	return Rect2(a, Vector2(float(r[2]) * _fw * T, float(r[3]) * _fh * T))


func _footprint(d: Dictionary, size: Vector2, pos: Vector2) -> Rect2:
	if String(d.get("layer", "Objects")) in ["Lights", "WallProps"]:
		return Rect2()
	var fh := minf(size.y, 14.0)
	return Rect2(pos.x - size.x / 2.0, pos.y - fh, size.x, fh)


func _blocked(fp: Rect2) -> bool:
	if fp.size == Vector2.ZERO:
		return false
	var g := fp.grow(2)
	for r in _clear:
		if r.intersects(g):
			return true
	for r in _foot:
		if r.intersects(g):
			return true
	return false


func _positions_for(e: Dictionary, d: Dictionary, size: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var anchor := String(d.get("anchor", "bottom"))
	if e.has("xs"):
		for nx in e.xs:
			if "N" in _doors and String(e.get("on", "wall")) == "wall" and absf(float(nx) - 0.5) < 0.09:
				continue
			var x := _fx0 * T + float(nx) * _fw * T
			var y := float(_fy0 * T)
			if String(e.get("on", "wall")) == "wall":
				match anchor:
					"center":
						y = WALL_Y * T + WALL_ROWS * T / 2.0
					"topleft", "topright":
						y = (WALL_Y + WALL_ROWS - 1) * T
					_:
						y = (WALL_Y + WALL_ROWS) * T
			if bool(e.get("flip", false)) and anchor == "topleft":
				x -= size.x
			out.append(Vector2(roundi(x), roundi(y)))
	elif e.has("at"):
		out.append(_floor_px(float(e.at[0]), float(e.at[1])))
	return out


## Places one template element. Returns true when every requested sprite was placed.
func _place_element(e: Dictionary, reject: bool) -> bool:
	if int(e.get("min_density", 0)) > _density:
		return true
	var id := ""
	if e.has("objs"):
		id = String(e.objs[_rng.randi() % e.objs.size()])
	else:
		id = String(e.get("obj", ""))
	var d: Dictionary = assets.object_def(id)
	if d.is_empty():
		warnings.append("unknown object '%s'" % id)
		return false
	var size: Vector2 = assets.object_size(id)
	var ok := true
	for pos in _positions_for(e, d, size):
		var fp := _footprint(d, size, pos)
		if reject and _blocked(fp):
			ok = false
			continue
		var layer := String(e.get("layer", d.get("layer", "Objects")))
		_add_sprite(id, pos, layer, bool(e.get("flip", false)))
		if fp.size != Vector2.ZERO:
			_foot.append(fp)
	return ok


func _add_sprite(id: String, pos: Vector2, layer: String, flip: bool) -> void:
	var n: Node2D = assets.make_sprite(id)
	if n == null:
		return
	_count[id] = int(_count.get(id, 0)) + 1
	n.name = "%s_%d" % [id, _count[id]]
	n.position = pos
	if flip:
		n.set("flip_h", true)
	_nodes[layer].add_child(n)


func _fill_slot(s: Dictionary) -> void:
	if int(s.get("min_density", 0)) > _density:
		return
	var cands: Array = s.cands.duplicate()
	for i in range(cands.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	var need := int(s.get("pick", 1))
	var got := 0
	for c in cands:
		if got >= need:
			break
		if _place_element(c, true):
			got += 1
	if got < need:
		warnings.append("slot '%s' could not be filled" % String(s.get("name", "?")))


func _dress(dr: Dictionary) -> void:
	if int(dr.get("min_density", 0)) > _density:
		return
	var cnt: Array = dr.get("count", [1, 1])
	var n := roundi(_rng.randi_range(int(cnt[0]), int(cnt[1])) * _density / 2.0)
	var rg: Array = dr.region
	for i in range(n):
		for attempt in range(24):
			var id := String(dr.objs[_rng.randi() % dr.objs.size()])
			var d: Dictionary = assets.object_def(id)
			if d.is_empty():
				break
			var size: Vector2 = assets.object_size(id)
			var pos := _floor_px(float(rg[0]) + _rng.randf() * float(rg[2]), float(rg[1]) + _rng.randf() * float(rg[3]))
			var fp := _footprint(d, size, pos)
			if fp.size == Vector2.ZERO:
				fp = Rect2(pos.x - size.x / 2.0, pos.y - minf(size.y, 12.0), size.x, minf(size.y, 12.0))
			if _blocked(fp):
				continue
			if _dais_rect.size != Vector2i.ZERO and Rect2(_dais_rect.position * T, _dais_rect.size * T).grow(6).intersects(fp):
				continue
			_add_sprite(id, pos, String(d.get("layer", "Objects")), _rng.randf() < 0.5)
			_foot.append(fp)
			break


func _own(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_own(c, owner_node)
