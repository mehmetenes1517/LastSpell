# CraftPix Zindan Varlık Manifestosu (`p1` & `p2`)

| Paket/Dosya | Piksel Boyutu | 16x16 Izgara (Sütun×Satır) | Kaynak Notu | Animasyon (Kare / Hız) | Godot Kullanımı |
| --- | --- | --- | --- | --- | --- |
| `p1/Objects.png` | 384×144 | 24×9 | `Tiled_files/` (`PNG/`'den farklı) | Statik (—) | `Sprite2D (Region)` |
| `p1/Water_coasts_animation.png` | 464×512 | 29×32 | `Tiled_files/` (`PNG/`'den farklı) | 6 kare / 150 ms | `TileMapLayer` / `AnimatedSprite2D` |
| `p1/decorative_cracks_coasts_animation.png` | 304×400 | 19×25 | `Tiled_files/` (`PNG/`'den farklı) | 6 kare / 150 ms | `TileMapLayer` / `AnimatedSprite2D` |
| `p1/decorative_cracks_floor.png` | 128×240 | 8×15 | `PNG/` | Statik (—) | `TileMapLayer` / `Sprite2D (Region)` |
| `p1/decorative_cracks_walls.png` | 128×512 | 8×32 | `PNG/` | Statik (—) | `TileMapLayer` / `Sprite2D (Region)` |
| `p1/doors_lever_chest_animation.png` | 160×240 | 10×15 | `Tiled_files/` (`PNG/`'den farklı) | 8 kare (5 kare ping-pong) / 450–150 ms | `AnimatedSprite2D` |
| `p1/fire_animation.png` | 176×288 | 11×18 | `PNG/` | 6 kare / 150 ms | `AnimatedSprite2D` |
| `p1/fire_animation2.png` | 96×192 | 6×12 | `Tiled_files/` (`PNG/`'den farklı) | 3 kare / 150 ms | `AnimatedSprite2D` |
| `p1/trap_animation.png` | 208×496 | 13×31 | `Tiled_files/` (`PNG/`'den farklı) | 8 kare (5 kare ping-pong) / 450–150 ms | `AnimatedSprite2D` |
| `p1/walls_floor.png` | 272×464 | 17×29 | `Tiled_files/` (`PNG/`'den farklı) | Statik (—) | `TileMapLayer` |
| `p1/water_details_animation.png` | 592×1248 | 37×78 | Yalnızca `Tiled_files/` | 6 kare / 150 ms | `TileMapLayer` / `AnimatedSprite2D` |
| `p1/water_detilazation_v2.png` | 688×576 | 43×36 | `PNG/` | Statik (—) | `TileMapLayer` / `Sprite2D (Region)` |
| `p2/Arrow.png` | 592×192 | 37×12 | `PNG/` | 5 ve 12 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Bomb.png` | 576×48 | 36×3 | `PNG/` | 12 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Cannon_main.png` | 160×640 | 10×40 | `PNG/` | 10 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Cannon_restricted_size.png` | 448×384 | 28×24 | `PNG/` | 12 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Flasks_monsters.png` | 144×384 | 9×24 | `PNG/` | 6 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Guillotine.png` | 576×48 | 36×3 | `PNG/` | 12 kare / 150 ms | `AnimatedSprite2D` |
| `p2/Objects.png` | 384×368 | 24×23 | `PNG/` | Statik (—) | `Sprite2D (Region)` |
| `p2/Rotating_blades.png` | 48×192 | 3×12 | `PNG/` | 4 kare / 150 ms | `AnimatedSprite2D` |
| `p2/scull.png` | 96×144 | 6×9 | `PNG/` | 3 kare / 150 ms | `AnimatedSprite2D` |
| `p2/web.png` | 240×192 | 15×12 | `PNG/` | Statik (—) | `Sprite2D (Region)` |

## Özet
- **Renk Formatı:** 22 PNG dosyasının tamamı 8-bit RGBA (`color_type=6`) kanal yapısındadır.
- **Piksel Ölçeği:** Tüm atlaslar 16×16 piksel tabanlı karo ızgarası (`tile_size: 16`) üzerine kuruludur.
- **Görsel Uyum:** `p1` ve `p2` paketleri ortak 2.5D top-down perspektif ve uyumlu renk paleti paylaşır.
- **Derlenen Nesneler:** `asset_manifest.json` içinde toplam 63 seçilmiş nesne tanımlıdır; bunların 17'si animasyonludur.
- **Animasyon Mimarisi:** Çoklu karo (multi-tile), alt-karo (sub-tile) kırpmalı ve ping-pong/değişken süreli (450/150 ms) diziler `TileSetAtlasSource` karo animasyonuna sığmadığı için `AnimatedSprite2D` + `SpriteFrames` kullanılır.
- **Katman Ayrımı:** `TileMapLayer` yalnızca `walls_floor.png` tabanlı statik duvar/zemin karolarını çizer; dekor ve tuzaklar `Sprite2D (Region)` veya `AnimatedSprite2D` düğümleri olarak yerleşir.
