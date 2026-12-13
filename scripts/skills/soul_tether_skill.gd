class_name SoulTetherSkill
extends SkillBase
## Yaşlı Büyücü Birincil Hollow Yeteneği (LMB): RUH BAĞI (Multi-Link Domino Soul Chain)
## - Sandık/vazo ve büyülü engelleri anında kırar/çözer.
## - Düşmanları art arda zincirler (1 -> 2 -> 3 -> ... -> 32!).
## - Overn zincirdeki HERHANGİ bir düşmana vurduğunda hasar tüm zincir boyunca domino etkisiyle
##   patlayarak ilerler (pop-pop-pop-POP!), "xN CHAIN" sayacını büyütür ve son halkada slow-mo patlatır!

const SFX_MAIN_SPELL: Array[AudioStream] = [
	preload("res://Assets/SFX/Spell/MainSpell/Firebuff 1.wav"),
	preload("res://Assets/SFX/Spell/MainSpell/Firebuff 2.wav"),
]
const SFX_SPELL_IMPACT: Array[AudioStream] = [
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 1.wav"),
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 2.wav"),
	preload("res://Assets/SFX/Spell/Impact/Spell Impact 3.wav"),
]
const SFX_CHAIN: AudioStream = preload("res://Assets/Animations/SUP_Idle_Lament.wav")
const SFX_POP: AudioStream = preload("res://Assets/Animations/SUP_Hit_HollowThud.wav")
const SFX_FINALE: AudioStream = preload("res://Assets/Animations/SUP_Dissolve_IntoMist.wav")

@export var cast_range: float = 220.0
@export var cursor_snap_radius: float = 48.0
@export var max_tether_distance: float = 440.0
@export var max_chain_links: int = 32
@export var single_mark_duration: float = 7.0
@export var pair_duration: float = 10.0
@export var mark_bonus_damage: int = 1
@export var mark_darkness_drain: float = 16.0
@export var tether_kill_darkness_drain: float = 14.0
@export var stamina_cost: float = 2.4

var anchors: Array[Node2D] = []
## Geriye dönük uyumluluk (HUD / dış erişimler için ilk 2 halka)
var anchor_a: Node2D = null
var anchor_b: Node2D = null
var shatter_enabled: bool = false
## Bond Tree "Echoing Sever": finale +2 damage and a second, wider shockwave
var echo_sever_enabled: bool = false
const ECHO_SEVER_RADIUS: float = 84.0
const ECHO_SEVER_DAMAGE: int = 2
var razor_chain_enabled: bool = false
var razor_damage: int = 1
var _tether_timer: float = 0.0
var _cascading: bool = false
var _hint_cooldown: float = 0.0
var _razor_cd: Dictionary = {}   ## enemy instance_id -> remaining seconds

var _overlay: _TetherOverlay = null
var _pulse_flash: float = 0.0
var _lash_from: Vector2 = Vector2.ZERO
var _lash_to: Vector2 = Vector2.ZERO
var _lash_age: float = 99.0
var _lash_extend_time: float = 0.06
var _lash_hold_time: float = 0.10
var _lash_fade_time: float = 0.30
var _break_segments: Array[Dictionary] = []   ## { "from": Vector2, "to": Vector2, "alpha": float }
var _cascade_flashes: Array[Dictionary] = []  ## { "from": Vector2, "to": Vector2, "alpha": float }
var _shatter_pos: Vector2 = Vector2.ZERO
var _shatter_alpha: float = 0.0
var _shatter_radius: float = 56.0


func _on_setup() -> void:
	cooldown = 0.14
	_ensure_overlay()


func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	if owner_player == null:
		return
	var world: Node = owner_player.get_world_container()
	if world == null:
		return
	_overlay = _TetherOverlay.new()
	_overlay.skill = self
	_overlay.z_index = 20
	world.add_child.call_deferred(_overlay)


func _on_tick(delta: float) -> void:
	_pulse_flash = maxf(_pulse_flash - delta * 2.8, 0.0)
	_lash_age += delta
	_hint_cooldown = maxf(_hint_cooldown - delta, 0.0)
	_shatter_alpha = maxf(_shatter_alpha - delta * 3.4, 0.0)
	_decay_segment_fx(_break_segments, delta * 2.6)
	_decay_segment_fx(_cascade_flashes, delta * 4.5)
	if not anchors.is_empty() and not _cascading:
		_tether_timer -= delta
		if _tether_timer <= 0.0:
			_trigger_break_and_clear()
	_validate_anchors()
	if razor_chain_enabled and anchors.size() >= 2:
		_process_razor_chain(delta)
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_redraw()


