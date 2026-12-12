@tool
extends RefCounted
## Room Forge batch/export: saves rooms as .tscn, renders PNG previews and runs room_plan.json.

const RFAssets := preload("res://addons/room_forge/rf_assets.gd")
const RFBuilder := preload("res://addons/room_forge/rf_builder.gd")
const RFPreview := preload("res://addons/room_forge/rf_preview.gd")

var assets
var builder


func _init() -> void:
	assets = RFAssets.new()
	builder = RFBuilder.new(assets)


func save_room(room: Node2D, scene_path: String) -> int:
	var ps := PackedScene.new()
	var err := ps.pack(room)
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(scene_path.get_base_dir()))
	return ResourceSaver.save(ps, scene_path)


## Re-loads the saved scene (proves the file is valid) and renders it to a PNG.
func export_preview(host: Node, scene_path: String, png_path: String, scale: int = 2) -> int:
	var ps := ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if ps == null:
		return ERR_FILE_CORRUPT
	var inst := ps.instantiate() as Node2D
	var vp := RFPreview.make_viewport(host, inst, scale)
	var err: int = await RFPreview.capture(vp, png_path)
	vp.free()
	return err


func door_set(plan: Dictionary, type_id: String, index: int) -> Array:
	var sets: Array = plan.get("door_sets", {}).get(type_id, [])
	if sets.is_empty():
		return []
	return sets[index % sets.size()]


## Generates every room described by the plan. Returns {rooms, skipped, errors}.
func run_plan(host: Node, plan_path: String, previews: bool = true, only_type: String = "") -> Dictionary:
	var plan := RFAssets.read_json(plan_path)
	var out_dir := String(plan.get("output_dir", "res://generated_rooms"))
	var scale := int(plan.get("preview_scale", 2))
	var result := {"rooms": [], "skipped": [], "errors": []}
	var type_ids: Array = plan.get("counts", {}).keys()
	for ti in range(type_ids.size()):
		var tid := String(type_ids[ti])
		var n := int(plan.counts[tid])
		if n <= 0 or (only_type != "" and only_type != tid):
			continue
		if not assets.room_types.types.has(tid):
			result.skipped.append("%s x%d (no template/asset support yet)" % [tid, n])
			continue
		for i in range(n):
			var seed_value := int(plan.get("base_seed", 1000)) + ti * 1000 + i
			var doors := door_set(plan, tid, i)
			var room_name := "%s_%02d" % [tid, i + 1]
			var dsets: Array = plan.get("door_sets", {}).get(tid, [])
			var variant_idx: int = i + (i / dsets.size() if dsets.size() > 0 else 0)
			var params := {"type": tid, "name": room_name, "seed": seed_value, "variant": variant_idx, "size": plan.get("size", [28, 20]),
				"density": plan.get("density", 2), "doors": doors, "theme": "auto"}
			var room: Node2D = builder.build(params)
			if room == null:
				result.errors.append("build failed: " + room_name)
				continue
			var scene_path := "%s/scenes/%s.tscn" % [out_dir, room_name]
			var err := save_room(room, scene_path)
			room.free()
			if err != OK:
				result.errors.append("save failed (%d): %s" % [err, scene_path])
				continue
			var entry := {"name": room_name, "type": tid, "seed": seed_value, "doors": doors, "scene": scene_path, "preview": "", "warnings": builder.warnings.duplicate()}
			if previews:
				var png_path := "%s/previews/%s.png" % [out_dir, room_name]
				var perr: int = await export_preview(host, scene_path, png_path, scale)
				if perr == OK:
					entry.preview = png_path
				else:
					result.errors.append("preview failed (%d): %s" % [perr, png_path])
			result.rooms.append(entry)
	var f := FileAccess.open(out_dir + "/index.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"plan": plan, "result": result}, "  "))
	return result
