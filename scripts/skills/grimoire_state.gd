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
		"title": "Ruh Bağı",
		"side": "wizard",
		"key": "LMB",
		"unlock_level": 1,
		"cost": 0,
		"shard_cost": 0,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "+1.5 sn süre, +14 menzil (Lv2+: Keskin Zincir aktif!)",
		"desc": "Hollow'ları ruh zinciriyle birbirine bağlar. Overn birine vurunca tüm zincir domino gibi patlar!"
	},
	{
		"id": "razor_chain",
		"title": "Keskin Zincir",
		"side": "wizard",
		"key": "PASİF",
		"unlock_level": 2,
		"cost": 18,
		"shard_cost": 2,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": false,
		"desc": "Ruh Bağı çizgisinden geçen düşmanlar parlak zincir tarafından biçilerek sürekli hasar alır!"
	},
	{
		"id": "hollow_husk",
		"title": "Ruh Kabuğu",
		"side": "wizard",
		"key": "RMB / Q",
		"unlock_level": 2,
		"cost": 15,
		"shard_cost": 2,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.6 sn bekleme, +0.8 sn yem süresi, daha geniş çekim alanı",
		"desc": "Titreyen bir ruh kabuğu bırakır. Hollow'ları tek noktaya toplayıp Overn kombosu kurar."
	},
	{
		"id": "blade_bound",
		"title": "Kılıç Bağı",
		"side": "overn",
		"key": "RMB / Q",
		"unlock_level": 2,
		"cost": 20,
		"shard_cost": 3,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.4 sn bekleme, +14 fırlatma menzili (Lv3 & Lv5: +1 hasar)",
		"desc": "Overn kargısını fırlatır; 2. basışta çizgi boyunca atılarak arkadan biçer."
	},
	{
		"id": "reaper_whirl",
		"title": "Kargı Girdabı",
		"side": "overn",
		"key": "F",
		"unlock_level": 3,
		"cost": 30,
		"shard_cost": 4,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": true,
		"upgrade_desc": "-0.4 sn bekleme, +5 alan yarıçapı (Lv3 & Lv5: +1 hasar)",
		"desc": "Overn 360° alan etkili kargı savurur. Ruh Bağı ile birleşince tüm odayı parçalar!"
	},
	{
		"id": "tether_shatter",
		"title": "Bağ Patlaması",
		"side": "wizard",
		"key": "PASİF",
		"unlock_level": 4,
		"cost": 35,
		"shard_cost": 5,
		"required_core": "",
		"required_core_name": "",
		"upgradeable": false,
		"desc": "Bağlı bir düşman öldüğünde çevresine soluk ruh şok dalgası patlatır."
	},
	{
		"id": "unsevered_resonance",
		"title": "Kopmamış Yankı",
		"side": "overn",
		"key": "PASİF",
		"unlock_level": 99,
		"cost": 40,
		"shard_cost": 6,
		"required_core": "unsevered_core",
		"required_core_name": "Unsevered Core",
		"upgradeable": false,
		"desc": "Ruh Bağı süresi +4 sn uzar, bağlı hedeflere Overn +1 ek hasar vurur ve Yozlaşma hızla iner."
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
