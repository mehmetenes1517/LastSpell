class_name TutorialSteps
extends RefCounted
## Concrete OOP implementations of the Single-Spotlight tutorial stages.
## Rule: NEVER more than ONE active cue on screen at a time!

const TutorialStepScript := preload("res://scripts/tutorial/tutorial_step.gd")

const COL_CYAN: Color = Color(0.40, 0.96, 1.0)
const COL_CRIMSON: Color = Color(1.0, 0.34, 0.38)
const COL_GOLD: Color = Color(1.0, 0.88, 0.38)
const COL_PURPLE: Color = Color(0.84, 0.46, 1.0)
const COL_EMERALD: Color = Color(0.42, 0.96, 0.66)
const COL_SOUL: Color = Color(0.86, 0.94, 1.0)


# ---------- 1. Roam for 3 Seconds (First Half: WASD Move -> Second Half: WASD+SHIFT Run!) ----------

class MoveIntroStep extends TutorialStepScript:
	const TARGET_ROAM_SEC: float = 3.0
	const HALF_SEC: float = 1.5

	var _delay: float = 0.35
	var _roam_sec: float = 0.0
	var _last_pos: Vector2 = Vector2.ZERO
	var _hit_half: bool = false

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(false)
		arena.clear_stage_entities()
		arena.tut_hud.set_timer_callout(false)
		_delay = 0.35
		_roam_sec = 0.0
		_hit_half = false
		_last_pos = arena.player.global_position

	func tick(arena: Node, delta: float) -> void:
		var p: Player = arena.player
		var moved: float = p.global_position.distance_to(_last_pos)
		_last_pos = p.global_position

		if _delay > 0.0:
			_delay -= delta
			return

		if moved > 0.25:
			if _roam_sec < HALF_SEC:
				_roam_sec = minf(_roam_sec + delta, HALF_SEC)
				if _roam_sec >= HALF_SEC and not _hit_half:
					_hit_half = true
					arena.play_chime()
			elif Input.is_action_pressed("sprint"):
				_roam_sec = minf(_roam_sec + delta * 1.85, TARGET_ROAM_SEC)

		var ratio: float = clampf(_roam_sec / TARGET_ROAM_SEC, 0.0, 1.0)
		if ratio >= 1.0:
			arena.play_chime()
			completed = true
			return

		if _roam_sec < HALF_SEC:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "WASD", "MOVE", COL_CYAN, true, 1, ratio)
		else:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "WASD+SHIFT", "RUN", COL_GOLD, true, 1, ratio)


# ---------- 2. Bind 3 Spaced Hollows (Single hopping [LMB] LINK cue) ----------

class LinkTrioStep extends TutorialStepScript:
	var _delay: float = 0.45

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		arena.spawn_trio_hollows()
		_delay = 0.45

	func tick(arena: Node, delta: float) -> void:
		arena.keep_tether_alive()
		if _delay > 0.0:
			_delay -= delta
			return

		var p: Player = arena.player
		var st: SoulTetherSkill = p.hollow_skills.soul_tether
		var alive: Array[Enemy] = arena.living_enemies()

		if alive.size() < 3:
			arena.clear_stage_entities()
			arena.spawn_trio_hollows()
			alive = arena.living_enemies()

		if st.get_chain_count() >= 3:
			arena.play_chime()
			completed = true
			return

		if p.form == Player.Form.WARRIOR:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "SPACE", "WIZARD", COL_CYAN)
			return

		var target: Enemy = arena.find_nearest_unlinked(alive, st.anchors)
		if target != null:
			arena.world_cue.add_badge(target.global_position + Vector2(0, -30), "LMB", "LINK", COL_CYAN)


# ---------- 3. Unleash Overn -> Frozen Body Spotlight -> Move into Range -> Slash ----------

