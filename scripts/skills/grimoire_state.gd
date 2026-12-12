class_name GrimoireState
extends Node
## Yaşlı Büyücü'nün güncellenmiş Hollow Grimoire'ı (OOP yetenek & yükseltme yöneticisi).
## - Yeni büyüler: Zindan Tüccarı'ndan Altın + Hollow Parçası (+ kalıcı Boss Çekirdeği) ile açılır.
## - Mevcut büyü yükseltmeleri (Lv 1 -> Maks Lv 5):
##   * Lv 1->2 ve Lv 2->3: Altın + 1 düşüş tipi (Hollow Parçası)
##   * Lv 3->4 ve Lv 4->5 (3. seviyeden sonra): Altın + 2 düşüş tipi (Hollow Parçası + Hollow Ruhu)

signal page_unlocked(page_id: String, page_data: Dictionary)
signal spell_upgraded(page_id: String, new_level: int)
signal changed()

const MAX_SPELL_LEVEL: int = 5

const PAGES: Array[Dictionary] = [
	{
		"id": "soul_tether",
		"title": "Soul Tether",
		"side": "wizard",
		"key": "LMB",
		"unlock_level": 1,
		"cost": 0,
		"shard_cost": 0,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "+1.5s duration, +14 range (Lv2+: enables Razor Chain!)",
		"desc": "Daisy-chain Hollows with glowing soul strands. Overn's strike detonates the entire chain in a domino cascade!"
	},
	{
		"id": "razor_chain",
		"title": "Razor Chain",
		"side": "wizard",
		"key": "PASSIVE",
		"unlock_level": 2,
		"cost": 18,
		"shard_cost": 2,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": false,
		"desc": "Enemies crossing your active Soul Tether strands are continuously sliced for damage!"
	},
	{
		"id": "hollow_husk",
		"title": "Hollow Husk",
		"side": "wizard",
		"key": "RMB / Q",
		"unlock_level": 2,
		"cost": 15,
		"shard_cost": 2,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.6s cooldown, +0.8s duration, wider lure radius",
		"desc": "Leave a trembling soul decoy that lures Hollows together for an Overn chain slaughter."
	},
	{
		"id": "blade_bound",
		"title": "Blade Bound",
		"side": "overn",
		"key": "RMB / Q",
		"unlock_level": 2,
		"cost": 20,
		"shard_cost": 3,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.4s cooldown, +14 throw range (Lv3 & Lv5: +1 dmg)",
		"desc": "Hurl Overn's halberd; press again to zip straight through every enemy along the chain."
	},
	{
		"id": "reaper_whirl",
		"title": "Reaper Whirl",
		"side": "overn",
		"key": "F",
		"unlock_level": 3,
		"cost": 30,
		"shard_cost": 4,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.4s cooldown, +5 cleave radius (Lv3 & Lv5: +1 dmg)",
		"desc": "Unleash a 360-degree crimson halberd cleave that tears through chained swarms."
	},
	{
		"id": "tether_shatter",
		"title": "Tether Shatter",
		"side": "wizard",
		"key": "PASSIVE",
		"unlock_level": 4,
		"cost": 35,
		"shard_cost": 5,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": false,
		"desc": "Chained enemies explode on death, blasting nearby Hollows with spectral shockwaves."
	},
	{
		"id": "unsevered_resonance",
		"title": "Unsevered Echo",
		"side": "overn",
		"key": "PASSIVE",
		"unlock_level": 99,
		"cost": 40,
		"shard_cost": 6,
		"required_core": "unsevered_core",
		"required_core_name": "Unsevered Core",
		"upgradeable": false,
		"desc": "+4s Soul Tether duration, +1 bonus damage on chained foes, and faster Corruption purge."
	},
]

var _unlocked: Dictionary = {}      ## page_id -> true
var _spell_levels: Dictionary = {}  ## page_id -> int (1..5)


func _ready() -> void:
	reset_to_start()


func reset_to_start() -> void:
	_unlocked.clear()
	_spell_levels.clear()
	_unlocked["soul_tether"] = true
	_spell_levels["soul_tether"] = 1
	changed.emit()


func is_unlocked(page_id: String) -> bool:
	return _unlocked.get(page_id, false)


func get_spell_level(page_id: String) -> int:
	if not is_unlocked(page_id):
		return 0
	return maxi(1, int(_spell_levels.get(page_id, 1)))