## Keskin Zincir yükseltmesi: aktif Ruh Bağı çizgisinden geçen düşmanları biçip hasar verir!
func _process_razor_chain(delta: float) -> void:
	for k: int in _razor_cd.keys():
		var left: float = float(_razor_cd[k]) - delta
		if left <= 0.0:
			_razor_cd.erase(k)
		else:
			_razor_cd[k] = left
	if owner_player == null:
		return
	var world: Node = owner_player.get_world_container()
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		if anchors.has(enemy):
			continue
		var eid: int = enemy.get_instance_id()
		if _razor_cd.has(eid):
			continue
		var ep: Vector2 = _anchor_pos(enemy)
		for i: int in anchors.size() - 1:
			var a: Node2D = anchors[i]
			var b: Node2D = anchors[i + 1]
			if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
				continue
			var pa: Vector2 = _anchor_pos(a)
			var pb: Vector2 = _anchor_pos(b)
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(ep, pa, pb)
			if ep.distance_to(closest) <= 11.5:
				_razor_cd[eid] = 0.42
				if enemy.has_method("take_mirrored_damage"):
					enemy.take_mirrored_damage(razor_damage, closest)
				HitSparks.spawn(world, ep, Color(1.0, 0.96, 0.65), 5)
				Sfx.play_at(owner_player, ep, SFX_POP, -9.0, 0.05, 1.85)
				_pulse_flash = maxf(_pulse_flash, 0.45)
				break


func _decay_segment_fx(list: Array[Dictionary], amount: float) -> void:
	var i: int = list.size() - 1
	while i >= 0:
		var a: float = float(list[i].get("alpha", 0.0)) - amount
		if a <= 0.0:
			list.remove_at(i)
		else:
			list[i]["alpha"] = a
		i -= 1


func get_chain_count() -> int:
	return anchors.size()


func _sync_compat_anchors() -> void:
	anchor_a = anchors[0] if anchors.size() >= 1 else null
	anchor_b = anchors[1] if anchors.size() >= 2 else null


func can_activate() -> bool:
	if not super.can_activate():
		return false
	if owner_player.has_enemies_nearby() and owner_player.get_stamina() < stamina_cost:
		return false
	return true


