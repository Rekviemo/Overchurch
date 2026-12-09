# Спрайты Overchurch

Стиль утверждён автором: **вариант B**. Пиксель-арт, внутреннее разрешение **640×360**, масштаб целым числом (×3 = 1920×1080), фильтрация nearest.
Примеры: `docs/art/temple_hall_demo_B.png` (кадр локации), `docs/art/sprites_sheet_B.png` (все спрайты).

## Соглашения
- Тайлы 16×16. Герой ростом ~48 px, кадр 40×56.
- Палитра: `tools/art/pix.py` → `PAL` (по GDD 11.1: серые/чёрные, холодные синие, выцветшее золото, бордо, тёплый свет).
- Лист анимаций = `name.png` + `name.json`: `frame_w`, `frame_h`, `pivot` (точка на земле между ступнями), `facing`, `animations{row, frames, fps, loop}`.
- Персонажи смотрят **вправо**, влево зеркалить в движке.
- Тайлсет = `tileset.png` + `tileset.json` (`tile_size`, `columns`, имя → индекс, `collision`, `one_way`).
- Пути: `hero/`, `tiles/<область>/`, `props/<область>/`, `backgrounds/<область>/<слой>.png`.

## Содержимое
| Путь | Что |
|---|---|
| `hero/hero.png` | Путник. idle 4 кадра @4fps, walk 8 @10fps, jump, fall, land (по 1) |
| `tiles/temple_hall/tileset.png` | Пол (3 варианта + края), стена, колонна (база/ствол/капитель), деревянный уступ (one-way), балюстрада |
| `props/temple_hall/*.png` | banner, books, candle_stand, candles_floor, chandelier, lectern, pew |
| `backgrounds/temple_hall/` | `far.png` (даль, параллакс медленный), `mid.png` (витраж, аркада, колонны), `light_shafts.png` (лучи света, накладывать поверх mid с полупрозрачностью как есть) |

Свет от свечей (ореолы) в примере нарисован скриптом; в игре его лучше делать светом движка.

## Пересборка
```
cd tools/art
python3 hero48.py <out>            # лист героя
python3 temple.py <out>/sprites    # тайлы, предметы, фоны зала + demo-кадр
```
Нужны Pillow и numpy. `hero24.py` — отклонённый вариант A, оставлен для истории.