class UnleashAndDetonateStep extends TutorialStepScript:
	enum SubPhase {
		CHAIN_BEAT,
		PROMPT_UNLEASH,
		RIPOUT_TRAVEL,
		BODY_LOCK_FROZEN,
		BODY_LOCK_ARROW,
		MOVE_TO_RANGE,
		PROMPT_SLASH,
		CELEBRATE,
	}

	const STRIKE_RANGE: float = 42.0

	var _sub: SubPhase = SubPhase.CHAIN_BEAT
	var _t: float = 0.0
	var _saved_emerge_push: float = 230.0
	var _focus_target: Enemy = null

	func enter(arena: Node) -> void:
		super.enter(arena)
		_sub = SubPhase.CHAIN_BEAT
		_t = 0.0
		_focus_target = null
		_saved_emerge_push = arena.player.emerge_push
		arena.player.emerge_push = 460.0

	func exit(arena: Node) -> void:
		arena.player.emerge_push = _saved_emerge_push
		arena.player.controls_locked = false

	func tick(arena: Node, delta: float) -> void:
		arena.keep_tether_alive()
		var p: Player = arena.player
		if p.form == Player.Form.WARRIOR:
			p.darkness = minf(p.darkness, 40.0)

		var alive: Array[Enemy] = arena.living_enemies()
		if alive.is_empty() and _sub != SubPhase.CELEBRATE:
			p.controls_locked = false
			p.emerge_push = _saved_emerge_push
			_sub = SubPhase.CELEBRATE
			_t = 0.0
			arena.tut_hud.show_stamp("DOMINO KILL!", COL_GOLD, 1.45)
			return

		_t += delta

		match _sub:
			SubPhase.CHAIN_BEAT:
				# 1.0s silent beat to admire the glowing 3-enemy triangle
				if p.form == Player.Form.WARRIOR:
					_start_ripout()
				elif _t >= 1.0:
					_sub = SubPhase.PROMPT_UNLEASH
					_t = 0.0

			SubPhase.PROMPT_UNLEASH:
				if p.form == Player.Form.WARRIOR:
					_start_ripout()
					return
				arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "SPACE", "UNLEASH", COL_CRIMSON)

			SubPhase.RIPOUT_TRAVEL:
				if _t >= 0.24:
					p.controls_locked = true
					p.velocity = Vector2.ZERO
					p.emerge_push = _saved_emerge_push
					_focus_target = arena.find_closest_enemy(alive, p.global_position)
					_sub = SubPhase.BODY_LOCK_FROZEN
					_t = 0.0

			SubPhase.BODY_LOCK_FROZEN:
				# ONLY one thing on screen: frozen body cue below the gray Wizard
				arena.draw_frozen_body_cue(COL_PURPLE, true, "YOUR BODY (FROZEN)")
				if _t >= 1.15:
					_sub = SubPhase.BODY_LOCK_ARROW
					_t = 0.0

			SubPhase.BODY_LOCK_ARROW:
				# ONLY one thing on screen: golden arrow from Overn to the locked target enemy
				var tgt_a: Enemy = _get_focus_target(arena, alive, p.global_position)
				if tgt_a != null:
					arena.world_cue.add_flow_arrow(p.global_position + Vector2(0, -14), tgt_a.global_position + Vector2(0, -8), COL_GOLD)
					arena.world_cue.add_ring(tgt_a.global_position + Vector2(0, -4), 13.0, COL_GOLD, 6.0)
				if _t >= 1.1:
					p.controls_locked = false
					_sub = SubPhase.MOVE_TO_RANGE
					_t = 0.0

			SubPhase.MOVE_TO_RANGE:
				if p.form == Player.Form.WIZARD:
					arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "SPACE", "OVERN", COL_CRIMSON)
					return
				var tgt_m: Enemy = _get_focus_target(arena, alive, p.global_position)
				if tgt_m != null and p.global_position.distance_to(tgt_m.global_position) <= STRIKE_RANGE:
					_sub = SubPhase.PROMPT_SLASH
					_t = 0.0
					return
				# Guide Overn cleanly into striking range of the locked target
				arena.world_cue.add_badge(p.global_position + Vector2(0, -36), "WASD", "MOVE", COL_CRIMSON)
				if tgt_m != null:
					arena.world_cue.add_ring(tgt_m.global_position + Vector2(0, -4), 13.0, COL_GOLD, 5.5)

			SubPhase.PROMPT_SLASH:
				if p.form == Player.Form.WIZARD:
					arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "SPACE", "OVERN", COL_CRIMSON)
					return
				var tgt_s: Enemy = _get_focus_target(arena, alive, p.global_position)
				if tgt_s != null and p.global_position.distance_to(tgt_s.global_position) > STRIKE_RANGE + 14.0:
					_sub = SubPhase.MOVE_TO_RANGE
					return
				if tgt_s != null:
					arena.world_cue.add_badge(tgt_s.global_position + Vector2(0, -32), "LMB", "SLASH", COL_GOLD)

			SubPhase.CELEBRATE:
				if _t >= 1.5:
					completed = true

	func _start_ripout() -> void:
		_sub = SubPhase.RIPOUT_TRAVEL
		_t = 0.0

	func _get_focus_target(arena: Node, alive: Array[Enemy], from_p: Vector2) -> Enemy:
		if _focus_target != null and is_instance_valid(_focus_target) and _focus_target.is_alive():
			return _focus_target
		_focus_target = arena.find_closest_enemy(alive, from_p)
		return _focus_target


# ---------- 4. Curse Timer & Recall (Finishes the Overn Topic Cleanly) ----------