func _execute() -> bool:
	if not owner_player.spend_stamina(stamina_cost):
		return false
	_ensure_overlay()
	var aim: Vector2 = owner_player.get_aim_dir()
	var mouse_pos: Vector2 = owner_player.get_global_mouse_position()
	owner_player.face_aim_dir(aim)
	owner_player.play_cast_animation()
	var origin: Vector2 = owner_player.global_position + Vector2(0, -10) + aim * 6.0
	Sfx.play_random_at(owner_player, origin, SFX_MAIN_SPELL, -5.0, 0.06, 1.0, "wizard_main_spell")
	var cam: GameCamera = GameCamera.get_current(owner_player)

	# 1) Önce fare imlecinin yakınındaki / 360° nişan konisindeki HENÜZ ZİNCİRLENMEMİŞ düşmanı bul
	var enemy_target: Node2D = _find_enemy_by_cursor(origin, aim, mouse_pos)
	if enemy_target != null:
		var lash_start: Vector2 = _anchor_pos(anchors[anchors.size() - 1]) if not anchors.is_empty() and is_instance_valid(anchors[anchors.size() - 1]) else origin
		_trigger_lash_visual(origin, _anchor_pos(enemy_target))
		_bind_target(enemy_target)
		if anchors.size() >= 2:
			_cascade_flashes.append({ "from": lash_start, "to": _anchor_pos(enemy_target), "alpha": 0.9 })
		var tag_txt: String = "CHAIN x%d" % anchors.size() if anchors.size() >= 2 else "LINKED"
		DamageNumber.spawn(owner_player.get_world_container(), _anchor_pos(enemy_target) + Vector2(0, -10), tag_txt, Color(0.58, 0.98, 1.0), 8)
		Sfx.play_random_at(owner_player, _anchor_pos(enemy_target), SFX_SPELL_IMPACT, -4.5, 0.05, clampf(1.0 + float(anchors.size() - 1) * 0.04, 1.0, 1.4), "spell_impact")
		Sfx.play_at(owner_player, _anchor_pos(enemy_target), SFX_CHAIN, -10.5, 0.03, clampf(1.25 + float(anchors.size()) * 0.05, 1.2, 2.2))
		if cam != null:
			cam.kick(-aim, 55.0)
		return true

	# 1b) Oyuncu zaten zincirli bir düşmana tekrar tıklıyorsa -> Büyücü değil Overn vurur ipucu!
	var already_linked: Node2D = _find_already_linked_under_cursor(origin, mouse_pos)
	if already_linked != null:
		_trigger_lash_visual(origin, _anchor_pos(already_linked))
		_pulse_flash = 0.85
		Sfx.play_random_at(owner_player, _anchor_pos(already_linked), SFX_SPELL_IMPACT, -6.5, 0.05, 1.15, "spell_impact")
		if _hint_cooldown <= 0.0:
			_hint_cooldown = 1.2
			DamageNumber.spawn(owner_player.get_world_container(), _anchor_pos(already_linked) + Vector2(0, -12), "[SPACE] OVERN!", Color(1.0, 0.55, 0.52), 8)
		return true

	# 2) İmleç altındaki kırılabilir sandık/vazo (CRATE) varsa anında kır
	var crate_target: TestBlock = _find_crate_under_cursor(origin, mouse_pos)
	if crate_target != null:
		_trigger_lash_visual(origin, crate_target.global_position + Vector2(0, -8))
		Sfx.play_random_at(owner_player, crate_target.global_position + Vector2(0, -8), SFX_SPELL_IMPACT, -4.0, 0.06, 1.0, "spell_impact")
		crate_target.hit_by_spell(owner_player)
		if cam != null:
			cam.add_trauma(0.28)
			cam.kick(aim, 85.0)
			cam.hitstop(0.03)
		return true

	# 3) Büyülü engel (MAGIC_BARRIER) veya hat üzerindeki sandık/vazo varsa anında kır/çöz
	var barrier_hit: Dictionary = _raycast_world(origin, origin + aim * cast_range)
	if not barrier_hit.is_empty():
		var hit_point: Vector2 = barrier_hit.get("position") as Vector2
		var collider: Object = barrier_hit.get("collider")
		_trigger_lash_visual(origin, hit_point)
		if collider != null and collider.has_method("hit_by_spell"):
			Sfx.play_random_at(owner_player, hit_point, SFX_SPELL_IMPACT, -4.0, 0.06, 1.0, "spell_impact")
			collider.hit_by_spell(owner_player)
			if cam != null:
				var destroyed: bool = (collider as Node).is_queued_for_deletion() or (collider.has_method("is_dissolving") and collider.is_dissolving())
				cam.add_trauma(0.35 if destroyed else 0.15)
				cam.kick(aim, 100.0 if destroyed else 50.0)
				if destroyed:
					cam.hitstop(0.04)
		else:
			Sfx.play_random_at(owner_player, hit_point, SFX_SPELL_IMPACT, -7.5, 0.06, 0.92, "spell_impact")
		return true

	# 4) Boşa atışta fare yönüne uzanıp yumuşakça sönen ruh ipliği
	_trigger_lash_visual(origin, origin + aim * (cast_range * 0.65))
	if cam != null:
		cam.kick(-aim, 30.0)
	return true


## Odadaki tüm canlı düşmanları en yakın komşu sırasıyla tek bir devasa zincire bağlar (Fragman / F6)
func chain_all_in_room() -> int:
	if owner_player == null:
		return 0
	_ensure_overlay()
	_validate_anchors()
	var pool: Array[Node2D] = []
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e) or not _is_target_alive(e):
			continue
		if anchors.has(e):
			continue
		if not is_in_same_room(owner_player.global_position, e.global_position):
			continue
		pool.append(e)
	if pool.is_empty():
		return anchors.size()

	var cur_pos: Vector2 = _anchor_pos(anchors[anchors.size() - 1]) if not anchors.is_empty() else owner_player.global_position
	while not pool.is_empty() and anchors.size() < max_chain_links:
		var best_i: int = 0
		var best_d: float = INF
		for i: int in pool.size():
			var d: float = cur_pos.distance_squared_to(pool[i].global_position)
			if d < best_d:
				best_d = d
				best_i = i
		var picked: Node2D = pool[best_i]
		pool.remove_at(best_i)
		var prev_p: Vector2 = cur_pos
		_bind_target(picked)
		cur_pos = _anchor_pos(picked)
		_cascade_flashes.append({ "from": prev_p, "to": cur_pos, "alpha": 1.0 })
	Sfx.play_at(owner_player, owner_player.global_position, SFX_CHAIN, -5.0, 0.04, 1.45)
	return anchors.size()


func _trigger_lash_visual(from_p: Vector2, to_p: Vector2) -> void:
	_lash_from = from_p
	_lash_to = to_p
	_lash_age = 0.0


func _get_tetherable_nodes() -> Array[Node]:
	var out: Array[Node] = []
	out.append_array(get_tree().get_nodes_in_group("enemy"))
	out.append_array(get_tree().get_nodes_in_group("bond_obelisks"))
	return out


