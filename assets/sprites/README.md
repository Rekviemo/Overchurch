# Спрайты Overchurch

Стиль утверждён автором: **вариант B**. Пиксель-арт, внутреннее разрешение **640×360**, масштаб целым числом (×3 = 1920×1080), фильтрация nearest.
Примеры кадров: `docs/art/temple_hall_demo_B.png`, `wasteland_demo.png`, `church_demo.png`, `npc_preview.png`, `sprites_sheet_B.png`.

### Слои глубины (все области части I)

В каждой `backgrounds/<область>/` теперь есть ещё два слоя (генератор `tools/art/deco.py`):

| Слой | Где рисовать | Параллакс | Что в нём |
|---|---|---|---|
| `near.png` | за героем, поверх `mid` | ~0.85 | цепи и фонари, знамёна с тремя кольцами, статуи в нишах, канделябры, трубы, клетки, верёвки колоколов |
| `fg.png` | **поверх героя и врагов** (z выше игрового слоя) | ~1.25 | тёмные силуэты: колонны по краям, балюстрады, обломки, трава, ветки, балки |

Оба слоя тайлятся по горизонтали (640, у колокольни 640×1080). Середина `fg.png` оставлена пустой, чтобы не закрывать игру.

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
| `hero/hero.png` | Путник v3 (пропорции: маленькая голова, широкие плечи, длинные ноги), кадр **80×72**, pivot (36,70). idle 4, walk 8, jump, fall, land, run 8 @14fps, attack 4, attack_up 3, attack_down 3 (@16fps, дуга удара нарисована в кадре), hurt 2 (первый кадр — белая вспышка) |
| `tiles/temple_hall/tileset.png` | Пол (3 варианта + края), стена, колонна (база/ствол/капитель), деревянный уступ (one-way), балюстрада |
| `props/temple_hall/*.png` | banner, books, candle_stand, candles_floor, chandelier, lectern, pew |
| `backgrounds/temple_hall/` | `far.png` (даль, параллакс медленный), `mid.png` (витраж, аркада, колонны), `light_shafts.png` (лучи света, накладывать поверх mid с полупрозрачностью как есть) |

| `npc/keeper/keeper.png` | Старый служитель, кадр 32×48, pivot (16,46): idle 4 @3fps, talk 2 @4fps |
| `npc/tessa/tessa.png` | Тесса с фонарём, кадр 32×48, pivot (12,46): idle 4, talk 2, walk 8 @10fps |
| `tiles/wasteland/` | Сухая земля (3 варианта верха/заливки + края), мощёная дорожка |
| `props/wasteland/` | church_exterior (маленькая церковь снаружи, горящее окно), dead_tree, rock_small/big, dry_grass, signpost |
| `backgrounds/wasteland/` | `sky.png` (закат, звёзды), `far.png` (столовые горы), `mid.png` (холмы) |
| `tiles/church/` | Деревянный пол |
| `props/church/` | table, bread, bread_wrapped (утро), jug, bench_blanket, candle_single (свеча, которая не тает), door_closed, door_open (утренний свет за дверью) |
| `backgrounds/church/` | `room_evening.png`, `room_night.png` (в комнате 4 окна, снаружи у церкви 3: ночная странность из сценария) |

| `enemies/acolyte/acolyte.png` | Служка-патрульный (черновик без лора), кадр 32×40, pivot (15,38): walk 6, hurt 2, death 4 |
| `props/common/spikes.png` | Шипы 16×16 (для `^`) |
| `props/common/gate.png` | Железная решётка 32×64 (преграда `gate`), растягивать/повторять по высоте |
| `props/common/relic.png`, `scripture_page.png` | Подбираемые: реликвия-колокольчик и страница писания, кадр 16×16, idle 4 |
| `ui/dialogue_frame.png` | Рамка окна диалога 48×48, nine-slice с полями 16 px |
| `ui/portrait_traveler/keeper/tessa.png` | Портреты 64×64 для окна диалога |
| `ui/health_full.png`, `health_empty.png` | Здоровье: горящая / погасшая свеча 12×16 |
| `ui/interact_prompt.png` | Стрелка-подсказка над объектом 9×7 |

