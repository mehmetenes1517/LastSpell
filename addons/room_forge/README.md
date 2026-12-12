# Room Forge – taşınabilir paket

Bu klasör (`addons/room_forge`) kendi kendine yeterlidir: Craftpix görselleri
`assets/craftpix/`, tileset ve SpriteFrames dosyaları `generated/` altındadır.

## Başka bir projede kullanma
1. `addons/room_forge` klasörünü hedef projenin `addons/` klasörüne kopyalayın
   (yol `res://addons/room_forge/` olarak kalmalı).
2. Project Settings > Plugins > **Room Forge** → Enable.
3. İsteğe bağlı: hazır odalar için `generated_rooms/` klasörünü de kopyalayın.
4. Doğrudan kullanım: `generated/room_forge_tileset.tres` bir TileMapLayer'a,
   `generated/frames/*.tres` bir AnimatedSprite2D'ye atanabilir.

Lisans: `assets/craftpix/p1/LICENSE.txt`, `p2/LICENSE.txt`.
