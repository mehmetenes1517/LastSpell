class_name GameConfig
extends RefCounted
## Oyun geneli mod ayarları (TitleScreen -> Dungeon arası temiz veri köprüsü).

enum DungeonMode {
	FULL,  ## Tam zindan (15-20 oda / seviye)
	RUSH,  ## Hızlı / Brainrot mod (seviye başına sadece 1 savaş odası + Başlangıç + Portal/Boss)
}

static var dungeon_mode: DungeonMode = DungeonMode.FULL
