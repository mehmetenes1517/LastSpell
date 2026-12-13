class_name GameConfig
extends RefCounted
## Oyun geneli mod ayarları (TitleScreen -> Dungeon arası temiz veri köprüsü).

enum DungeonMode {
	FULL,        ## Tam zindan (15-20 oda / seviye)
	RUSH,        ## Hızlı / Brainrot mod (seviye başına sadece 1 savaş odası + Başlangıç + Portal/Boss)
	BOSS_DEBUG,  ## Debug: Doğrudan 5. Seviye Boss Odası + tüm yetenekler açık
}

enum BossChoice {
	RANDOM,      ## Randomly selects between The Unsevered and The Ardor
	UNSEVERED,
	ARDOR,
}

static var dungeon_mode: DungeonMode = DungeonMode.FULL
static var boss_choice: BossChoice = BossChoice.RANDOM
## True when returning from the Outer Village into the Wizard's House front door
static var house_spawn_at_door: bool = false