class CurseRecallStep extends TutorialStepScript:
	var _delay: float = 0.4
	var _was_warrior: bool = false
	var _peak_darkness: float = 0.0
	var _betrayed: bool = false
	var _war_time: float = 0.0
	var _celebrate_t: float = -1.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		arena.tut_hud.set_timer_callout(false)
		_delay = 0.4
		_was_warrior = arena.player.form == Player.Form.WARRIOR
		_peak_darkness = arena.player.darkness
		_betrayed = false
		_war_time = 0.0
		_celebrate_t = -1.0

	func exit(arena: Node) -> void:
		arena.tut_hud.set_timer_callout(false)

	func tick(arena: Node, delta: float) -> void:
		if _celebrate_t >= 0.0:
			_celebrate_t -= delta
			if _celebrate_t <= 0.0:
				completed = true
			return

		if _delay > 0.0:
			_delay -= delta
			return

		var p: Player = arena.player
		if p.darkness_locked:
			p.drain_darkness(delta * 55.0)
			arena.tut_hud.set_timer_callout(true, "TRY [SPACE] SOONER")
			return

		if p.form == Player.Form.WARRIOR:
			_was_warrior = true
			_war_time += delta
			_peak_darkness = maxf(_peak_darkness, p.darkness)
			# 1.0s clean screen as purple timer drains, then ONLY the timer bar pointer!
			if _war_time >= 1.0:
				arena.tut_hud.set_timer_callout(true, "[SPACE] RECALL BEFORE 0.0s")
		else:
			_war_time = 0.0
			arena.tut_hud.set_timer_callout(false)
			arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "SPACE", "OVERN", COL_PURPLE)

	func on_form_changed(arena: Node, new_form: Player.Form) -> void:
		if _celebrate_t >= 0.0 or _delay > 0.0:
			return
		if new_form == Player.Form.WIZARD and _was_warrior:
			_was_warrior = false
			if _betrayed:
				_betrayed = false
				return
			if _peak_darkness >= 20.0:
				arena.tut_hud.set_timer_callout(false)
				arena.play_chime()
				arena.tut_hud.show_stamp("SAFE RECALL!", COL_EMERALD, 1.2)
				_celebrate_t = 1.25
			else:
				_peak_darkness = 0.0

	func on_betrayed(arena: Node) -> void:
		_betrayed = true
		_peak_darkness = 0.0
		_war_time = 0.0
		_delay = 1.3
		arena.tut_hud.show_stamp("OVERN BETRAYED YOU!", COL_CRIMSON, 1.7)


# ---------- 5. Drops One-by-One (Shard Alone -> Collect -> Soul Alone -> Collect) ----------

class DropIntroStep extends TutorialStepScript:
	enum SubPhase {
		SHARD_SHOW,
		SHARD_COLLECT,
		SOUL_SHOW,
		SOUL_COLLECT,
		DONE_BEAT,
	}

	const READ_TIME: float = 3.4

	var _sub: SubPhase = SubPhase.SHARD_SHOW
	var _t: float = 0.0
	var _shard: HollowDrop = null
	var _soul: HollowDrop = null
	var _shard_side: float = 1.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.player.heal_full()
		arena.player.drain_darkness(100.0)
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.switch_form()
		_sub = SubPhase.SHARD_SHOW
		_t = 0.0
		# Spawn Shard on the opposite side of Room 1 from the player so it never insta-collects
		var c: Vector2 = arena.room_center()
		_shard_side = 1.0 if arena.player.global_position.x <= c.x else -1.0
		_shard = arena.spawn_locked_drop(HollowDrop.Kind.HOLLOW_SHARD, c + Vector2(72.0 * _shard_side, -14.0))
		_soul = null
		arena.play_chime()

	func exit(_arena: Node) -> void:
		if _shard != null and is_instance_valid(_shard):
			_shard.pickup_locked = false
		if _soul != null and is_instance_valid(_soul):
			_soul.pickup_locked = false

	func tick(arena: Node, delta: float) -> void:
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.darkness = minf(arena.player.darkness, 40.0)

		_t += delta
		match _sub:
			SubPhase.SHARD_SHOW:
				if _shard != null and is_instance_valid(_shard):
					arena.world_cue.add_badge(_shard.global_position + Vector2(0, -24), "", "SHARD · UPGRADES SPELLS", COL_CYAN)
				if _t >= READ_TIME:
					if _shard != null and is_instance_valid(_shard):
						_shard.pickup_locked = false
					arena.play_chime()
					_sub = SubPhase.SHARD_COLLECT
					_t = 0.0

			SubPhase.SHARD_COLLECT:
				if _shard == null or not is_instance_valid(_shard):
					# Spawn Soul on the far opposite side from where the player just collected the Shard!
					var c: Vector2 = arena.room_center()
					var soul_side: float = 1.0 if arena.player.global_position.x <= c.x else -1.0
					_soul = arena.spawn_locked_drop(HollowDrop.Kind.HOLLOW_SOUL, c + Vector2(72.0 * soul_side, 12.0))
					arena.play_chime()
					_sub = SubPhase.SOUL_SHOW
					_t = 0.0
					return
				arena.world_cue.add_ring(_shard.global_position + Vector2(0, -4), 11.0, COL_CYAN, 6.0)
				arena.world_cue.add_badge(_shard.global_position + Vector2(0, -24), "", "COLLECT", COL_EMERALD)

			SubPhase.SOUL_SHOW:
				if _soul != null and is_instance_valid(_soul):
					arena.world_cue.add_badge(_soul.global_position + Vector2(0, -24), "", "SOUL · [C] ORB FLIGHT", COL_SOUL)
				if _t >= READ_TIME:
					if _soul != null and is_instance_valid(_soul):
						_soul.pickup_locked = false
					arena.play_chime()
					_sub = SubPhase.SOUL_COLLECT
					_t = 0.0

			SubPhase.SOUL_COLLECT:
				if _soul == null or not is_instance_valid(_soul):
					_sub = SubPhase.DONE_BEAT
					_t = 0.0
					return
				arena.world_cue.add_ring(_soul.global_position + Vector2(0, -4), 11.0, COL_SOUL, 6.0)
				arena.world_cue.add_badge(_soul.global_position + Vector2(0, -24), "", "COLLECT", COL_EMERALD)

			SubPhase.DONE_BEAT:
				if _t >= 0.65:
					completed = true