| `tiles/lantern_village/` | Посёлок: walkway_0..2 (деревянный настил, one-way), floor_top/fill_0..1 |
| `props/lantern_village/` | house (жилище в арке, 96×112), workbench (мастерская Тессы), crate, barrel; листы lantern_small (8×14), lantern_big (12×20), chimes (колокольчики 32×18), у листов pivot сверху: вешать за крюк |
| `backgrounds/lantern_village/` | `far.png` (ярусы жилищ с огнями), `mid.png` (огромные арки-опоры) |

| `backgrounds/church_court/` | Подворье: `far.png` (своды, органные трубы), `mid.png` (фасад с воротами, ниши со статуями, роза) |
| `props/church_court/` | court_gates (120×100, вставляются в арку фасада на x=260, y=190), book_of_arrivals, names_wall (стена имён), brazier, choir_bench |
| `backgrounds/church_court/` и тайлы | Пол бери из `tiles/temple_hall` |
| `backgrounds/cistern_halls/` | Цистерны: `far.png` (лес колонн и отражения, линия воды на y=259), `mid.png` (ближние колонны в воде) |
| `props/cistern_halls/` | boat (72×22), mooring_post, steps_into_water; листы water_surface (64×12, тайлить по горизонтали на линии воды), floating_candle (10×30, со своим отражением, pivot на линии воды) |

| `npc/<id>/<id>.png` | Жители части I, кадр 32×48, pivot (13,46): abbot (Настоятель Сабин), vedran, gash, court_guard (idle/talk), villager_woman, villager_child, villager_old. idle 4 + talk 2; у vedran, gash, villager_child ещё walk 8 |
| `ui/portrait_<speaker>.png` | Портреты 64×64 для всех говорящих из `speakers.json`: traveler, keeper, tessa, abbot, vedran, gash, court_guard, villager_woman, villager_child, villager_old |

| `enemies/bell_warden/bell_warden.png` | Босс «Хранитель колокольни», кадр 128×112, pivot (56,110): idle 4, strike 6 (удар об пол в кадре 4 с волной), hurt 2, death 6 (цепи провисают, рассыпается). Цепи уходят за верх кадра: дотянуть линиями в движке |
| `ui/portrait_bell_warden.png` | Портрет Хранителя |
| `backgrounds/bell_tower/` | Шахта колокольни **640×1080** (три экрана в высоту, для вертикального подъёма): `far.png` кладка с окнами-бойницами и лучами, `mid.png` балки, канаты, шестерни |
| `props/bell_tower/` | great_bell (Колокол 140×130, без языка, с трещиной и тремя кольцами); листы gear_small (36×36), gear_big (68×68), анимация spin |

| `tiles/lower_galleries/` | Сырой мшистый камень: floor_top/fill_0..2, ledge_broken (one-way) |
| `props/lower_galleries/` | rubble, broken_statue (статуя без головы), cage (подвесная клетка с книгой), лагерь Ведрана: notes_board (доска с записками и тремя кольцами), camp_desk, bedroll; лист glow_fungus (светящиеся грибы, 16×12) |
| `backgrounds/lower_galleries/` | `far.png` (обвалившиеся аркады, тёмные проходы, отсветы грибов), `mid.png` (сломанные колонны, балка, корни) |

Свет от свечей (ореолы) в примере нарисован скриптом; в игре его лучше делать светом движка.

