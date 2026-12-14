class_name Fonts
extends RefCounted
## Типографика OVERCHURCH: пять гарнитур, у каждой своя роль (подробно: docs/TYPOGRAPHY.md).
##
##   Fonts.title()   Oranienbaum         — локации, боссы, главы, крупные события
##   Fonts.quote()   Cormorant Garamond  — цитаты, заставки, выделенные строки писаний
##   Fonts.book()    Literata            — диалоги, книги, записки, описания предметов
##   Fonts.rune()    Ponomar             — редкие древние надписи (не для длинных текстов)
##   Fonts.ui()      Golos Text          — меню, настройки, подсказки, цифры, техническое
##
## Размеры и цвета для готовых ролей — в константах ниже (SIZE_*, INK_*), чтобы все окна
## говорили одним голосом. Игра рисует в 640×360 и увеличивает целым числом, поэтому
## размеры подобраны под этот холст: меньше 9 px кириллица разваливается.
##
## Шрифты — локальные файлы в assets/fonts (подмножества латиницы, кириллицы, пунктуации;
## лицензия SIL OFL 1.1, тексты лицензий лежат рядом). Резерв у каждого: Golos Text,
## затем значки DejaVu Sans (стрелки, ▲▼, ✓). Без сети, без Google Fonts при запуске.

const DIR := "res://assets/fonts/"

# Размеры (в пикселях холста 640×360).
const SIZE_TITLE_HUGE := 40     # логотип, «Конец», заставки
const SIZE_TITLE := 26          # название локации
const SIZE_BOSS := 20           # имя босса при появлении
const SIZE_HEADING := 16        # заголовок окна, глава, книга
const SIZE_QUOTE := 15          # цитата / подзаголовок локации
const SIZE_BODY := 12           # диалог, книга
const SIZE_BODY_SMALL := 11     # длинный текст на странице, описание предмета
const SIZE_NAME := 12           # имя говорящего
const SIZE_UI := 11             # пункты меню, настройки, журнал
const SIZE_UI_SMALL := 9        # подсказки клавиш, счётчики
const SIZE_RUNE := 14           # древняя надпись

# Цвета: золото заголовков, пергамент текста, чернила для бумаги.
const GOLD := Color("c9a96a")
const GOLD_BRIGHT := Color("e8b860")
const PARCHMENT := Color("e8dcc0")
const ASH := Color("b8b2a2")
const DIM := Color(0.7, 0.68, 0.62, 0.8)
const INK := Color("2a1f16")
const INK_RED := Color("6e2a22")

static var _files := {}
static var _cache := {}


static func _file(name: String) -> FontFile:
	if _files.has(name):
		return _files[name]
	var f: FontFile = load(DIR + name) as FontFile
	if f == null:
		push_warning("Fonts: нет файла %s, остаётся шрифт по умолчанию" % name)
		return null
	# Холст маленький и растягивается целым числом. Субпиксельная расстановка нужна:
	# без неё Literata на 11–12 px слипается («Онговорит»). Лёгкий хинтинг держит штрихи.
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.hinting = TextServer.HINTING_LIGHT
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.generate_mipmaps = false
	f.multichannel_signed_distance_field = false
	_files[name] = f
	return f


static func _make(key: String, file: String, glyph_spacing: int = 0, space_spacing: int = 0,
		embolden: float = 0.0) -> Font:
	if _cache.has(key):
		return _cache[key]
	var base := _file(file)
	if base == null:
		return ThemeDB.fallback_font
	var fb: Array[Font] = []
	if not file.begins_with("Golos"):
		var golos := _file("GolosText-Regular.ttf")
		if golos:
			fb.append(golos)
	var sym := _file("OverchurchSymbols-DejaVuSans.ttf")
	if sym:
		fb.append(sym)
	base.fallbacks = fb
	var v := FontVariation.new()
	v.base_font = base
	v.spacing_glyph = glyph_spacing
	v.spacing_space = space_spacing
	v.variation_embolden = embolden
	_cache[key] = v
	return v


## Oranienbaum: монументальные заголовки. Чуть разреженный.
static func title() -> Font:
	return _make("title", "Oranienbaum-Regular.ttf", 1)


## Oranienbaum вразрядку: имена боссов, «ГЛАВА I».
static func title_spaced() -> Font:
	return _make("title_spaced", "Oranienbaum-Regular.ttf", 3, 4)


## Cormorant Garamond: цитаты и эмоциональные строки.
static func quote() -> Font:
	return _make("quote", "CormorantGaramond-Medium.ttf")


static func quote_italic() -> Font:
	return _make("quote_i", "CormorantGaramond-MediumItalic.ttf")


## Полужирный курсив: цитаты поверх игровой сцены (тонкий курсив там теряется).
static func quote_strong() -> Font:
	return _make("quote_si", "CormorantGaramond-SemiBoldItalic.ttf")


## Пункты главного меню и паузы: литературный голос, а не системный.
static func quote_bold() -> Font:
	return _make("quote_b", "CormorantGaramond-Bold.ttf")


## Literata (оптический размер 12): всё, что читают подолгу.
static func book() -> Font:
	return _make("book", "Literata-Regular.ttf")


static func book_italic() -> Font:
	return _make("book_i", "Literata-Italic.ttf")


static func book_bold() -> Font:
	return _make("book_b", "Literata-SemiBold.ttf")


## Ponomar: только короткие древние надписи.
static func rune() -> Font:
	return _make("rune", "Ponomar-Regular.ttf", 1)


## Golos Text: интерфейс.
static func ui() -> Font:
	return _make("ui", "GolosText-Regular.ttf")


static func ui_bold() -> Font:
	return _make("ui_b", "GolosText-SemiBold.ttf")


## Golos Text прописными вразрядку: метки разделов, категории предметов.
static func ui_caps() -> Font:
	return _make("ui_caps", "GolosText-SemiBold.ttf", 1, 2)


# --- Применение к узлам -------------------------------------------------------

## Label / Button: шрифт, размер, цвет одной строкой.
static func apply(c: Control, font: Font, size: int, color: Variant = null) -> void:
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", size)
	if color != null:
		c.add_theme_color_override("font_color", color)


## RichTextLabel книжным шрифтом: обычный, курсив, полужирный.
static func apply_book_rich(r: RichTextLabel, size: int, line_gap: int = 2) -> void:
	r.add_theme_font_override("normal_font", book())
	r.add_theme_font_override("italics_font", book_italic())
	r.add_theme_font_override("bold_font", book_bold())
	r.add_theme_font_override("bold_italics_font", book_italic())
	for k in ["normal_font_size", "italics_font_size", "bold_font_size", "bold_italics_font_size"]:
		r.add_theme_font_size_override(k, size)
	r.add_theme_constant_override("line_separation", line_gap)


## Шрифт по умолчанию для всего интерфейса: Golos Text. Вызывается один раз при старте
## (Settings._ready), до того как появятся окна. Меняет и ThemeDB.fallback_font, которым
## рисуют draw_string.
static func install_default_theme() -> void:
	ThemeDB.fallback_font = ui()
	ThemeDB.fallback_font_size = SIZE_UI
	var t := ThemeDB.get_default_theme()
	t.default_font = ui()
	t.default_font_size = SIZE_UI
