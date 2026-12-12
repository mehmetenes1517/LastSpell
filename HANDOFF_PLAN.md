# LastSpell — Session Handoff & Next Sprint Plan

**Jam:** Kingdom Jam 2026 (Dec 11–13; dev freeze **Sun Dec 13 17:30**, submission **18:30**).
**Theme:** **"The Bond"** · **Core Emotion (Yoko Taro's Principle):** Dread & Helplessness.
**5-Second Pitch / Tagline:** *"You can't kill them. Your curse can."*
**Project Path:** `/home/lolil/Desktop/Kingdom Jam/LastSpell`
**GitHub Remote:** `https://github.com/mehmetenes1517/LastSpell` (`main`, auth stored locally in `~/.git-credentials` — **NEVER commit/leak PAT**).
**Godot Runner:** `/media/F/Godot/Godot_v4.8-stable_linux.x86_64` (480×270 base, integer scale, GL Compatibility / WebGL-ready).
**Asset Drop Folder (Asset Maker):** `/home/lolil/.gemini/antigravity/scratch/hollow-side-assets/ready_to_drop/Assets/`

---

## 1. Non-Negotiable Rules & Constraints
- **User ALWAYS tests before `git push`:** Never push without explicit permission. When committing, restore Godot 4.8 formatting churn on `project.godot` and untouched `*.import` files (`git checkout -- project.godot "*.import"` before staging real files) to stay compatible with teammate's Godot 4.7.
- **100% English UI:** Zero Turkish strings in any visible UI, menu, HUD, or lore popup.
- **Respect OOP & Teammate's Architecture:** Strictly typed GDScript, modular/signal-decoupled classes, keep `addons/room_forge/` and `generated_rooms/` intact.
- **Mist Rule:** Only combat explosion mist (`seething_woe_mist_sheet_128x32.png`) — **NO** ambient floor mist or fog overlays.
- **No big center-screen tutorial text walls:** Communicate visually + short crisp badges.

---

## 2. Current Repo State (`HEAD: 5d00dc8`)
- **Already Pushed (`5d00dc8`):**
  - 100% English UI + pixel-art `title_logo_240x56.png` + tagline + Wizard's House hub (`scenes/wizard_house.tscn`).
  - Multi-link N-enemy domino chain cascade (`SoulTetherSkill`) + `xN CHAIN` pixel counter (`ChainComboUI`, `combo_digits_132x16.png`, `combo_chain_label_56x16.png`) + Razor Chain passive (`razor_chain`).
  - Violent Rip-Out (`blood-nova.png`) & Violent Yank-Back (`grapple-snap.png`) with Close-Call Snap-Recall shock.
  - Corruption Overdrive (`55%–99%`: Overn grows `1.0×→1.28×`, crimson tint, `berserk.png` aura, `blood-slash.png`, `+1` dmg, `+22%` speed, `wizard_overn_bond_corrupted_32x8.png`, `corruption_veins_320x180.png`) + **100% Corruption Betrayal** (Overn turns and slashes the frozen Wizard).
  - Body-in-Danger visual tension (`danger_cracks_320x180.png`, rising heartbeat, `danger-exclamation.png`).
  - 3-Phase Boss (`UnseveredBoss`, wall-cut synced `unsevered_shockwave_sheet.png`, `boss-roar-wave.png`, rotating Soul Barrage, post-boss `DungeonMerchant` room).
  - 2 Bond Mini-Puzzles (`BondPuzzle`: Obelisk Seal + Frozen Body Pressure Plate), pixel enemy hearts (`enemy_heart_16x8.png`), varied wall/torch/banner/decal decors, out-of-combat 0-stamina sprint/dash.
- **Uncommitted Local Changes Ready to Test & Push:**
  - Blood-red & gold `44×44` Overn (`Assets/Animations/warrior_44.png`, updated `warrior_32.png`, `warrior_frames.tres`, `scenes/player.tscn` offset `-21`).
  - Lighter moonlit floor & wall variations (`walls_floor.png`, `dungeon_wall_variations_sheet.png`).
  - Locked-room bounds softlock fix (`scripts/dungeon/dungeon.gd` `_enforce_locked_room_bounds()` + `scripts/enemies/seething_woe.gd` `remove_from_group("enemy")` on burst).

---

## 3. Priority Sprint Backlog (Exact Specs)

### A. Quick Fixes & Tuning (Do First — ~5 mins)
1. **Fix `BondPuzzle` Solved State Visual Bug** (`scripts/dungeon/bond_puzzle.gd`):
   - **Bug:** After breaking the powered shrine/obelisk, the pressure plate stays pressed (`frame 1`) and the cyan power line stays glowing (`_plate_pressed or solved` in `_draw()`).
   - **Fix:** When `solved == true`, power DOWN cleanly — stop drawing the active glowing line (draw faint dimmed/broken stone or omit line) and render the pressure plate unpressed/spent (`frame 0`, darkened `Color(0.55, 0.58, 0.65)`).
2. **Increase Monster Count Slightly** (`scripts/dungeon/dungeon.gd`):
   - Bump `enemy_density` / room `count` (`+1` to `+2` monsters in `ARENA`, `HALL`, `ELITE`, `PASSAGE`, and `RUSH` mode `count = maxi(count, 4)`) so rooms feel lively and give meatier `x5–x8` domino chain setups!

### B. Core New Features (Step-by-Step, Test After Each)
3. **Polish Grimoire UI & Layout** (`scripts/ui/grimoire_ui.gd`):
   - Improve parchment book spacing, typography hierarchy, skill icon thumbnails (`icon_skill_*.png`) next to each spell, cleaner margins inside `grimoire_panel_224x160.png`, and clearer contrast between unlocked vs locked pages.
4. **Wizard Soul-Orb Flight Form (Out-of-Combat Fast Traversal)** (`scripts/player.gd` + `scripts/hud.gd`):
   - **Rule:** Wizard can press a hotkey (e.g. `V` or hold `RMB` out of combat / dedicated key `[C]` or `[X]`) to transform into a fast glowing **Flying Soul Orb** (`speed ~175–190 px/s`, floating bob + cyan trail).
   - **Restrictions:**
     - **Blocked if enemies are nearby** (`has_enemies_nearby()` -> cannot transform; auto-reverts to Wizard immediately if entering a room with enemies!).
     - **Consumes `hollow_souls`** from inventory (e.g., `1 Soul` per activation or `1 Soul` per 3–4 seconds of flight) — gives Hollow Souls an exciting active traversal sink!
5. **Mini Skill Tree — Boss-Core Exclusive + Burning Bond Skill** (`scripts/skills/grimoire_state.gd`, `scripts/ui/merchant_ui.gd`, `scripts/ui/grimoire_ui.gd`, `scripts/frozen_mage.gd`):
   - **Economy Split:**
     - Regular spell unlocks & Lv 1→5 upgrades at Merchant **NO LONGER require Boss Cores** (Gold + Shards + Souls only!).
     - Add a **Boss-Core Skill Tree** (tab inside Grimoire or Merchant — 3–4 interconnected high-impact nodes unlocked strictly with permanent/spent **Boss Cores**):
       1. **Searing Bond (REQUIRED):** The active **Wizard ↔ Overn soul-bond strand** (`FrozenMage` ↔ `Player`) continuously **slices & burns any enemy touching/crossing the bond line** (`Geometry2D.get_closest_point_to_segment`, `1–2 dmg / 0.35s` + crimson-cyan sparks)!
       2. **Echoing Sever:** Domino chain finale pops trigger a second wider shockwave + `+2` finale dmg.
       3. **Unbroken Vessel:** Frozen Wizard takes 50% reduced damage / gains a brief shield on Rip-Out.
6. **Second Dungeon 1 Boss (Random Boss Pool on Floor 5)** (`scripts/enemies/` + `scripts/dungeon/dungeon.gd`):
   - Create a 2nd distinct Hollow Side Boss (e.g., **The Hollow Warden / The Severed Bell / The Weeping Choir** — **mobile/stalking contrast** to the stationary `UnseveredBoss`, e.g., dashes between pillars, drags spectral chains, drops its own Boss Core!).
   - On Floor 5 (`BOSS` room), randomly choose between `UnseveredBoss` and Boss #2 (and let `BOSS ARENA` button either randomize or cycle both!).
7. **10–15 Second Atmospheric Intro Cutscene** (`scenes/intro_cutscene.tscn` + `scripts/ui/intro_cutscene.gd`):
   - Plays once when clicking `PLAY` / `RUSH` (skippable anytime with `SPACE` / `ESC` / click).
   - **Yoko Taro tone (3–4 tight visual cards with slow fades, ~3.5s each = 12–14s total):**
     1. *"For ages, the Old Wizard served the Crown — reduced to trivial errands."*
     2. *"In a border town basement, a routine ward cracked open the Hollow Side."*
     3. *"A ruthless warrior soul — Overn — fused into his flesh."*
     4. *"His old magic is dead here. To sever the bond, he must survive the curse."* → fades smoothly into Wizard's House / Dungeon!

### C. Remaining Polish & Trailer Capture Toolkit
8. **Hidden Trailer Capture Mode (`F1`–`F6`)** (for the 60–75s jury/customer video):
   - `F1`: Hide/Show HUD · `F2`: Spawn 20–25 Enemy Horde · `F3`: Slow-Mo toggle (`0.35×`, keep `GameCamera.base_time_scale`) · `F4`: Invincibility toggle · `F5`: Jump to `95%` Corruption + Lethal 100% Betrayal toggle (*"Overn kills the Old Man"*) · `F6`: Auto-Chain all visible enemies (`soul_tether.chain_all_in_room()` already exists!).
   - Optional: Old Wizard subtle cold breath particles while idle/frozen.
9. **Difficulty Selector (`EASY / NORMAL / HARD`) + `[1]` Heal & `[2]` Purge Flasks:**
   - Flask icons ALREADY imported: `Assets/HUD/icon_flask_health_16x16.png` & `Assets/HUD/icon_flask_purge_16x16.png`.
   - Store difficulty in `GameConfig` (`EASY`: 8 HP, slower Corruption; `NORMAL`: 6 HP; `HARD`: 4 HP, faster Corruption, stronger Overdrive).

---

## 4. Asset Maker Request List (Send When Ready)
1. **Boss #2 Spritesheet (`boss2_sheet_256x128.png` or `192x128`, `64×64` frames):** Mobile grim-dark Hollow boss (e.g., tall chained hooded/horned Hollow executioner or floating weeping reliquary) — idle, walk/glide, telegraph/attack, death + its Boss Core drop icon (`boss2_core_sheet_96x24.png`).
2. **Wizard Flying Soul Orb (`wizard_orb_sheet_64x16.png` or `96x24`):** 4-frame glowing pale-cyan/blue ethereal soul orb with trailing wisps for out-of-combat flight.
3. **Skill Tree Icons (`24×24` each, matching existing `icon_skill_*.png` iron frame):**
   - `icon_tree_searing_bond.png` (blazing cyan+crimson bond slicing an enemy)
   - `icon_tree_echo_sever.png` (exploding chain link)
   - `icon_tree_vessel_ward.png` (glowing shield around wizard silhouette)
4. *(Optional)* **Intro Cutscene Vignette Art** (or we use crisp in-engine animated sprites + pixel art framing over dark moonlit backdrops).

---

## 5. Final Jam Submission Checklist (Sunday Dec 13, 17:30 Freeze / 18:30 Deadline)
- [ ] Export & test **WebGL (HTML5)** build for itch.io (`GL Compatibility`, no threading issues).
- [ ] Record 60fps 1080p **60–75s Gameplay Video** (0–5s hook: `x20+ CHAIN` domino cascade + Title/Tagline → clean loop → escalation/puzzles/boss → 100% Corruption betrayal → huge cascade closer).
- [ ] Prepare GDD, AI Usage Disclosure, External Resources list (CraftPix freebie attribution), final GitHub push.