# ---------- 5b. Grimoire Interactive Lesson ([TAB] -> Spells -> [D] Bond Tree -> Spend Core -> Close) ----------

class GrimoireIntroStep extends TutorialStepScript:
	enum SubPhase { OPEN_BOOK, VIEW_SPELLS, UNLOCK_NODE, CLOSE_BOOK, DONE_BEAT }

	var _sub: SubPhase = SubPhase.OPEN_BOOK
	var _t: float = 0.0
	var _chime_unlocked: bool = false

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.tut_hud.clear_screen_note()
		arena.tut_hud.set_grimoire_callout(true, "[TAB] OPEN GRIMOIRE")
		# Silently grant 1 Boss Core so the Grimoire badge glows gold and player can unlock Searing Bond hands-on
		var p: Player = arena.player
		if p != null and p.core_charges < 1 and (p.hollow_skills == null or p.hollow_skills.grimoire == null or not p.hollow_skills.grimoire.has_tree_node("searing_bond")):
			p.core_charges = 1
			p.inventory_changed.emit()
		_sub = SubPhase.OPEN_BOOK
		_t = 0.0
		_chime_unlocked = false

	func exit(arena: Node) -> void:
		arena.tut_hud.clear_screen_note()
		arena.tut_hud.set_grimoire_callout(false)

	func _grimoire_ui(arena: Node) -> GrimoireUI:
		if arena.hud != null:
			return arena.hud.grimoire_ui
		return null

	func _has_searing(arena: Node) -> bool:
		var p: Player = arena.player
		return p != null and p.hollow_skills != null and p.hollow_skills.grimoire != null and p.hollow_skills.grimoire.has_tree_node("searing_bond")

	func tick(arena: Node, delta: float) -> void:
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.darkness = minf(arena.player.darkness, 40.0)

		if _sub == SubPhase.DONE_BEAT:
			_t += delta
			if _t >= 0.95:
				completed = true
			return

		# If the player closed the book after unlocking the perk, celebrate and finish!
		if _sub == SubPhase.CLOSE_BOOK or _has_searing(arena):
			arena.tut_hud.clear_screen_note()
			arena.tut_hud.set_grimoire_callout(false)
			arena.play_chime()
			arena.tut_hud.show_stamp("GRIMOIRE READY!", COL_GOLD, 1.2)
			_sub = SubPhase.DONE_BEAT
			_t = 0.0
			return

		# Book is currently closed -> guide player to press [TAB]
		arena.tut_hud.clear_screen_note()
		arena.tut_hud.set_grimoire_callout(true, "[TAB] OPEN GRIMOIRE")
		arena.world_cue.add_badge(arena.player.global_position + Vector2(0, -32), "TAB", "GRIMOIRE", COL_GOLD)

	func tick_paused(arena: Node, _delta: float) -> void:
		var gui: GrimoireUI = _grimoire_ui(arena)
		if gui == null or not gui.is_open:
			return

		arena.tut_hud.set_grimoire_callout(false)

		if _has_searing(arena):
			if not _chime_unlocked:
				_chime_unlocked = true
				arena.play_chime()
			_sub = SubPhase.CLOSE_BOOK
			arena.tut_hud.set_screen_note("PERK UNLOCKED! PRESS [TAB] TO CLOSE", COL_EMERALD)
			return

		if gui._tab == GrimoireUI.Tab.SPELLS:
			_sub = SubPhase.VIEW_SPELLS
			arena.tut_hud.set_screen_note("BUY & UPGRADE SPELLS  |  PRESS [D] FOR BOND TREE", COL_CYAN)
		else:
			_sub = SubPhase.UNLOCK_NODE
			arena.tut_hud.set_screen_note("BOSS CORES UNLOCK PERKS  |  FORGE SEARING BOND", COL_GOLD)


# ---------- 6. Bond Plate Puzzle (One Cue per Sub-Step) ----------

class BondPuzzleStep extends TutorialStepScript:
	var _puzzle: BondPuzzle = null
	var _delay: float = 0.45
	var _body_set_t: float = 0.0
	var _celebrate_t: float = -1.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		arena.player.heal_full()
		arena.player.drain_darkness(100.0)
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.switch_form()

		var c_puz: Vector2 = arena.room_center() + Vector2(0, 4)
		_puzzle = BondPuzzle.spawn_body_plate(arena.content, c_puz)
		HitSparks.spawn(arena.content, c_puz + Vector2(-42, 0), COL_CYAN, 8)
		HitSparks.spawn(arena.content, c_puz + Vector2(42, -10), COL_GOLD, 8)
		_delay = 0.45
		_body_set_t = 0.0
		_celebrate_t = -1.0

	func exit(_arena: Node) -> void:
		if _puzzle != null and is_instance_valid(_puzzle):
			_puzzle.queue_free()
		_puzzle = null

	func tick(arena: Node, delta: float) -> void:
		var p: Player = arena.player
		if p.form == Player.Form.WARRIOR:
			p.darkness = minf(p.darkness, 75.0)

		if _celebrate_t >= 0.0:
			_celebrate_t -= delta
			if _celebrate_t <= 0.0:
				completed = true
			return

		if _delay > 0.0:
			_delay -= delta
			return

		if _puzzle == null or not is_instance_valid(_puzzle):
			completed = true
			return
		if _puzzle.solved:
			arena.tut_hud.show_stamp("UNSEALED!", COL_GOLD, 1.35)
			_celebrate_t = 1.4
			return

		var plate_w: Vector2 = _puzzle.to_global(Vector2(-42.0, 0.0))
		var shrine_w: Vector2 = _puzzle.to_global(Vector2(42.0, 0.0))
		var body_on_plate: bool = p.has_frozen_mage() and p.get_frozen_mage_pos().distance_to(plate_w) <= 15.0
		var player_on_plate: bool = p.global_position.distance_to(plate_w) <= 15.0

		if body_on_plate and p.form == Player.Form.WARRIOR:
			_body_set_t += delta
			if _body_set_t >= 0.5:
				arena.world_cue.add_badge(shrine_w + Vector2(0, -34), "LMB", "BREAK", COL_GOLD)
		elif p.form == Player.Form.WARRIOR:
			_body_set_t = 0.0
			arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "SPACE", "RECALL", COL_CYAN)
		elif player_on_plate:
			_body_set_t = 0.0
			arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "SPACE", "", COL_CRIMSON)
		else:
			_body_set_t = 0.0
			arena.world_cue.add_badge(plate_w + Vector2(0, -24), "", "STAND HERE", COL_CYAN)