func _find_enemy_by_cursor(origin: Vector2, dir: Vector2, mouse_pos: Vector2) -> Node2D:
	# Öncelik 1: İmlecin üstündeki / yakınındaki aynı odadaki HENÜZ ZİNCİRLENMEMİŞ düşman veya bulmaca dikilitaşı
	var pool: Array[Node] = _get_tetherable_nodes()
	var cursor_best: Node2D = null
	var cursor_dist: float = cursor_snap_radius
	for n: Node in pool:
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		if anchors.has(enemy):
			continue
		if not is_in_same_room(owner_player.global_position, enemy.global_position):
			continue
		var target_p: Vector2 = _anchor_pos(enemy)
		if origin.distance_to(target_p) > cast_range:
			continue
		var md: float = mouse_pos.distance_to(target_p)
		if md < cursor_dist:
			var wall_hit: Dictionary = _raycast_world(origin, target_p)
			if wall_hit.is_empty() or wall_hit.get("collider") == enemy:
				cursor_dist = md
				cursor_best = enemy
	if cursor_best != null:
		return cursor_best

	# Öncelik 2: 360° fare yönündeki konideki aynı odadaki HENÜZ ZİNCİRLENMEMİŞ en iyi hedef
	var best: Node2D = null
	var best_score: float = INF
	for n: Node in pool:
		var enemy: Node2D = n as Node2D
		if enemy == null or not is_instance_valid(enemy) or not _is_target_alive(enemy):
			continue
		if anchors.has(enemy):
			continue
		if not is_in_same_room(owner_player.global_position, enemy.global_position):
			continue
		var target_p: Vector2 = _anchor_pos(enemy)
		var to_e: Vector2 = target_p - origin
		var dist: float = to_e.length()
		if dist > cast_range or dist < 1.0:
			continue
		var dot: float = dir.dot(to_e / dist)
		if dot < 0.70:
			continue
		var wall_hit: Dictionary = _raycast_world(origin, target_p)
		if not wall_hit.is_empty() and wall_hit.get("collider") != enemy:
			continue
		var score: float = dist * (1.4 - dot * 0.4)
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _find_already_linked_under_cursor(origin: Vector2, mouse_pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d: float = 34.0
	for a: Node2D in anchors:
		if a == null or not is_instance_valid(a) or not _is_target_alive(a):
			continue
		var p: Vector2 = _anchor_pos(a)
		if origin.distance_to(p) > cast_range:
			continue
		var md: float = mouse_pos.distance_to(p)
		if md < best_d:
			best_d = md
			best = a
	return best


func _find_crate_under_cursor(origin: Vector2, mouse_pos: Vector2) -> TestBlock:
	var best: TestBlock = null
	var best_dist: float = 22.0
	for n: Node in get_tree().get_nodes_in_group("breakable_crates"):
		var crate: TestBlock = n as TestBlock
		if crate == null or not is_instance_valid(crate) or crate.is_queued_for_deletion():
			continue
		var target_p: Vector2 = crate.global_position + Vector2(0, -8)
		if origin.distance_to(target_p) > cast_range:
			continue
		var md: float = mouse_pos.distance_to(target_p)
		if md < best_dist:
			var wall_hit: Dictionary = _raycast_world(origin, target_p)
			if wall_hit.is_empty() or wall_hit.get("collider") == crate:
				best_dist = md
				best = crate
	return best


func _raycast_world(from_p: Vector2, to_p: Vector2) -> Dictionary:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		from_p, to_p, 1, [owner_player.get_rid()])
	return owner_player.get_world_2d().direct_space_state.intersect_ray(q)


func _bind_target(target: Node2D) -> void:
	_validate_anchors()
	if anchors.has(target):
		_pulse_flash = 0.9
		return
	if anchors.size() >= max_chain_links:
		var oldest: Node2D = anchors[0]
		_disconnect_enemy(oldest)
		anchors.remove_at(0)
	anchors.append(target)
	_connect_enemy(target)
	_tether_timer = pair_duration if anchors.size() >= 2 else single_mark_duration
	_sync_compat_anchors()
	_pulse_flash = 1.0
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.24 if anchors.size() >= 2 else 0.14)
	state_changed.emit()


func _connect_enemy(target: Node2D) -> void:
	if target.has_signal("damaged") and not target.damaged.is_connected(_on_linked_enemy_damaged):
		target.damaged.connect(_on_linked_enemy_damaged)
	if target.has_signal("died") and not target.died.is_connected(_on_linked_enemy_died):
		target.died.connect(_on_linked_enemy_died)


