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
## True once the player finishes or skips the interactive tutorial
static var tutorial_completed: bool = false
## True once the player pulls off their first domino chain detonation in combat
static var first_chain_shown: bool = false
## True while running inside the dedicated TutorialArena scene
static var in_tutorial: bool = false
## True once the opening intro cutscene has played or been skipped
static var intro_seen: bool = false
