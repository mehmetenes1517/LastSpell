class_name GameConfig
extends RefCounted
## Oyun geneli mod ayarları (TitleScreen -> Dungeon arası temiz veri köprüsü).

enum DungeonMode {
	FULL,        ## Tam zindan (15-20 oda / seviye)
	RUSH,        ## Hızlı / Brainrot mod (seviye başına sadece 1 savaş odası + Başlangıç + Portal/Boss)
	BOSS_DEBUG,  ## Debug: Doğrudan 5. Seviye Boss Odası (Kopmamışlar) + tüm yetenekler açık
}

static var dungeon_mode: DungeonMode = DungeonMode.FULL
## True when returning from the Outer Village into the Wizard's House front door
static var house_spawn_at_door: bool = false