# ---------- 7. Reinforce Wizard Bind (4 Spaced Hollows -> Bind 1..4 -> Overn Slash!) ----------

class ReinforceBindStep extends TutorialStepScript:
	enum SubPhase { BIND_FOUR, UNLEASH_AND_BOOM, CELEBRATE }

	var _sub: SubPhase = SubPhase.BIND_FOUR
	var _delay: float = 0.55
	var _t: float = 0.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		arena.player.heal_full()
		arena.player.drain_darkness(100.0)
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.switch_form()
		arena.spawn_reinforce_quad()
		_sub = SubPhase.BIND_FOUR
		_delay = 0.55
		_t = 0.0

	func tick(arena: Node, delta: float) -> void:
		arena.keep_tether_alive()
		var p: Player = arena.player
		if p.form == Player.Form.WARRIOR:
			p.darkness = minf(p.darkness, 55.0)

		if _delay > 0.0:
			_delay -= delta
			return

		var alive: Array[Enemy] = arena.living_enemies()
		if _sub == SubPhase.CELEBRATE:
			_t += delta
			if _t >= 1.3:
				completed = true
			return

		if _sub == SubPhase.BIND_FOUR:
			if alive.size() < 4:
				arena.clear_stage_entities()
				arena.spawn_reinforce_quad()
				alive = arena.living_enemies()

			var st: SoulTetherSkill = p.hollow_skills.soul_tether
			if st.get_chain_count() >= 4:
				arena.play_chime()
				_sub = SubPhase.UNLEASH_AND_BOOM
				_delay = 0.65
				return

			if p.form == Player.Form.WARRIOR:
				arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "SPACE", "WIZARD", COL_CYAN)
				return

			var next_e: Enemy = arena.find_nearest_unlinked(alive, st.anchors)
			if next_e != null:
				arena.world_cue.add_badge(next_e.global_position + Vector2(0, -30), "LMB", "LINK", COL_CYAN)
			return

		if alive.is_empty():
			arena.tut_hud.show_stamp("x4 CHAIN!", COL_GOLD, 1.25)
			_sub = SubPhase.CELEBRATE
			_t = 0.0
			return

		if p.form == Player.Form.WIZARD:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -30), "SPACE", "", COL_CRIMSON)
		else:
			var closest: Enemy = arena.find_closest_enemy(alive, p.global_position)
			if closest != null:
				arena.world_cue.add_badge(closest.global_position + Vector2(0, -32), "LMB", "SLASH", COL_GOLD)


# ---------- 8. Room 1 Gate Opens -> Walk Into Room 2 (Mist Hazard Chamber) ----------

class EnterMistRoomStep extends TutorialStepScript:
	var _delay: float = 0.35

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		arena.player.heal_full()
		arena.player.drain_darkness(100.0)
		arena.unlock_room1_gate()
		_delay = 0.35

	func tick(arena: Node, delta: float) -> void:
		if _delay > 0.0:
			_delay -= delta
			return

		var p: Player = arena.player
		var trig_x: float = arena.room2_trigger_x()
		var body_ok: bool = (not p.has_frozen_mage()) or p.get_frozen_mage_pos().x >= trig_x - 8.0
		if p.global_position.x >= trig_x and body_ok:
			completed = true
			return

		var door_pos: Vector2 = arena.corridor1_entry_pos()
		if p.global_position.x < door_pos.x + 12.0:
			arena.world_cue.add_badge(door_pos + Vector2(0, -32), "", "NEXT ROOM", COL_EMERALD)
			if p.global_position.distance_to(door_pos) > 36.0:
				arena.world_cue.add_flow_arrow(p.global_position + Vector2(12, -8), door_pos + Vector2(-12, -4), COL_EMERALD)


# ---------- 9. Room 2: Seething Woe & Transparent White Mist Hazard ----------