func get_page(page_id: String) -> Dictionary:
	for p: Dictionary in PAGES:
		if p["id"] == page_id:
			return p
	return {}


func unlock_page(page_id: String, emit_banner: bool = true) -> bool:
	if is_unlocked(page_id):
		return false
	var data: Dictionary = get_page(page_id)
	if data.is_empty():
		return false
	_unlocked[page_id] = true
	_spell_levels[page_id] = 1
	changed.emit()
	if emit_banner:
		page_unlocked.emit(page_id, data)
	return true


func unlock_for_level(level: int) -> Array[Dictionary]:
	var newly_unlocked: Array[Dictionary] = []
	for p: Dictionary in PAGES:
		var pid: String = String(p["id"])
		if int(p["unlock_level"]) <= level and not is_unlocked(pid):
			_unlocked[pid] = true
			_spell_levels[pid] = 1
			newly_unlocked.append(p)
			page_unlocked.emit(pid, p)
	if not newly_unlocked.is_empty():
		changed.emit()
	return newly_unlocked


# ---------- Yeni Büyü Satın Alma (Altın + Parça + kalıcı Boss Çekirdeği) ----------

func can_buy_page(page_id: String, player: Player) -> bool:
	if player == null or is_unlocked(page_id):
		return false
	var data: Dictionary = get_page(page_id)
	if data.is_empty():
		return false
	var gold_cost: int = int(data.get("cost", 0))
	var shard_cost: int = int(data.get("shard_cost", 0))
	var req_core: String = String(data.get("required_core", ""))
	if player.gold < gold_cost or player.hollow_shards < shard_cost:
		return false
	if req_core != "" and not player.has_boss_core(req_core):
		return false
	return true


func try_buy_page(page_id: String, player: Player) -> bool:
	if not can_buy_page(page_id, player):
		return false
	var data: Dictionary = get_page(page_id)
	player.set_gold(player.gold - int(data.get("cost", 0)))
	player.spend_hollow_shards(int(data.get("shard_cost", 0)))
	# Boss Çekirdeği harcanmaz, kalıcı kalır!
	return unlock_page(page_id, true)


# ---------- Mevcut Büyü Yükseltme (Lv 1..5) ----------
## Lore kuralı:
## - Lv 1->2, Lv 2->3: Altın + 1 düşüş tipi (Hollow Parçası)
## - Lv 3->4, Lv 4->5 (3. seviyeden sonra): Altın + 2 düşüş tipi (Hollow Parçası + Hollow Ruhu)

func get_upgrade_cost(page_id: String) -> Dictionary:
	var lvl: int = get_spell_level(page_id)
	if lvl <= 0 or lvl >= MAX_SPELL_LEVEL:
		return {}
	var next_lvl: int = lvl + 1
	var gold_cost: int = 10 + lvl * 10
	var shard_cost: int = 1 + lvl
	var soul_cost: int = (lvl - 2) if next_lvl > 3 else 0
	return {
		"next_level": next_lvl,
		"gold": gold_cost,
		"shards": shard_cost,
		"souls": soul_cost,
	}


func can_upgrade_spell(page_id: String, player: Player) -> bool:
	if player == null or not is_unlocked(page_id):
		return false
	var data: Dictionary = get_page(page_id)
	if data.is_empty() or not bool(data.get("upgradeable", false)):
		return false
	var cost: Dictionary = get_upgrade_cost(page_id)
	if cost.is_empty():
		return false
	return (
		player.gold >= int(cost["gold"])
		and player.hollow_shards >= int(cost["shards"])
		and player.hollow_souls >= int(cost["souls"])
	)


func try_upgrade_spell(page_id: String, player: Player) -> bool:
	if not can_upgrade_spell(page_id, player):
		return false
	var cost: Dictionary = get_upgrade_cost(page_id)
	player.set_gold(player.gold - int(cost["gold"]))
	player.spend_hollow_shards(int(cost["shards"]))
	var souls: int = int(cost["souls"])
	if souls > 0:
		player.spend_hollow_souls(souls)
	var new_lvl: int = int(cost["next_level"])
	_spell_levels[page_id] = new_lvl
	changed.emit()
	spell_upgraded.emit(page_id, new_lvl)
	return true
