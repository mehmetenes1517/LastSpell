@tool
extends VBoxContainer
## Room Forge dock: choose type / size / theme / door openings / density / seed, then generate an
## editable room scene, export a PNG preview or run the batch plan (data/room_plan.json).

const RFAssets := preload("res://addons/room_forge/rf_assets.gd")
const RFBatch := preload("res://addons/room_forge/rf_batch.gd")
const RFPreview := preload("res://addons/room_forge/rf_preview.gd")
const PLAN_PATH := "res://addons/room_forge/data/room_plan.json"

var _batch
var _type: OptionButton
var _theme: OptionButton
var _size: OptionButton
var _w: SpinBox
var _h: SpinBox
var _density: HSlider
var _density_label: Label
var _seed: SpinBox
var _random_seed: CheckBox
var _doors: Dictionary = {}
var _out_dir: LineEdit
var _status: Label
var _type_ids: Array = []
var _theme_ids: Array = []
var _last_scene := ""


func _ready() -> void:
	_batch = RFBatch.new()
	_build_ui()


func _row(label: String, ctrl: Control) -> void:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 90
	hb.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ctrl)
	add_child(hb)


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Room Forge — oda üretici"
	add_child(title)

	_type = OptionButton.new()
	_row("Oda türü", _type)
	_size = OptionButton.new()
	_row("Boyut", _size)
	var wh := HBoxContainer.new()
	_w = SpinBox.new()
	_w.min_value = 22
	_w.max_value = 64
	_h = SpinBox.new()
	_h.min_value = 16
	_h.max_value = 48
	wh.add_child(_w)
	wh.add_child(_h)
	_row("G × Y (karo)", wh)
	_theme = OptionButton.new()
	_row("Tema", _theme)

	var db := HBoxContainer.new()
	for s in ["N", "S", "E", "W"]:
		var cb := CheckBox.new()
		cb.text = s
		_doors[s] = cb
		db.add_child(cb)
	_row("Kapı açıklığı", db)

	_density = HSlider.new()
	_density.min_value = 0
	_density.max_value = 3
	_density.step = 1
	_density.value = 2
	_density_label = Label.new()
	_density.value_changed.connect(func(v: float) -> void: _density_label.text = str(int(v)))
	var dh := HBoxContainer.new()
	_density.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(_density)
	_density_label.text = "2"
	dh.add_child(_density_label)
	_row("Dekor yoğunluğu", dh)

	_seed = SpinBox.new()
	_seed.min_value = 0
	_seed.max_value = 999999
	_seed.value = 1
	_random_seed = CheckBox.new()
	_random_seed.text = "rastgele seed"
	var sh := HBoxContainer.new()
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(_seed)
	sh.add_child(_random_seed)
	_row("Seed", sh)

	_out_dir = LineEdit.new()
	_out_dir.text = "res://generated_rooms"
	_row("Çıktı klasörü", _out_dir)

	_add_button("Oda üret ve aç", _on_generate)
	_add_button("PNG önizleme dışa aktar", _on_export_png)
	_add_button("Planı çalıştır (room_plan.json)", _on_run_plan)
	_add_button("Veriyi yeniden yükle", _on_reload)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Hazır."
	add_child(_status)
	_fill_options()


func _add_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	add_child(b)


func _fill_options() -> void:
	var a: Dictionary = _batch.assets.room_types
	_type.clear()
	_type_ids = a.types.keys()
	for id in _type_ids:
		_type.add_item(String(a.types[id].get("label", id)))
	_size.clear()
	_size.add_item("Varsayılan %s" % str(a.defaults.size))
	_size.add_item("Özel")
	for k in a.size_presets.keys():
		_size.add_item("%s %s" % [k, str(a.size_presets[k])])
	_w.value = a.defaults.size[0]
	_h.value = a.defaults.size[1]
	_theme.clear()
	_theme.add_item("Otomatik (şablona göre)")
	_theme_ids = ["auto"]
	for id in a.themes.keys():
		_theme.add_item(String(a.themes[id].get("label", id)))
		_theme_ids.append(id)
	_size.item_selected.connect(_on_size_preset)


func _on_size_preset(idx: int) -> void:
	var a: Dictionary = _batch.assets.room_types
	if idx == 0:
		_w.value = a.defaults.size[0]
		_h.value = a.defaults.size[1]
	elif idx >= 2:
		var key: String = a.size_presets.keys()[idx - 2]
		_w.value = a.size_presets[key][0]
		_h.value = a.size_presets[key][1]


func _collect() -> Dictionary:
	var seed_value := randi() % 999999 if _random_seed.button_pressed else int(_seed.value)
	if _random_seed.button_pressed:
		_seed.value = seed_value
	var doors: Array = []
	for s in ["N", "S", "E", "W"]:
		if (_doors[s] as CheckBox).button_pressed:
			doors.append(s)
	var tid: String = _type_ids[_type.selected]
	return {"type": tid, "name": "%s_%d" % [tid, seed_value], "seed": seed_value, "size": [int(_w.value), int(_h.value)],
		"theme": _theme_ids[_theme.selected], "density": int(_density.value), "doors": doors}


func _set_status(t: String) -> void:
	_status.text = t
	print("[RoomForge] ", t)


func _on_reload() -> void:
	_batch.assets.reload()
	_batch.assets.get_tileset(true)
	_fill_options()
	_set_status("JSON verisi ve TileSet yeniden yüklendi.")


func _generate_scene() -> String:
	var params := _collect()
	var room: Node2D = _batch.builder.build(params)
	if room == null:
		_set_status("Oda üretilemedi (konsola bakın).")
		return ""
	var path := "%s/scenes/%s.tscn" % [_out_dir.text, params.name]
	var err: int = _batch.save_room(room, path)
	room.free()
	if err != OK:
		_set_status("Kaydedilemedi (%d): %s" % [err, path])
		return ""
	_last_scene = path
	return path


func _on_generate() -> void:
	var path := _generate_scene()
	if path == "":
		return
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.open_scene_from_path(path)
	_set_status("Üretildi: " + path)


func _on_export_png() -> void:
	if _last_scene == "":
		_last_scene = _generate_scene()
		if _last_scene == "":
			return
	var png := _last_scene.replace("/scenes/", "/previews/").replace(".tscn", ".png")
	var err: int = await _batch.export_preview(self, _last_scene, png, 2)
	_set_status(("PNG yazıldı: " + png) if err == OK else "PNG hatası (%d)" % err)


func _on_run_plan() -> void:
	_set_status("Plan çalışıyor…")
	var res: Dictionary = await _batch.run_plan(self, PLAN_PATH, true)
	EditorInterface.get_resource_filesystem().scan()
	_set_status("Plan bitti: %d oda, atlanan: %s, hata: %s" % [res.rooms.size(), res.skipped, res.errors])