func _disconnect_enemy(target: Node2D) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.has_signal("damaged") and target.damaged.is_connected(_on_linked_enemy_damaged):
		target.damaged.disconnect(_on_linked_enemy_damaged)
	if target.has_signal("died") and target.died.is_connected(_on_linked_enemy_died):
		target.died.disconnect(_on_linked_enemy_died)


func _on_linked_enemy_damaged(enemy: Node2D, amount: int, source: String) -> void:
	if source == "tether_mirror" or _cascading:
		return
	var is_overn_hit: bool = source == "melee" or source == "blade_bound" or source == "blade_bound_throw" or source == "reaper_whirl"
	var idx: int = anchors.find(enemy)
	if idx == -1:
		return

	# Tek mühürlü düşman: bonus hasar + Karanlık azalt + mührü patlat
	if anchors.size() == 1:
		if is_overn_hit and enemy.has_method("take_mirrored_damage"):
			enemy.take_mirrored_damage(mark_bonus_damage, owner_player.global_position)
			CascadePopFx.spawn(owner_player.get_world_container(), _anchor_pos(enemy), false, 0.9)
			owner_player.drain_darkness(mark_darkness_drain)
			_pulse_flash = 1.0
			_clear_all_anchors()
		return

	# 2+ ZİNCİRLİ DÜŞMAN -> DOMINO ZİNCİR PATLAMASI (pop-pop-pop-POP!)
	# Önce domino dalgasını oluştur (ek hasar hedefi öldürüp anchors dizisini kısaltmadan!)
	var wave: Array[Dictionary] = _build_domino_wave(idx)
	if is_overn_hit and enemy.has_method("take_mirrored_damage") and _is_target_alive(enemy):
		enemy.take_mirrored_damage(mark_bonus_damage, owner_player.global_position)
	if wave.is_empty():
		return
	var mirror_dmg: int = amount + (mark_bonus_damage + 1 if is_overn_hit else 1)
	_run_domino_cascade(enemy, wave, mirror_dmg)


## Vurulan halkadan zincir boyunca dışa doğru sıralı domino dalgası oluşturur
func _build_domino_wave(origin_idx: int) -> Array[Dictionary]:
	var wave: Array[Dictionary] = []
	var max_step: int = maxi(origin_idx, anchors.size() - 1 - origin_idx)
	for step: int in range(1, max_step + 1):
		var right_i: int = origin_idx + step
		if right_i < anchors.size():
			var prev_r: Node2D = anchors[right_i - 1]
			var tgt_r: Node2D = anchors[right_i]
			if tgt_r != null and is_instance_valid(tgt_r) and _is_target_alive(tgt_r):
				wave.append({
					"from": prev_r,
					"from_fallback": _anchor_pos(prev_r) if (prev_r != null and is_instance_valid(prev_r)) else _anchor_pos(tgt_r),
					"target": tgt_r,
				})
		var left_i: int = origin_idx - step
		if left_i >= 0:
			var prev_l: Node2D = anchors[left_i + 1]
			var tgt_l: Node2D = anchors[left_i]
			if tgt_l != null and is_instance_valid(tgt_l) and _is_target_alive(tgt_l):
				wave.append({
					"from": prev_l,
					"from_fallback": _anchor_pos(prev_l) if (prev_l != null and is_instance_valid(prev_l)) else _anchor_pos(tgt_l),
					"target": tgt_l,
				})
	return wave