## Пересборка
```
cd tools/art
python3 hero_rig.py <out>          # лист героя (v3; hero48.py — прошлая версия)
python3 temple.py <out>/sprites    # зал Храма
python3 wasteland.py <out>/sprites # пустошь
python3 church.py <out>/sprites    # церковь изнутри
python3 npc.py <out>/sprites       # служитель и Тесса
python3 lantern_village.py <out>/sprites  # посёлок фонарщиков
python3 part1_areas.py <out>/sprites    # Подворье и Цистерны
python3 npc2.py <out>/sprites            # жители части I
python3 npc2.py <out>/sprites portraits  # все портреты
python3 bell.py <out>/sprites            # колокольня и Хранитель
python3 lower.py <out>/sprites           # нижние галереи
python3 mech.py <out>/sprites      # враг, шипы, решётка, подбираемые, интерфейс
```
Нужны Pillow и numpy. `hero24.py` — отклонённый вариант A, оставлен для истории.

### Часть II: Архив (`tools/art/archive.py`)

| Файл | Что это |
|---|---|
| `backgrounds/copyists_quarter/` | Квартал переписчиков: `far.png` (колодец стеллажей уходит вниз, огоньки чужих ниш), `mid.png` (две башни-стеллажа с жилыми нишами, мостки, лестницы), `near.png` (верёвки с сохнущими листами, фонари), `fg.png` (стопки книг, край стеллажа) |
| `backgrounds/reading_rooms/` | Читальни, самое светлое место: `far.png` (высокие окна со светом без источника), `mid.png` (светлая аркада, галерея с балюстрадой, позолоченные капители), `light_shafts.png` (лучи, поверх mid), `near.png` (пылинки, люстры), `fg.png` (силуэты кресла и фолиантов) |
| `tiles/copyists_quarter/`, `tiles/reading_rooms/` | Тайлсеты с теми же именами, что у `temple_hall`: пол-паркет, `wall_*` — корешки книг, `pillar_*` — деревянные стойки, `ledge_wood` (one-way), `balustrade` |
| `props/copyists_quarter/` | `copy_desk`, `book_pile`, `rolling_ladder`, `scroll_basket`, `stool`, `ink_shelf` |
| `props/reading_rooms/` | `armchair`, `reading_table`, `lectern`, `book_cart`, `window_seat` |
| `npc/noema/` | Переписчица Ноэма, кадр 32×48, pivot (15,46): `idle` (поправляет лупу), `idle_pages` (листает воздух), `talk`, `walk` |
| `npc/stranger/` | Незнакомка Ла **сидит в кресле** (кресло в спрайте), кадр 40×48, pivot (20,46): `idle`/`talk` до печати Памяти (тёплый свет, расслаблена), `idle_after`/`talk_after` после (руки сжаты, взгляд к двери) |
| `ui/portrait_noema.png`, `ui/portrait_stranger.png`, `ui/portrait_stranger_after.png` | Портреты 64×64 |

### Части III–IV (`tools/art/part3.py`)

Слой с суффиксом `_after` нужно показывать после печати Времени (`time_break`).

| Файл | Что это |
|---|---|
| `backgrounds/still_gardens/` | Неподвижные сады: деревья с листьями из зелёного стекла, висящие в воздухе листья. `far`, `mid`, `near`, `fg` и те же слои с `_after` (жёлтая осень, листья падают и лежат на земле, трещины) |
| `props/still_gardens/` | `garden_bench`, `fountain`/`fountain_after` (неподвижная вода, потом сухо), `sapling`/`sapling_after`, `leaf_glass`, `leaf_yellow` |
| `npc/ivel/` | Садовница Ивель, кадр 32×48, pivot (14,46): `idle` (срезает лист, он отрастает), `idle_after` (жёлтый лист на ладони), `talk`, `walk` |
| `backgrounds/eternal_nave/` | Вечный неф: бесконечные ряды скамей в перспективе, огромные колонны. `far`, `mid`, `fg` + `_after` (пыль на скамьях, трещины) |
| `props/eternal_nave/` | `pew`, `pew_after` |
| `backgrounds/the_exit/` | Длинный зал сужается к двери с полоской света: `far`, `mid` (пустые ниши), `near` (сквозняк тянет пыль и листья к двери) |
| `props/the_exit/` | `door_closed`, `door_open` (та же дверь, что в церкви пролога), `bench` |
| `backgrounds/epilogue_oasis/` | Эпилог: `sky` (рассвет), `far` (дюны, вода), `mid` (трава, пальмы, камни фундамента церкви) |
| `ui/portrait_ivel.png`, `ui/portrait_singer.png`, `ui/portrait_archivist.png` | Портреты 64×64 (спрайты боссов певчего и архивариуса будут отдельно) |