class MistHazardStep extends TutorialStepScript:
	enum SubPhase { SEE_WOE, SWELL_AND_BURST, SHOW_MIST_BEAT, CROSS_TO_ROOM3 }

	var _sub: SubPhase = SubPhase.SEE_WOE
	var _woe: SeethingWoe = null
	var _mist_pos: Vector2 = Vector2.ZERO
	var _t: float = 0.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.clear_stage_entities()
		_sub = SubPhase.SEE_WOE
		_t = 0.0
		_mist_pos = arena.room2_center()
		_woe = arena.spawn_tutorial_woe(_mist_pos) as SeethingWoe

	func tick(arena: Node, delta: float) -> void:
		_t += delta
		var p: Player = arena.player

		# Guarantee the tutorial Seething Woe cannot be killed before it bursts into mist!
		if _woe != null and is_instance_valid(_woe) and not _woe.dead and _woe.health < 4:
			_woe.health = 6

		match _sub:
			SubPhase.SEE_WOE:
				if _woe == null or not is_instance_valid(_woe) or not _woe.is_alive():
					_sub = SubPhase.SHOW_MIST_BEAT
					_t = 0.0
					return
				_mist_pos = _woe.global_position
				# Hold stationary briefly so the player clearly sees the Seething Woe before it swells
				_woe._spawn_grace = 0.25
				arena.world_cue.add_badge(_woe.global_position + Vector2(0, -30), "", "BURSTS INTO MIST", COL_SOUL)
				if _t >= 1.15 or p.global_position.distance_to(_mist_pos) <= 56.0:
					_woe._spawn_grace = 0.0
					_woe.force_swell(1.0)
					_sub = SubPhase.SWELL_AND_BURST
					_t = 0.0

			SubPhase.SWELL_AND_BURST:
				if _woe == null or not is_instance_valid(_woe) or not _woe.is_alive():
					_sub = SubPhase.SHOW_MIST_BEAT
					_t = 0.0
					return
				_mist_pos = _woe.global_position
				arena.world_cue.add_badge(_woe.global_position + Vector2(0, -30), "", "BURSTING!", COL_CRIMSON)

			SubPhase.SHOW_MIST_BEAT:
				arena.world_cue.add_badge(_mist_pos + Vector2(0, -32), "", "MIST HURTS — AVOID", COL_CRIMSON)
				if _t >= 1.55:
					arena.unlock_room2_east_gate()
					arena.set_bottom_hud_visible(true)
					_sub = SubPhase.CROSS_TO_ROOM3
					_t = 0.0

			SubPhase.CROSS_TO_ROOM3:
				# Entering the long Corridor 2 hands off cleanly to SoulOrbCorridorStep
				if p.global_position.x >= arena.corridor2_trigger_x():
					completed = true
					return

				var door_pos: Vector2 = arena.corridor2_entry_pos()
				if p.global_position.x < door_pos.x + 12.0:
					arena.world_cue.add_badge(door_pos + Vector2(0, -32), "", "NEXT ROOM", COL_EMERALD)
				if _t < 10.5 and p.global_position.distance_to(_mist_pos) <= 74.0:
					arena.world_cue.add_badge(_mist_pos + Vector2(0, -32), "", "AVOID MIST", COL_CRIMSON)


# ---------- 10. Long Corridor: Try [C] Soul Orb Flight (Auto-Returns on Time or Enemies!) ----------

class SoulOrbCorridorStep extends TutorialStepScript:
	var _used_orb: bool = false
	var _info_timer: float = 0.0
	var _returned_shown: bool = false

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.tut_hud.clear_screen_note()
		if arena.player.hollow_souls < 2:
			arena.player.add_hollow_souls(2 - arena.player.hollow_souls)
		_used_orb = arena.player.is_soul_orb
		_info_timer = 0.0
		_returned_shown = false
		if _used_orb:
			arena.unlock_corridor2_orb_barrier()
			_info_timer = 4.5

	func exit(arena: Node) -> void:
		arena.tut_hud.clear_screen_note()

	func tick(arena: Node, delta: float) -> void:
		var p: Player = arena.player

		# Guarantee enough Souls if player toggles orb multiple times in the corridor
		if not p.is_soul_orb and p.hollow_souls < 1:
			p.add_hollow_souls(1)

		if not _used_orb and p.is_soul_orb:
			_used_orb = true
			_info_timer = 4.5
			arena.play_chime()
			arena.unlock_corridor2_orb_barrier()

		if _used_orb:
			var trig_x: float = arena.room3_trigger_x()
			var body_ok: bool = (not p.has_frozen_mage()) or p.get_frozen_mage_pos().x >= trig_x - 8.0
			if p.global_position.x >= trig_x and body_ok:
				completed = true
				return

			if p.is_soul_orb:
				arena.tut_hud.set_screen_note("ENDS ON TIME OR ENEMIES", COL_CYAN)
			else:
				if not _returned_shown:
					_returned_shown = true
					_info_timer = 2.2
				if _info_timer > 0.0:
					_info_timer -= delta
					arena.tut_hud.set_screen_note("TIME UP — AUTO RETURNED", COL_SOUL)
				else:
					arena.tut_hud.clear_screen_note()
					var end_pos: Vector2 = arena.room3_gate_pos()
					if p.global_position.x < end_pos.x:
						arena.world_cue.add_badge(end_pos + Vector2(0, -32), "", "NEXT ROOM", COL_EMERALD)
			return

		arena.tut_hud.clear_screen_note()
		# Prompt the player to activate Soul Orb flight (Wizard-only)
		if p.form == Player.Form.WARRIOR:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "SPACE", "WIZARD", COL_CYAN)
		else:
			arena.world_cue.add_badge(p.global_position + Vector2(0, -32), "C", "SOUL ORB", COL_CYAN)