func _run_domino_cascade(origin_enemy: Node2D, wave: Array[Dictionary], mirror_dmg: int) -> void:
	_cascading = true
	var world: Node = owner_player.get_world_container() if owner_player != null else null
	var cam: GameCamera = GameCamera.get_current(owner_player) if owner_player != null else null
	var hud: HUD = get_tree().get_first_node_in_group("hud") as HUD

	var origin_pos: Vector2 = _anchor_pos(origin_enemy) if (origin_enemy != null and is_instance_valid(origin_enemy)) else owner_player.global_position
	if origin_enemy != null and is_instance_valid(origin_enemy):
		CascadePopFx.spawn(world, origin_pos, false, 0.95)
	_pulse_flash = 1.0

	# Büyük kombo (3+ bağlı düşman): tüm Spell Impact seslerini vuruş anında gecikmesiz aynı anda patlat
	if wave.size() >= 2:
		_play_all_spell_impacts(origin_pos)

	var chain_hits: int = 1
	var step_delay: float = clampf(0.072 - float(wave.size()) * 0.0018, 0.036, 0.072)

	for i: int in wave.size():
		if not is_inside_tree():
			break
		await get_tree().create_timer(step_delay, false).timeout
		if not is_inside_tree() or owner_player == null or not is_instance_valid(owner_player):
			break
		var entry: Dictionary = wave[i]
		var raw_target: Variant = entry.get("target")
		if not is_instance_valid(raw_target):
			continue
		var target: Node2D = raw_target as Node2D
		if target == null or not _is_target_alive(target):
			continue

		var raw_from: Variant = entry.get("from")
		var from_node: Node2D = (raw_from as Node2D) if is_instance_valid(raw_from) else null
		var from_pos: Vector2 = _anchor_pos(from_node) if from_node != null else (entry.get("from_fallback") as Vector2)
		var tgt_pos: Vector2 = _anchor_pos(target)

		chain_hits += 1
		var is_last: bool = (i == wave.size() - 1) and chain_hits >= 3
		var dmg_now: int = mirror_dmg + (1 if is_last else 0)
		if is_last and echo_sever_enabled:
			dmg_now += ECHO_SEVER_DAMAGE

		_cascade_flashes.append({ "from": from_pos, "to": tgt_pos, "alpha": 1.0 })
		_pulse_flash = 1.0

		if target.has_method("take_mirrored_damage"):
			target.take_mirrored_damage(dmg_now, from_pos)

		var pop_scale: float = 1.0 + minf(float(chain_hits) * 0.045, 0.65)
		CascadePopFx.spawn(world, tgt_pos, is_last, pop_scale)
		HitSparks.spawn(world, tgt_pos, Color(1.0, 0.96, 0.68) if is_last else Color(0.65, 1.0, 1.0), 9 if is_last else 5)

		var pitch: float = clampf(0.88 + float(chain_hits) * 0.065, 0.85, 2.05)
		Sfx.play_at(owner_player, tgt_pos, SFX_POP, -3.5 if is_last else -5.5, 0.02, pitch)

		if hud != null:
			hud.push_chain_combo(chain_hits, is_last)
		if cam != null:
			cam.add_trauma(0.75 if is_last else 0.24)
			var dir_k: Vector2 = (tgt_pos - from_pos).normalized()
			if dir_k.length_squared() > 0.01:
				cam.kick(dir_k, 160.0 if is_last else 65.0)
		if is_last:
			Sfx.play_at(owner_player, tgt_pos, SFX_FINALE, -1.0, 0.02, 0.54)
			if cam != null:
				cam.hitstop(0.16, 0.16)
			if echo_sever_enabled:
				_echo_sever(world, tgt_pos)

	_cascading = false
	_validate_anchors()


## Büyük zincir kombosu finalinde tüm Spell Impact seslerini aynı anda katmanlı patlatır
func _play_all_spell_impacts(pos: Vector2) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	var pitches: Array[float] = [0.93, 1.0, 1.08]
	for idx: int in SFX_SPELL_IMPACT.size():
		var p: float = pitches[idx] if idx < pitches.size() else 1.0
		Sfx.play_at(owner_player, pos, SFX_SPELL_IMPACT[idx], -4.5, 0.02, p)


## Echoing Sever: a beat after the finale pop, a second wider ring hits everything around it
func _echo_sever(world: Node, center: Vector2) -> void:
	await get_tree().create_timer(0.14, false).timeout
	if not is_inside_tree() or owner_player == null or not is_instance_valid(owner_player):
		return
	CascadePopFx.spawn(world, center, true, 1.9)
	PvfxBurst.spawn_boss_roar(world, center, 0.7, Color(0.6, 1.0, 1.0, 0.9))
	Sfx.play_at(owner_player, center, SFX_FINALE, -4.0, 0.02, 0.4)
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var other: Node2D = n as Node2D
		if other == null or not is_instance_valid(other) or not _is_target_alive(other):
			continue
		if _anchor_pos(other).distance_to(center) <= ECHO_SEVER_RADIUS and other.has_method("take_mirrored_damage"):
			other.take_mirrored_damage(ECHO_SEVER_DAMAGE, center)
			HitSparks.spawn(world, _anchor_pos(other), Color(0.65, 1.0, 1.0), 4)
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.4)


func _on_linked_enemy_died(enemy: Node2D) -> void:
	var was_linked_group: bool = anchors.size() >= 2
	if was_linked_group and owner_player != null:
		owner_player.drain_darkness(tether_kill_darkness_drain)
	if shatter_enabled and enemy != null and is_instance_valid(enemy):
		_trigger_tether_shatter(enemy)
	var idx: int = anchors.find(enemy)
	if idx != -1:
		_disconnect_enemy(enemy)
		anchors.remove_at(idx)
		if anchors.size() == 1:
			_tether_timer = minf(_tether_timer, single_mark_duration)
		elif anchors.is_empty():
			_tether_timer = 0.0
	_sync_compat_anchors()
	state_changed.emit()


