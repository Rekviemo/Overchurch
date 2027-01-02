class_name Paper
extends RefCounted
## Вид бумаги для текстов: лист писания по категории (летопись, свиток пророчества,
## карточка шифра…) и дневник. Картинки — assets/ui/paper/, генератор tools/art/paper.py.
## Один и тот же лист показывается при чтении в мире (<cat>.png, 448×280)
## и в дневнике на правой странице (<cat>_page.png, 240×264).
##
## Шрифты: если есть scripts/core/fonts.gd (тред шрифтов), берём роли оттуда,
## иначе остаётся шрифт по умолчанию.

const DIR := "res://assets/ui/paper/"
const READER_SIZE := Vector2(448, 280)
const PAGE_SIZE := Vector2(240, 264)
const INK := Color("2a1f16")
const INK_SOFT := Color("4a3a2a")
const INK_FADED := Color("8a7a60")
const ACCENT := Color("7a2f2b")

## margin — поля текста [слева, сверху, справа, снизу]; center — заголовок по центру.
const STYLES := {
	"chronicle": {"title": Color("3a2a1c"), "text": Color("2a1f16"), "margin": [38, 9, 40, 10], "center": false},
	"prophecy": {"title": Color("5a3a1c"), "text": Color("2a1f16"), "margin": [26, 26, 26, 18], "center": true},
	"cipher": {"title": Color("172233"), "text": Color("172233"), "margin": [10, 8, 16, 22], "center": false},
	"paradox": {"title": Color("2a1f16"), "text": Color("3a2a1c"), "margin": [22, 14, 44, 30], "center": false},
	"revelation": {"title": Color("f4c56a"), "text": Color("e6d7b0"), "margin": [20, 28, 20, 14], "center": true},
	"apocrypha": {"title": Color("44191f"), "text": Color("3a2a1c"), "margin": [16, 10, 24, 14], "center": false},
	"blank": {"title": Color("7a746a"), "text": Color("8a847a"), "margin": [16, 12, 16, 14], "center": true},
	"parable": {"title": Color("44191f"), "text": Color("2a1f16"), "margin": [16, 20, 16, 16], "center": true},
}

static var _tex: Dictionary = {}


static func style(category: String) -> Dictionary:
	return STYLES.get(category, STYLES["parable"])


static func texture(name: String) -> Texture2D:
	if not _tex.has(name):
		var p := DIR + name + ".png"
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


## Лист писания категории category: small — вариант для дневника.
static func sheet(category: String, small: bool = false) -> Texture2D:
	var c := category if STYLES.has(category) else "parable"
	var t := texture(c + ("_page" if small else ""))
	return t


static func stylebox(category: String, small: bool = false) -> StyleBox:
	var t := sheet(category, small)
	var m: Array = style(category)["margin"]
	if t == null:
		var f := StyleBoxFlat.new()
		f.bg_color = Color("#d8cba6")
		f.set_content_margin_all(14)
		return f
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.content_margin_left = m[0]
	sb.content_margin_top = m[1]
	sb.content_margin_right = m[2]
	sb.content_margin_bottom = m[3]
	return sb


# ---------------------------------------------------------------- шрифты

static func _fonts() -> Script:
	var p := "res://scripts/core/fonts.gd"
	return load(p) as Script if ResourceLoader.exists(p) else null


## Шрифт по роли: title, book, book_italic, quote, ui. null — шрифт по умолчанию.
static func font(role: String) -> Font:
	var f := _fonts()
	if f == null:
		return null
	var found := false
	for m in f.get_script_method_list():
		if String(m.get("name", "")) == role:
			found = true
			break
	if not found:
		return null
	var r: Variant = f.call(role)
	return r as Font


static func apply(c: Control, role: String, size: int, col: Color) -> void:
	var f := font(role)
	if c is RichTextLabel:
		if f:
			c.add_theme_font_override("normal_font", f)
		var b := font(role + "_bold")
		if b:
			c.add_theme_font_override("bold_font", b)
		var it := font(role + "_italic")
		if it:
			c.add_theme_font_override("italics_font", it)
		c.add_theme_font_size_override("normal_font_size", size)
		c.add_theme_font_size_override("bold_font_size", size)
		c.add_theme_font_size_override("italics_font_size", size)
		c.add_theme_color_override("default_color", col)
	else:
		if f:
			c.add_theme_font_override("font", f)
		c.add_theme_font_size_override("font_size", size)
		c.add_theme_color_override("font_color", col)