# ---------- 11. Room 3 Locked Combat (Slam Gate -> Defeat All 6 to Unlock Room & Portal!) ----------

class FreeRoamSwarmStep extends TutorialStepScript:
	var _delay: float = 0.75
	var _celebrate_t: float = -1.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.clear_stage_entities()
		arena.player.heal_full()
		arena.lock_room3_gate()
		arena.spawn_room3_swarm()
		arena.tut_hud.show_stamp("CLEAR ROOM TO UNLOCK", COL_CRIMSON, 1.55)
		_delay = 0.75
		_celebrate_t = -1.0

	func exit(arena: Node) -> void:
		arena.tut_hud.set_timer_callout(false)

	func tick(arena: Node, delta: float) -> void:
		arena.enforce_room3_enemy_bounds()

		if _celebrate_t >= 0.0:
			_celebrate_t -= delta
			if _celebrate_t <= 0.0:
				completed = true
			return

		if _delay > 0.0:
			_delay -= delta
			return

		if arena.living_enemies().is_empty():
			arena.tut_hud.set_timer_callout(false)
			arena.tut_hud.show_stamp("SWARM CLEARED!", COL_EMERALD, 1.1)
			_celebrate_t = 0.95
			return

		var p: Player = arena.player
		if p.form == Player.Form.WARRIOR and p.get_warrior_time_left() <= 2.3:
			arena.tut_hud.set_timer_callout(true, "[SPACE] RECALL!")
		else:
			arena.tut_hud.set_timer_callout(false)

		var gate_pos: Vector2 = arena.room3_gate_pos()
		if p.global_position.distance_to(gate_pos) <= 58.0:
			arena.world_cue.add_badge(gate_pos + Vector2(18, -32), "", "DEFEAT ALL FOES", COL_CRIMSON)

	func on_betrayed(arena: Node) -> void:
		arena.tut_hud.show_stamp("BETRAYED!", COL_CRIMSON, 1.3)


# ---------- 12. Room 3 Mini-Boss (Large Pale Warden -> Boss Bar -> Drops Core & Unlocks Merchant Room!) ----------

class MiniBossStep extends TutorialStepScript:
	const BOSS_TITLE: String = "BARON PALE, LORD OF NOTHING"
	var _boss: Enemy = null
	var _boss_pos: Vector2 = Vector2.ZERO
	var _delay: float = 0.65
	var _celebrate_t: float = -1.0

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.player.heal_full()
		_boss = arena.spawn_tutorial_miniboss()
		_boss_pos = _boss.global_position
		if arena.hud != null:
			arena.hud.show_boss_bar(BOSS_TITLE, _boss.health, _boss.max_health)
		arena.tut_hud.show_stamp("FLOOR WARDEN!", COL_CRIMSON, 1.45)
		_delay = 0.65
		_celebrate_t = -1.0

	func exit(arena: Node) -> void:
		arena.tut_hud.set_timer_callout(false)
		if arena.hud != null:
			arena.hud.hide_boss_bar()

	func tick(arena: Node, delta: float) -> void:
		arena.enforce_room3_enemy_bounds()

		if _celebrate_t >= 0.0:
			_celebrate_t -= delta
			if _celebrate_t <= 0.0:
				completed = true
			return

		if _boss != null and is_instance_valid(_boss) and _boss.is_alive():
			_boss_pos = _boss.global_position
			if arena.hud != null:
				arena.hud.update_boss_bar(_boss.health, _boss.max_health)
			if _delay > 0.0:
				_delay -= delta
				return
			var p: Player = arena.player
			if p.form == Player.Form.WARRIOR and p.get_warrior_time_left() <= 2.3:
				arena.tut_hud.set_timer_callout(true, "[SPACE] RECALL!")
			else:
				arena.tut_hud.set_timer_callout(false)
			return

		# Mini-Boss defeated! Drop Gold + Boss Core and unlock Room 4 (Merchant Room)!
		if arena.hud != null:
			arena.hud.hide_boss_bar()
		arena.tut_hud.set_timer_callout(false)
		GoldCoin.burst(arena.content, _boss_pos, 26, 6)
		HollowDrop.burst(arena.content, _boss_pos + Vector2(0, -6), HollowDrop.Kind.BOSS_CORE, 1, 1, "baron_pale_core", "Baron Pale Core")
		arena.unlock_room3_gate()
		arena.unlock_room3_east_gate()
		arena.play_chime()
		arena.tut_hud.show_stamp("BOSS DEFEATED!", COL_GOLD, 1.45)
		_celebrate_t = 1.35

	func on_betrayed(arena: Node) -> void:
		arena.tut_hud.show_stamp("BETRAYED!", COL_CRIMSON, 1.3)


# ---------- 13. Room 4 Merchant Room (Walk East -> [E] Open Shop -> Buy Spell/Upgrade -> Close) ----------