## Grimoire pasifi (Bağ Patlaması): bağlı düşman ölünce çevresine soluk şok patlatır
func _trigger_tether_shatter(dead_enemy: Node2D) -> void:
	_shatter_pos = _anchor_pos(dead_enemy)
	_shatter_alpha = 1.0
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var other: Node2D = n as Node2D
		if other == null or other == dead_enemy or not is_instance_valid(other) or not _is_target_alive(other):
			continue
		if _anchor_pos(other).distance_to(_shatter_pos) <= _shatter_radius:
			if other.has_method("take_mirrored_damage"):
				other.take_mirrored_damage(2, _shatter_pos)
	var cam: GameCamera = GameCamera.get_current(owner_player)
	if cam != null:
		cam.add_trauma(0.45)


## İki dünya noktasının aynı zindan odası hücresinde olup olmadığını kontrol eder.
func is_in_same_room(a: Vector2, b: Vector2) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	var d: Dungeon = tree.get_first_node_in_group("dungeon") as Dungeon
	if d == null:
		return true
	return d.world_to_cell(a) == d.world_to_cell(b)


func _trigger_break_and_clear() -> void:
	for i: int in anchors.size() - 1:
		if is_instance_valid(anchors[i]) and is_instance_valid(anchors[i + 1]):
			_break_segments.append({
				"from": _anchor_pos(anchors[i]),
				"to": _anchor_pos(anchors[i + 1]),
				"alpha": 1.0,
			})
	_clear_all_anchors()


func _validate_anchors() -> void:
	if anchors.is_empty():
		return
	var changed: bool = false
	var i: int = anchors.size() - 1
	while i >= 0:
		var a: Node2D = anchors[i]
		var invalid: bool = a == null or not is_instance_valid(a) or not _is_target_alive(a)
		if not invalid and owner_player != null:
			if not is_in_same_room(owner_player.global_position, a.global_position):
				invalid = true
			elif owner_player.global_position.distance_to(a.global_position) > max_tether_distance:
				invalid = true
		if invalid:
			_disconnect_enemy(a)
			anchors.remove_at(i)
			changed = true
		i -= 1
	if changed:
		if anchors.is_empty():
			_tether_timer = 0.0
		_sync_compat_anchors()
		state_changed.emit()


func _is_target_alive(target: Node2D) -> bool:
	if target.has_method("is_alive"):
		return target.is_alive()
	return not target.is_queued_for_deletion()


func _clear_all_anchors() -> void:
	for a: Node2D in anchors:
		_disconnect_enemy(a)
	anchors.clear()
	_tether_timer = 0.0
	_sync_compat_anchors()
	state_changed.emit()


func _on_reset() -> void:
	_lash_age = 99.0
	_cascading = false
	_break_segments.clear()
	_cascade_flashes.clear()
	_clear_all_anchors()


func get_hud_label() -> String:
	_validate_anchors()
	if anchors.size() >= 2:
		return "[LMB] Soul Tether: x%d CHAIN (Unleash Overn!)" % anchors.size()
	if anchors.size() == 1:
		return "[LMB] Soul Tether: 1 Linked"
	return "[LMB] Soul Tether"


func _anchor_pos(target: Node2D) -> Vector2:
	if target.has_method("get_tether_anchor_pos"):
		return target.get_tether_anchor_pos()
	return target.global_position + Vector2(0, -10)


