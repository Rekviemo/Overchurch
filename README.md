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
| Внутреннее разрешение | 640×360, окно 1280×720, масштаб целым числом | рабочее, зависит от стиля графики |
| Фильтрация текстур | Nearest (пиксель-арт) | рабочее, зависит от стиля графики |
| Язык текстов | русский (`data/text/ru/`), структура готова к другим языкам | рабочее |

Если стиль графики окажется не пиксельным, меняются только `[display]` и `[rendering]` в `project.godot`.

## Структура папок

```
project.godot
docs/                     GDD и проектные документы
assets/
  sprites/                PNG-спрайты (тред спрайтов)
    player/ npc/ enemies/ tiles/ backgrounds/ props/ ui/ fx/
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
  sprites/<name>.json     манифесты анимаций (тред спрайтов)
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
| Спрайты | `assets/sprites/`, `data/sprites/` | код, сцены |
| Механики | `scenes/player/`, `scenes/enemies/`, `scenes/rooms/test_*`, `scripts/player/`, `scripts/world/` | автозагрузки (только добавлять действия ввода) |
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
| `Game` | флаги сюжета (`set_flag`, `get_flag`), печати (`break_seal(&"order"/&"memory"/&"time")`), `input_locked`, `change_scene`, регистрация ввода |
| `Audio` | `play_music(path, fade_in, from)`, `stop_music(fade)`, `play_sfx(path)` |
| `Dialogue` | `start(id)`, `ui(key)`, `scripture(id)`, сигналы `dialogue_started/line_shown/dialogue_finished` |
| `Flow` | порядок сцен вступления (GDD §12); сцена этапа в конце вызывает `Flow.next()` |
| `DialogueBox` | временное окно диалога |

Игрок обязан не двигаться, пока `Game.input_locked == true` (диалоги, катсцены).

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
- Необязательные поля реплики: `label`, `set_flag`, `if_flag`, `if_not_flag`, `choices`.
- `status`: `placeholder` / `draft` / `approved` (утверждено автором).
- Заглушки помечать `[ЗАГЛУШКА]` в тексте.

Писание `data/text/ru/scriptures/<id>.json`: `id`, `status`, `category` (`chronicle`, `revelation`, `prophecy`, `apocrypha`, `paradox`, `cipher`, `blank` — GDD §7.2), `title`, `text`, `location`, `tags`.

Помнить про GDD: не утверждать единственную версию происхождения Храма, богов и религии.

## Формат спрайтов (для треда спрайтов)

- PNG с прозрачностью, без сглаживания краёв для пиксель-арта.
- Анимация — горизонтальная полоска кадров одинакового размера: `assets/sprites/player/player_run.png`.
- Для каждого персонажа манифест `data/sprites/<name>.json` (пример: `data/sprites/_example.json`):

```json
{
  "folder": "res://assets/sprites/player",
  "frame_width": 32, "frame_height": 32,
  "animations": {
    "idle": { "file": "player_idle.png", "frames": 4, "fps": 6, "loop": true }
  }
}
```

В коде: `SpriteFramesLoader.load_manifest("res://data/sprites/player.json")` → `SpriteFrames` для `AnimatedSprite2D`.
- Тайлы: `assets/sprites/tiles/<область>/`, сетка 16×16 (рабочее значение).
- Фоны для параллакса: `assets/sprites/backgrounds/<область>/<слой>.png`.

## Музыка

`assets/audio/music/Sacred Space.mp3` — тема первого раскрытия Храма (GDD §3.4). Файл не обрезать, не менять и не заменять без согласования с автором. Новая музыка обсуждается в отдельном треде.
