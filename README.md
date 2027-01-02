# OVERCHURCH

2D платформер-метроидвания о путнике, который попросил ночлега в маленькой церкви и утром обнаружил за дверью бесконечный Храм.

Дизайн-документ: [docs/OVERCHURCH_GDD_v0.3.md](docs/OVERCHURCH_GDD_v0.3.md). Это рабочая библия, а не разрешение придумывать недостающий канон.

## Как запустить

1. Установить [Godot 4.7](https://godotengine.org/download) (стандартная версия, не .NET).
2. В Godot: **Import** → выбрать `project.godot` из этой папки.
3. **F5**. Сейчас запускается временный титульный экран → сцена Sacred Space → тестовая комната (когда она появится).

Отладка: в сцене Sacred Space через 4 секунды можно пропустить её клавишей Esc (только в отладочной сборке).

## Технические решения

| Что | Значение | Статус |
|---|---|---|
| Движок | Godot 4.7, GDScript | рабочее (ждёт подтверждения автора) |
| Рендер | GL Compatibility (работает на слабых ПК) | рабочее |
| Внутреннее разрешение | 640×360, окно 1280×720, масштаб целым числом | автор склоняется к стилю B (640×360, герой ~48 px) |
| Фильтрация текстур | Nearest (пиксель-арт) | рабочее, зависит от стиля графики |
| Язык текстов | русский (`data/text/ru/`), структура готова к другим языкам | рабочее |

Если стиль графики окажется не пиксельным, меняются только `[display]` и `[rendering]` в `project.godot`.

## Структура папок

```
project.godot
docs/                     GDD и проектные документы
assets/
  sprites/                PNG-спрайты (тред спрайтов)
    hero/ npc/ enemies/ tiles/ backgrounds/ props/ ui/ fx/
  audio/
    music/                музыка (Sacred Space.mp3 — не изменять)
    sfx/ ambience/
  fonts/
data/
  text/ru/                тексты (тред сюжета)
    ui.json               строки интерфейса
    speakers.json         имена говорящих
    dialogues/<id>.json   диалоги
    scriptures/<id>.json  писания архива
  rooms/<id>.json         раскладки комнат (тред механик)
scenes/                   .tscn
  main/ cutscenes/ ui/    интеграция
  player/ enemies/        механики
  rooms/                  комнаты (механики делают test_*, интеграция — сюжетные)
  npc/
scripts/                  .gd, зеркалят scenes/
  autoload/               глобальные синглтоны (интеграция)
  core/                   общие утилиты
```

## Кто что делает

Работа идёт в четырёх параллельных тредах. Каждый трогает в основном свои папки, чтобы не было конфликтов.

| Тред | Папки | Не трогает без согласования |
|---|---|---|
| Сюжет, тексты, диалоги | `data/text/`, `docs/` (лор, карточки областей) | код |
| Спрайты | `assets/sprites/`, `docs/art/`, `tools/art/` | код, сцены |
| Механики | `data/rooms/`, `scenes/player/`, `scenes/enemies/`, `scenes/rooms/test_*`, `scripts/player/`, `scripts/world/` | автозагрузки: можно добавлять действия ввода и функции в `Game`, остальное согласовать с интеграцией |
| Интеграция | `project.godot`, `scenes/main/`, `scenes/cutscenes/`, `scenes/ui/`, `scripts/autoload/`, сюжетные комнаты | — |

Ветки: каждый тред работает в своей ветке и открывает PR в `main`. Интеграция собирает PR вместе.

## Правила кода

- GDScript, отступы табами, типизация где возможно.
- Файлы и папки: `snake_case` (`player_run.png`, `church_entrance.tscn`). Классы: `PascalCase`.
- Сцена `scenes/x/foo.tscn` → скрипт `scripts/x/foo.gd`.
- Пути к ресурсам только через `res://`.
- Тексты в коде не пишем: всё, что видит игрок, лежит в `data/text/`.

### Глобальные синглтоны (autoload)

| Имя | Что делает |
|---|---|
| `Game` | предметы (`give_item`, `take_item`, `has_item`, `inventory`), `set_ui_hidden` + сигнал `ui_visibility_changed` для HUD; флаги (`set_flag`, `has_flag`, `check_condition("flag !flag ability:x seal:order")`), печати (`break_seal(&"order"/&"memory"/&"time")` → флаги `seal_order/…`), способности (`grant_ability`, `has_ability`), здоровье (`health`, `max_health`, `damage`, `heal`, сигнал `health_changed`), `respawn_room` (id комнаты из `data/rooms`) / `respawn_spawn`, `save_game/load_game/new_game`, блокировка ввода (`lock_input(reason)`, `unlock_input(reason)`, `is_input_locked()`), `change_scene` |
| `Audio` | `play_music(path, fade_in, from)`, `play_music_id("sacred_space")`, `stop_music(fade)`, `play_sfx(path)`, `play_sfx_id(id)` → `assets/audio/sfx/<id>.ogg|wav|mp3` (если файла нет — тишина) |
| `Dialogue` | `start(id)`, `inspect(id)`, `ui(key, {подстановки})`, `scripture(id)`, `item(id)`, `location(id)`; сигналы `dialogue_started/line_shown(line, choices)/dialogue_finished`; события реплик `camera`, `scene` и неизвестные приходят в `event_fired(ev)` — их обрабатывает сцена и, если нужно, отвечает `Dialogue.notify("имя")` для `wait until` |
| `Screen` | `await Screen.fade("black" \| "scene", seconds)` |
| `Flow` | порядок сцен вступления (GDD §12); сцена этапа в конце вызывает `Flow.next()` |
| `DialogueBox` | временное окно диалога |

Игрок обязан не двигаться, пока `Game.is_input_locked()` (диалоги, катсцены).

### Ввод

Действия регистрируются в `scripts/autoload/game.gd` (`INPUT_ACTIONS`):

| Действие | Клавиатура | Геймпад |
|---|---|---|
| `move_left/right/up/down` | A D W S / стрелки | крестовина |
| `jump` | Пробел, Z | A |
| `interact` | E, Enter | Y |
| `attack` | J, X | X |
| `pause` | Esc | Start |

### Физические слои

1 `world` · 2 `player` · 3 `enemies` · 4 `interactables` · 5 `hazards`

## Формат текстов (для треда сюжета)

Диалог `data/text/ru/dialogues/<id>.json`, `id` совпадает с именем файла:

```json
{
  "id": "intro_keeper",
  "status": "draft",
  "lines": [
    { "speaker": "keeper", "text": "Реплика." },
    { "speaker": "traveler", "text": "Ответ.", "set_flag": "met_keeper" },
    { "speaker": "keeper", "text": "Вопрос?", "choices": [
        { "text": "Вариант А", "goto": "label_a" },
        { "text": "Вариант Б", "set_flag": "chose_b" }
    ] },
    { "speaker": "keeper", "text": "Только если выбран Б.", "if_flag": "chose_b" },
    { "label": "label_a", "text": "Реплика без говорящего — ремарка." }
  ]
}
```

- `speaker` — ключ из `speakers.json`.
- Необязательные поля реплики: `label`, `set_flag`, `if_flag`, `if_not_flag`, `if` (условие `Game.check_condition`), `choices`.
- `status`: `placeholder` / `draft` / `approved` (утверждено автором).
- Заглушки помечать `[ЗАГЛУШКА]` в тексте.

Писание `data/text/ru/scriptures/<id>.json`: `id`, `status`, `category` (`chronicle`, `revelation`, `prophecy`, `apocrypha`, `paradox`, `cipher`, `blank` — GDD §7.2), `title`, `text`, `location`, `tags`.

Помнить про GDD: не утверждать единственную версию происхождения Храма, богов и религии.

## Формат спрайтов (для треда спрайтов)

Правила ведёт тред спрайтов в [assets/sprites/README.md](assets/sprites/README.md). Коротко: лист `name.png` + `name.json` рядом (`frame_w`, `frame_h`, `pivot` у ног, `facing`, анимации по строкам `row` с `frames`, `fps`, `loop`), персонажи смотрят вправо, тайлы 16×16.

В коде: `SpriteFramesLoader.load_sheet("res://assets/sprites/hero/hero_a.json")` → `frames` для `AnimatedSprite2D` и `offset` для точки опоры.

## Музыка

`assets/audio/music/Sacred Space.mp3` — тема первого раскрытия Храма (GDD §3.4). Файл не обрезать, не менять и не заменять без согласования с автором. Новая музыка обсуждается в отдельном треде.

## Музыка по комнатам

`data/music.json`: `tracks` (id → файл в `assets/audio/music/`), `rooms` (комната → трек, `"none"` — тишина; комнаты без записи продолжают музыку области), `bosses` (событие сцены начала боя → трек) и `ends` (события конца боя). Логика в `scripts/autoload/room_music.gd`. Тот же трек в соседней комнате играет дальше, другой сменяется плавным переходом. Любой трек играет по кругу со стыком в 4 с (`Audio`).