class _TetherOverlay extends Node2D:
	var skill: SoulTetherSkill

	func _draw() -> void:
		if skill == null:
			return
		var t: float = Time.get_ticks_msec() * 0.006
		var flash: float = skill._pulse_flash

		# Bağ Patlaması (Tether Shatter) halka efekti
		if skill._shatter_alpha > 0.0:
			var sa: float = skill._shatter_alpha
			var sr: float = skill._shatter_radius * (1.0 - sa * 0.55)
			draw_circle(skill._shatter_pos, sr, Color(0.45, 0.95, 0.92, 0.18 * sa))
			draw_arc(skill._shatter_pos, sr, 0.0, TAU, 28, Color(0.8, 1.0, 0.98, 0.85 * sa), 3.0 * sa)

		# Asadan uzanıp yumuşakça çözülen ruh ipliği (soul_tether_strand_32x8.png)
		var total_lash: float = skill._lash_extend_time + skill._lash_hold_time + skill._lash_fade_time
		if skill._lash_age < total_lash:
			var ext_k: float = clampf(skill._lash_age / maxf(skill._lash_extend_time, 0.01), 0.0, 1.0)
			var fade_k: float = 1.0
			if skill._lash_age > skill._lash_extend_time + skill._lash_hold_time:
				var f_t: float = (skill._lash_age - skill._lash_extend_time - skill._lash_hold_time) / maxf(skill._lash_fade_time, 0.01)
				fade_k = clampf(1.0 - f_t, 0.0, 1.0)
				fade_k = fade_k * fade_k
			var cur_to: Vector2 = skill._lash_from.lerp(skill._lash_to, ext_k)
			ChainDrawer.draw_chain(self, ChainDrawer.SOUL_TETHER_STRAND, skill._lash_from, cur_to, Color(0.96, 1.0, 1.0, fade_k * 0.95), 22.0, 7.5 * maxf(fade_k, 0.45), 3.4 * fade_k, t * 14.0)

		# Kopan zincirlerin çözülme izi
		for seg: Dictionary in skill._break_segments:
			var ba: float = float(seg.get("alpha", 0.0))
			ChainDrawer.draw_chain(self, ChainDrawer.SOUL_TETHER_STRAND, seg["from"] as Vector2, seg["to"] as Vector2, Color(0.75, 0.98, 1.0, ba * ba * 0.7), 24.0, 6.5 * ba)

		# Süre dolmaya yakınken zincir ve mühürler titreşir
		var max_dur: float = skill.pair_duration if skill.anchors.size() >= 2 else skill.single_mark_duration
		var time_ratio: float = clampf(skill._tether_timer / maxf(max_dur, 0.01), 0.0, 1.0)
		var expire_flicker: float = 1.0
		if skill._tether_timer > 0.0 and skill._tether_timer < 1.6:
			expire_flicker = 0.45 + 0.55 * absf(sin(t * 9.0))

		# Tüm aktif halkaları çiz (1 -> 2 -> 3 -> ... -> N)
		for i: int in skill.anchors.size():
			var a: Node2D = skill.anchors[i]
			if a == null or not is_instance_valid(a):
				continue
			_draw_mark(skill._anchor_pos(a), t + float(i) * 0.9, flash, time_ratio, expire_flicker)
			if i < skill.anchors.size() - 1:
				var b: Node2D = skill.anchors[i + 1]
				if b != null and is_instance_valid(b):
					var pa: Vector2 = skill._anchor_pos(a)
					var pb: Vector2 = skill._anchor_pos(b)
					var chain_col: Color = Color(1.0 + flash * 0.35, 1.0 + flash * 0.25, 1.0 + flash * 0.25, (0.92 + flash * 0.08) * expire_flicker)
					ChainDrawer.draw_chain(self, ChainDrawer.SOUL_TETHER_STRAND, pa, pb, chain_col, 22.0, 7.5 + flash * 2.5, 2.8 + flash * 1.8, t * 2.8 + float(i) * 1.1)
					if skill.razor_chain_enabled:
						# Keskin Zincir aktifken çizgi boyunca parlak kesici akım parıltıları akar
						var spark_u: float = fmod(t * 1.6 + float(i) * 0.37, 1.0)
						var sp: Vector2 = pa.lerp(pb, spark_u)
						draw_circle(sp, 2.2, Color(1.0, 0.98, 0.72, 0.85 * expire_flicker))
						draw_line(pa, pb, Color(1.0, 0.96, 0.75, 0.24 * expire_flicker), 1.0)

		# Domino patlaması sırasında parlayan ekstra beyaz-camgöbeği akım darbesi
		for fl: Dictionary in skill._cascade_flashes:
			var fa: float = float(fl.get("alpha", 0.0))
			ChainDrawer.draw_chain(self, ChainDrawer.SOUL_TETHER_STRAND, fl["from"] as Vector2, fl["to"] as Vector2, Color(1.35, 1.35, 1.25, fa), 20.0, 10.0 * fa, 1.5, t * 20.0)

	func _draw_mark(pos: Vector2, t: float, flash: float, time_ratio: float, flicker: float) -> void:
		var r: float = 9.0 + sin(t * 2.0) * 1.2 + flash * 2.5
		var col: Color = Color(0.55, 0.98, 1.0, (0.75 + flash * 0.25) * flicker)
		draw_arc(pos + Vector2(0, 8), r, -PI * 0.5, -PI * 0.5 + TAU * time_ratio, 18, col, 1.5)
		draw_circle(pos, 2.6 + flash, Color(0.92, 1.0, 1.0, 0.9 * flicker))