Тайлы для садов, нефа и выхода пока бери из `tiles/temple_hall`.

### Боссы частей II–III (`tools/art/bosses.py`)

| Файл | Что это |
|---|---|
| `enemies/archivist/` | Безликий архивариус, кадр 96×112, pivot (48,110). `idle` 4 (листы кружат), `talk` 2 (строки бегут по маске), `cast` 6 (поднимает руку, листы разлетаются), `vanish` 5 / `appear` 5 (растворяется в листах: для прыжков между anchors), `hurt` 2, `death` 7 (маска трескается, под ней человеческое лицо) |
| `enemies/singer/` | Последний певчий, 96×112, pivot (48,110). `idle` 4 (поёт, линии звука, неподвижная пыль), `sing` 6 (звуковые кольца: атака), `hurt` 2, `death` 6, `sit_quiet` 5 (мирный финал: садится и затихает) |

### Обновление: всё в масштабе нового героя (`folk.py`, `people.py`, `foes.py`, `churchext.py`)

- **Все NPC** (keeper, tessa, abbot, vedran, gash, court_guard, villager_*, noema, ivel) перерисованы на общем риге: кадр **64×72**, pivot **(30,70)**. Имена анимаций прежние, у каждого теперь есть `walk`. Незнакомка (stranger) осталась 40×48, потому что сидит в кресле. Портреты перегенерированы.
- **Враги** 64×72, pivot (30,70), анимации `walk`, `attack`, `hurt`, `death`:
  - `enemies/acolyte`: перерисован, безликая маска и кадило;
  - `enemies/drowned`: утопленник-паломник с багром, для цистерн;
  - `enemies/bell_bearer`: тяжёлый, несёт колокол на спине.
- `enemies/candle_wisp`: летающий огонёк из воска, 32×32, pivot (16,16) по центру. Анимации `fly`, `attack`, `hurt`, `death`.
- `props/wasteland/church_exterior.png`: церковь теперь **320×330**, низ по линии земли, дверь (~48×70) ровно по центру. Три окна справа от двери, первое горит.

### Обновление 10.12: лица, удар, дверные проёмы

- `hero/hero.png`: кадр **112×112**, pivot **(44,93)**, чтобы взмах посохом не обрезался. Лица не видно: под капюшоном сплошная тень. В покое и на ходу посох в задней руке, за телом, лицо не закрывает. `attack`: 7 кадров, 14 fps (0,5 с); 0–1 замах, **2–3 удар (активные)**, 4 пауза, 5–6 возврат. `attack_up` и `attack_down`: 5 кадров, 14 fps, активные 2–3. Дуга удара нарисована в кадре.
- NPC: лица мягче и читаемее (светлая кожа, глаз с бликом, румянец). Размеры прежние, 64×72, pivot (30,70).
- Враги `acolyte`, `drowned`, `bell_bearer`: кадр **96×72**, pivot прежний (30,70), оружие больше не обрезается. Активный кадр атаки — 2.
- `props/common/doorway_temple.png`, `props/lantern_village/doorway_village.png`: стена с проёмом 112×120, низ на полу. Проём 48×72 по центру снизу, в него входят `door_closed`/`door_open` (40×64) и `gate` (32×64).
