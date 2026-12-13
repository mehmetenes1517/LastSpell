# Oakhaven (Town) – Known Issues

Scope: `scenes/village.tscn`, `scripts/village/*`, `Assets/Village/*`. Issues only, no fixes.
Method: static review of scenes, scripts and tile data. I did not run the game, so each visual item is marked **Confirmed** (proven by code or data) or **To verify** (suspected, check in the editor or in game).

---

## 1. No NPCs in the town (Confirmed)

- `village.tscn` has 7 `Npc_*` `Marker2D` nodes: innkeeper, blacksmith, elder, merchant_1, merchant_2, child, guard_gate. They are only editor markers.
- `village.gd` indexes them in `_index_npc_markers()` into `_npc_spawns`. **Nothing ever instantiates an NPC from them.** `get_npc_spawn()` has no caller outside the village script.
- There is no NPC scene, script or sprite. `scenes/village/props/` only holds `building_door.tscn` and `npc_spawn.tscn`.
- `npc_spawn.gd` draws its dot and arrow only when `Engine.is_editor_hint()`, so in game the markers are invisible.
- Patrol routes are never used. `square_loop` and `market_loop` are parsed into `_routes`, but no NPC walks them.
- Dialogue is never triggered in the town. `DialogueUI` and `HUD.show_dialogue()` exist, and so do `villager`, `elder` and `merchant` portraits and voice blips. No village NPC calls them.
- Story gap: Chapter 2 expects the guard, the town chief and townsfolk with trivial requests (broken pot handle, sick goat, ripped pants). None of them exist.

## 2. No town merchant or shops (Confirmed)

- `Npc_Merchant1` and `Npc_Merchant2` are markers only (see 1). No shop UI is connected to them.
- `merchant_ui.gd` and `dungeon_merchant.gd` are used only by the dungeon.
- The inn and smithy doors only show a locked message. No shop has an interior or a stall, even though the design describes "useful shops" around a makeshift fountain.
- The design's town square fountain is missing. The `ObjectsLayer` content around the centre is unconfirmed (see 4).

## 3. Buildings are inert (Confirmed)

| Door | Result |
|---|---|
| `WizardCottageDoor` | Works, goes to `wizard_house.tscn` |
| `InnDoor` | "barred from within. Locked." |
| `SmithyDoor` | "shutters are bolted. Locked." |
| `HouseNEDoor` | `locked_message` left at the default `"Locked."` |
| `HouseSWDoor` | `locked_message` left at the default `"Locked."` |
| `NoticeBoardSpot` | One-line text, no board visual or interaction hint |
| `CapitalGateSpot` | Sealed message only |

- Only one door has a `target_scene`. There are no interior scenes for any other building.
- The doors are plain `Area2D` triggers. There is no "Press E" prompt, highlight or sound.
- Beyond the wizard cottage, the town has no gameplay or content to interact with.

## 4. Visual bugs and likely causes

1. **Premade buildings painted as 1×1 tiles (To verify).** `BuildingsLayer` has 318 cells, all from source 3 (`premade_buildings_demo.png`, a 512×512 sheet). The tileset is `village_tileset_1x1.tres`. Roofs and walls may be misassembled, with seams, missing pieces or mismatched tiles.
2. **Y-sort and depth (To verify).** Only some tiles define `y_sort_origin`, such as 38, 22 and 6 on the object tiles, and the others default to 0. Overlap with the player may be wrong, so the player could walk in front of or behind roofs and trees incorrectly.
   - `GroundLayer` is parented to the `Village` root while the other layers sit under `World`.
   - The layers use mixed `z_index` values: `GroundLayer` −5, the light overlay +10 and the ambient particles +25.
3. **Collision gaps (To verify).** Physics polygons exist only on some object tiles, such as the 10×10 polygon on tile `1:2`. Building walls and clutter may have no collision, so the player could walk through houses or get stuck on partial shapes.
4. **Window and lamp glow mismatch (To verify).** `_build_tile_lights()` places glows by hard-coded atlas coordinates, e.g. `(3,8)`, `(4,5)`, `(2,17)`, `(11,8)` and `(2,2)`. They only match if the right tiles were painted. Glows may float over nothing or be missing on actual windows.
   - The wizard-ward cyan tint uses a 115 px radius around the cottage door. Neighbouring lamps and windows get cyan too.
   - Light colour is applied with a plain additive-style `draw_texture_rect`, not `Light2D`. It will not follow tile occlusion.
5. **Tile data outside the playable map (Confirmed, effect to verify).** The map is 1024×704 px (64×44 tiles at 16 px) and the camera limits and `MapBounds` use it. The layers hold tiles far outside it:

   | Layer | Cells | x range | y range |
   |---|---|---|---|
   | `GroundLayer` | 5632 | −12 to 75 | −10 to 53 |
   | `ForestBackLayer` | 2116 | −10 to 73 | −8 to 52 |
   | `ObjectsLayer` | 2546 | −8 to 75 | −6 to 54 |

   This is a lot of off-screen work and clutter. At the camera edges, the `Background` `ColorRect` (dark green) can show where the camera limits and the tiles disagree.
6. **Object clutter (To verify).** `ObjectsLayer` has 2546 cells for a 64×44 map, so trees and bushes may be dense. They could hide the town layout, door and spawn positions, and paths.
7. **Lighting and tint (To verify).** The `CanvasModulate` is `(0.84, 0.85, 0.92)`. Sunny daytime art from the pack gets a cold grey wash, and the town may look flat or washed out. The tone is also not yet "helplessness and dread" (see section 6).
8. **Placeholder-feeling ambience (To verify).** `village_ambient.gd` draws fireflies and leaves with `_draw()`, and those look cartoonish next to the pixel art. There is no village SFX or music hookup. The footsteps (stone or dirt) are the only audio.
9. **Marker and door placement (To verify).** `NoticeBoardSpot` at (504, 344) is close to `Npc_Elder` at (520, 364.8) and the `square_loop` path. The door areas may sit on top of tile clutter, and they may not line up with the painted building doors.
10. **Wizard-house exit position (To verify).** `house_spawn_at_door` only handles entering. Check where the player lands when returning from the house, because `Player` is placed at (222, 324) and the cottage door is at (222, 302).

## 5. Missing "interactive town" feel

- There is no ambient life: no walking NPCs, animals (goat, chickens), people at stalls or smoke from chimneys.
- The map has no fountain landmark. The town centre is not clearly readable as a square.
- There are no quests or "trivial request" tasks, so the player cannot do what the story says the Old Wizard spends his days doing.
- There are no pre-dungeon prep services: buying, upgrading or hints.
- There is no town music and no day or night cycle.
- There is no minimap or quest marker. `hud.minimap` is simply hidden in the village.
- `locked_message` text is shown through the HUD only. No portraits or speaker names are used for the guard, chief or notice board.

## 6. Tone gap

The brief says the game "needs to feel helplessness and dread". Right now the town is a bright, quiet, empty tileset with firefly particles. Missing pieces:

- Townsfolk who rely on the wizard but cannot help with the real problem.
- Boarded doors, curfew signs, and people who fall silent when Overn is near.
- Contrast between the cheerful square and the Hollow-side effects.

## 7. Suggested checks before any fix

1. Run `scenes/village.tscn` alone and screenshot it, to turn the "To verify" items above into confirmed ones.
2. Toggle each layer's visibility in the editor to find which layer breaks the look: buildings, objects or forest.
3. Turn on Debug → Visible Collision Shapes to check walls and clutter.
4. Check where the doors, NPC markers and notice board sit relative to the painted buildings.
