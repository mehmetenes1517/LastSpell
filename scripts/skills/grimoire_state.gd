class_name GrimoireState
extends Node
## Yaşlı Büyücü'nün güncellenmiş Hollow Grimoire'ı (OOP yetenek ilerleme yöneticisi).
## Sayfalar seviyeler ilerledikçe otomatik açılır VEYA Zindan Tüccarı'ndan Altın + Hollow Parçası
## (+ gerekli Boss Çekirdeği; çekirdek HARCANMAZ, kalıcı kalır!) ile satın alınabilir.

signal page_unlocked(page_id: String, page_data: Dictionary)
signal changed()

## Sıralı Grimoire sayfaları (id -> metadata)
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
		"desc": "İki Hollow'u ruh bağıyla zincirler. Overn birine vurunca diğeri de hasar alır (kalkanı deler!)."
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
		"desc": "Ruh Bağı süresi +4 sn uzar, bağlı hedeflere Overn +1 ek hasar vurur ve Yozlaşma hızla iner."
	},
]

var _unlocked: Dictionary = {}   ## page_id -> true


func _ready() -> void:
	reset_to_start()


func reset_to_start() -> void:
	_unlocked.clear()
	_unlocked["soul_tether"] = true
	changed.emit()


func is_unlocked(page_id: String) -> bool:
	return _unlocked.get(page_id, false)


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
	changed.emit()
	if emit_banner:
		page_unlocked.emit(page_id, data)
	return true


## Yeni seviyeye geçildiğinde o seviyeye ait Grimoire sayfalarını açar
func unlock_for_level(level: int) -> Array[Dictionary]:
	var newly_unlocked: Array[Dictionary] = []
	for p: Dictionary in PAGES:
		if int(p["unlock_level"]) <= level and not is_unlocked(String(p["id"])):
			_unlocked[p["id"]] = true
			newly_unlocked.append(p)
			page_unlocked.emit(String(p["id"]), p)
	if not newly_unlocked.is_empty():
		changed.emit()
	return newly_unlocked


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


## Altın + Hollow Parçası harcar; gerekli Boss Çekirdeğini kontrol eder ama HARCAMAZ (kalıcı kalır!).
func try_buy_page(page_id: String, player: Player) -> bool:
	if not can_buy_page(page_id, player):
		return false
	var data: Dictionary = get_page(page_id)
	var gold_cost: int = int(data.get("cost", 0))
	var shard_cost: int = int(data.get("shard_cost", 0))
	player.set_gold(player.gold - gold_cost)
	player.spend_hollow_shards(shard_cost)
	# Not: required_core bilerek harcanmaz — Boss Çekirdeği oyuncuda kalır!
	return unlock_page(page_id, true)
