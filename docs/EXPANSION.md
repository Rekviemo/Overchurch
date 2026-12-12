# Расширение (цель ~6 часов игры)

План с оценками времени: `/mnt/project-files/plans/expansion_6h.md` (общая папка проекта).

## Области

| # | Область | Комнаты | Подбосс | Где вход | Нужно |
|---|---------|---------|---------|----------|-------|
| 1 | Сточные ходы | drains_1..3 | Багорщик (boss_hookman) | lower_galleries (решётка внизу) → galleries_deep | рывок |
| 2 | Противовесы | counterweights_1..2 | Двое звонарей (boss_ringers) | galleries_deep → bell_tower (основной путь) | — |
| 3 | Переплётная | bindery_1..3 | Переплётчик (boss_binder) | archive_halls → archive_heart (основной путь) | зов |
| 4 | Стеллажи | stacks_1..2 | — | дверь в нише bindery_2 → reading_rooms | Нить (возврат) |
| 5 | Висячий акведук | aqueduct_1..2 | — | still_gardens → hourless_gallery (основной путь) | Нить |
| 6 | Часовня маятников | chapel_1..2 | Маятник (boss_pendulum) | eternal_nave → singer_loft (основной путь) | — |
| 7 | Ступени Выхода | exit_steps_1..2 | Страж порога (boss_threshold) | eternal_nave → the_exit (основной путь) | все способности |
| 8 | Затворённый город | city_1..3 | засада (ambush) + Безымянный (boss_nameless) | cistern_halls, после трёх печатей | все способности |

## Тайники с возвратом

drains_1 (воск за стеной), drains_2 (ниша за полой кладкой), counterweights_1 (сосуд за колокольчиком),
bindery_2 (дверь к Стеллажам, Нить), stacks_1 (сосуд на высокой полке, Нить), aqueduct_1 (сосуд, Отзвук),
chapel_1 (воск, Отзвук), city_1 (чердак, зов), city_2 (сосуд, рывок),
lower_galleries (камера в толще, зов), church_court (галерея, Нить), still_gardens (ветка, Отзвук).

## Техника

- Комнаты: `python3 tools/build_expansion_rooms.py [область ...]`. Входы в старых комнатах — в их сборщиках
  (`build_part1_rooms.py .`, `build_part3_rooms.py .`, `build_part1_combat_rooms.py`, `build_part2_combat_rooms.py`,
  `build_part3_combat_rooms.py`).
- Подбоссы: `scripts/world/entities/sub_boss.gd` (основа поверх BossBase), листы — `tools/art/subbosses.py`.
- Засада: `ambush.gd` — волны врагов; решётки с `"open_if": "!<flag>_fight"`.
- Маятник-ловушка: `pendulum_trap.gd`.
- Проверки: `tools/check_reach.sh` (PART-списки, PRESET, BREAK_ON_PATH, ECHO_ON_PATH в reach_check.gd),
  `tools/check_map_overlap.py`, `tools/check_prop_overlap.py`, playtest `<boss>_watch`, `ambush_square`.
