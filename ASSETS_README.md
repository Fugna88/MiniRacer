# MiniRacer assets

Swap any file by editing the matching key in `data/assets_manifest.json`. Screens, fonts and audio read paths from that registry. If a file is missing, the loader returns a placeholder texture, the default font, or silent audio and logs a warning.

## Recommended sizes

| Use | PC 16:9 | Mobile 9:16 |
|---|---|---|
| Menu / shop / garage backgrounds | `1280×720` or `1344×756` | `720×1280` |
| Career intro backgrounds | `1344×756` | `720×1280` |
| City map | `1280×720` | cover-crop the same map |
| HD cars, cutouts, chassis, highlight masks | `512×512` | `512×512` |
| In-race isometric car sheets | `1536×48` (32 dirs) | same |
| Minimap car sheets | `768×48` (16 dirs) | same |
| UI arrows | 4 frames of `48×48` (`192×48` sheet) | same |
| Stat bars | `256×28` layers | same |
| Location icons | `32×32` | same |
| 9-slice panels | `96×96` | same |

## Audio

Use `.ogg` Vorbis, **44.1 kHz**, **16-bit**. Looping BGM and roller/motor beds live in `assets/audio/bgm/` and `assets/audio/sfx/`. Keep one-shots short.

## Folders

- `assets/bg/` — `_pc` / `_mobile` backgrounds and `map_tokyo_clean.jpg`
- `assets/map/map_tokyo_walkmask.png` — maschera camminabile della mappa Tokyo (bianco = strada percorribile, nero = bloccato). Stessa risoluzione della mappa (`1280×720`). Per modificarla apri il PNG, dipingi di bianco le strade e di nero edifici/prati, poi salva. Il personaggio in Career (PC) può camminare solo sui pixel bianchi; inizio e ingressi POI devono restare raggiungibili.
- `assets/ui/` — Pixelify Sans, UI kit, location icons
- `assets/cars/` — HD thumbs, cutouts, workshop layers, plus existing `ingame_iso/` and `minimap/` sheets
- `assets/audio/bgm/` and `assets/audio/sfx/`
- `data/assets_manifest.json` — semantic keys such as `bg_garage_pc`, `font_bold`, `ui_arrow_left`, `bgm_boss`, `sfx_ui_equip`, `map_tokyo_walkmask`
- `data/ui_texts.json` — nuove stringhe UI in inglese (`id` → testo). L’helper `UiTexts.t(id)` legge questo file; se manca il file o un id usa il testo predefinito interno, senza errori. Le stringhe già presenti nel gioco restano dove sono.
