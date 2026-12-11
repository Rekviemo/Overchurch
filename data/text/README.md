# Тексты OVERCHURCH

Все тексты, которые видит игрок, лежат здесь (UTF-8, JSON). Код текстов не содержит.
Статус всех текстов сейчас — `draft` (черновик по GDD v0.3, ждёт утверждения автором).

```
data/text/ru/
  speakers.json           говорящие: id → { name, note }
  ui.json                 строки интерфейса: ключ → строка ({item}, {title}, {name} — подстановки)
  locations.json          области: id → { name, subtitle }
  items.json              предметы: id → { name, desc }
  inspect.json            осмотр объектов: id → строка или массив строк (несколько окон подряд)
  dialogues/<id>.json     диалоги и сценки
  scriptures/<id>.json    писания архива
docs/story/               сюжетный план и читаемый сценарий
tools/validate_text.py    проверка ссылок и структуры
tools/export_script.py    JSON → читаемый сценарий в Markdown
```

## Диалоги

Базовый формат — как в корневом README (`lines`, `speaker`, `text`, `label`, `set_flag`, `if_flag`,
`if_not_flag`, `choices` с `goto`/`set_flag`). Тексты пролога используют несколько **расширений**,
без которых не работают ветки «вопрос → ответ → вернуться к вопросам»:

| поле | где | смысл |
|---|---|---|
| `goto` | у реплики | после показа этой реплики перейти к `label` |
| `end: true` | у реплики | после показа этой реплики диалог заканчивается |
| `if_flag` / `if_not_flag` | у варианта выбора | вариант показывается, только если условие выполнено |
| массив в `if_flag` / `if_not_flag` | везде | все флаги должны быть выставлены / не выставлены; если у строки есть оба поля, должны выполняться оба |
| `set_flag` массивом | везде | выставить несколько флагов |
| `events` | у реплики | крючки для механики, выполняются при показе реплики (список ниже) |
| `speaker: ""` и `text: ""` | у реплики | реплика без окна: только `events` (и/или `choices` без вопроса) |

Особые говорящие: `traveler_thought` — внутренний голос героя (курсив, без имени),
`unknown` — персонаж, чьё имя игрок ещё не знает (`???`), пустой `speaker` — ремарка без имени.

### events

`{ "type": ..., "id"?: ..., ...}`. Неизвестные события движок может пропускать.

| type | параметры | что делает |
|---|---|---|
| `sfx` | `id` | звук (`door_knock`, `door_unbolt`, `door_open_heavy`, `distant_bell`) |
| `give_item` / `take_item` | `id` из items.json | выдать / забрать предмет |
| `play_music` / `stop_music` | `id` (`sacred_space`) | музыка |
| `hide_ui` / `show_ui` | — | скрыть / вернуть интерфейс |
| `camera` | `id` (`reveal_pan`) | движение камеры, задаёт сцена |
| `wait` | `seconds` или `until` (имя сигнала сцены) | пауза |
| `fade` | `to` (`black` / `scene`), `seconds` | затемнение |
| `scene` | `id` | событие для сцены (`church_door_open_slow`, `door_leads_elsewhere`, `boss_bell_warden_start`, `bell_warden_fades`, `bell_break`) |
| `break_seal` | `id`: `order` / `memory` / `time` | разрушить печать (`Game.break_seal`); флаг `seal_<id>_broken` диалог ставит сам |

## Сцены вступления → диалоги

| сцена (Flow) | диалоги и осмотр |
|---|---|
| `wasteland` | `prologue_01_wasteland` при старте; `prologue_01b_church_sighted` когда видна церковь; осмотр `wasteland_*`, `church_door_outside`, `church_windows_outside` |
| `church_entrance` | `prologue_02_door` при стуке; `prologue_03_supper` за столом; осмотр `church_*` |
| `night` | `prologue_04_night` когда герой ложится на скамью |
| `church_morning` | `prologue_05_morning` при старте; `prologue_05b_take_bread` у стола; `prologue_05c_reveal` у входной двери (переход в Sacred Space) |
| `first_area` | `prologue_06_no_way_back` у двери назад; `prologue_07_tessa` при встрече; осмотр `threshold_*`; писания с `location: "threshold"` |

Вариант осмотра после события: ключ `<id>_after_<флаг>` (например, `church_table_after_left_thanks`)
заменяет основной, если флаг выставлен.

## Писания

`scriptures/<id>.json`: `id`, `status`, `category`, `title`, `text`, `location`, `tags`
и необязательный `after_seal` — `{ "order" | "memory" | "time": "новый текст" }`, который заменяет `text`
после разрушения соответствующей печати.

Писания — **верования и свидетельства жителей**, а не истина о мире. Они намеренно противоречат друг другу.

## Проверка

```
python3 tools/validate_text.py
python3 tools/export_script.py ru prologue > docs/story/script_prologue.md
```