class MerchantIntroStep extends TutorialStepScript:
	enum SubPhase { ENTER_ROOM, OPEN_SHOP, BUY_ITEM, CLOSE_SHOP, DONE_BEAT }

	var _sub: SubPhase = SubPhase.ENTER_ROOM
	var _t: float = 0.0
	var _merchant: DungeonMerchant = null
	var _start_sig: int = 0
	var _bought_chime: bool = false

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.tut_hud.clear_screen_note()
		_merchant = arena.spawn_tutorial_merchant()
		_sub = SubPhase.ENTER_ROOM
		_t = 0.0
		_bought_chime = false
		_start_sig = _shop_signature(arena)

	func exit(arena: Node) -> void:
		arena.tut_hud.clear_screen_note()

	func _shop_signature(arena: Node) -> int:
		var p: Player = arena.player
		if p == null or p.hollow_skills == null or p.hollow_skills.grimoire == null:
			return 0
		var g: GrimoireState = p.hollow_skills.grimoire
		var sig: int = 0
		for page: Dictionary in GrimoireState.PAGES:
			var pid: String = String(page["id"])
			if g.is_unlocked(pid):
				sig += 10 + g.get_spell_level(pid)
		return sig

	func _ensure_shop_funds(arena: Node) -> void:
		var p: Player = arena.player
		if p == null:
			return
		if p.gold < 30:
			p.set_gold(30)
		if p.hollow_shards < 4:
			p.add_hollow_shards(4 - p.hollow_shards)

	func _has_bought(arena: Node) -> bool:
		return _shop_signature(arena) > _start_sig

	func tick(arena: Node, delta: float) -> void:
		if arena.player.form == Player.Form.WARRIOR:
			arena.player.darkness = minf(arena.player.darkness, 40.0)

		if _sub == SubPhase.DONE_BEAT:
			_t += delta
			if _t >= 0.95:
				completed = true
			return

		# Anti-softlock if player attacked the peaceful merchant twice and made him vanish
		if _merchant == null or not is_instance_valid(_merchant):
			arena.tut_hud.clear_screen_note()
			arena.tut_hud.show_stamp("HE VANISHED!", COL_SOUL, 1.3)
			_sub = SubPhase.DONE_BEAT
			_t = 0.0
			return

		var p: Player = arena.player
		if _sub == SubPhase.ENTER_ROOM:
			if p.global_position.x >= arena.room4_trigger_x():
				_ensure_shop_funds(arena)
				_start_sig = _shop_signature(arena)
				arena.play_chime()
				_sub = SubPhase.OPEN_SHOP
				return
			arena.world_cue.add_badge(arena.corridor3_entry_pos() + Vector2(0, -32), "", "MERCHANT ROOM", COL_GOLD)
			return

		# Completed purchase and closed shop -> celebrate and move to Portal!
		if _sub == SubPhase.CLOSE_SHOP or _has_bought(arena):
			arena.tut_hud.clear_screen_note()
			arena.play_chime()
			arena.tut_hud.show_stamp("SPELL ACQUIRED!", COL_GOLD, 1.25)
			_sub = SubPhase.DONE_BEAT
			_t = 0.0
			return

		# Ensure funds & prompt [E] on the Dungeon Merchant
		_ensure_shop_funds(arena)
		arena.tut_hud.clear_screen_note()
		var in_dialogue: bool = arena.hud != null and arena.hud.dialogue_ui != null and arena.hud.dialogue_ui.is_open
		if not in_dialogue:
			arena.world_cue.add_badge(_merchant.global_position + Vector2(0, -40), "E", "MERCHANT", COL_GOLD)

	func tick_paused(arena: Node, _delta: float) -> void:
		if arena.hud == null or arena.hud.merchant_ui == null or not arena.hud.merchant_ui.is_open:
			return
		if _has_bought(arena):
			if not _bought_chime:
				_bought_chime = true
				arena.play_chime()
			_sub = SubPhase.CLOSE_SHOP
			arena.tut_hud.set_screen_note("PURCHASED! PRESS [ESC] TO CLOSE", COL_EMERALD)
		else:
			_sub = SubPhase.BUY_ITEM
			arena.tut_hud.set_screen_note("SPEND GOLD & SHARDS  |  BUY ANY SPELL OR UPGRADE", COL_GOLD)


# ---------- 14. Portal Opens in Room 4 -> Enter Dungeon ----------

class PortalReadyStep extends TutorialStepScript:
	var _delay: float = 0.85

	func enter(arena: Node) -> void:
		super.enter(arena)
		arena.set_bottom_hud_visible(true)
		arena.clear_stage_entities()
		GameConfig.tutorial_completed = true
		GameConfig.first_chain_shown = true
		arena.player.heal_full()
		arena.player.drain_darkness(100.0)
		if arena.player.hollow_souls < 2:
			arena.player.add_hollow_souls(2 - arena.player.hollow_souls)
		arena.open_exit_portal()
		arena.tut_hud.show_stamp("YOU'RE READY!", COL_EMERALD, 1.8)
		_delay = 0.85

	func tick(arena: Node, delta: float) -> void:
		if _delay > 0.0:
			_delay -= delta
			return
		var portal_node: Portal = arena.exit_portal
		if portal_node != null:
			arena.world_cue.add_badge(portal_node.global_position + Vector2(0, -56), "", "ENTER PORTAL", COL_EMERALD)
