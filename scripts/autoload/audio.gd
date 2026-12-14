extends Node
## Музыка и звуки. Audio.play_music(Audio.MUSIC_SACRED_SPACE)

signal music_started(path: String)

const MUSIC_SACRED_SPACE := "res://assets/audio/music/Sacred Space.mp3"
## id музыки из текстов (events play_music) → файл.
var MUSIC := {
	"sacred_space": MUSIC_SACRED_SPACE,
}
const SFX_DIR := "res://assets/audio/sfx"
const SFX_EXT: Array[String] = ["ogg", "wav", "mp3"]

var _missing_reported: Dictionary = {}

## Музыка играет по кругу: за LOOP_CROSSFADE секунд до конца трека тот же трек
## запускается с начала на втором плеере, и они плавно перетекают друг в друга.
const LOOP_CROSSFADE := 4.0
const SILENT_DB := -40.0

var _music: AudioStreamPlayer        # активный плеер
var _music_b: AudioStreamPlayer      # второй, для стыка петли
var _tween: Tween
var _loop_tween: Tween
var _looping := false
var _current_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = _make_music_player()
	_music_b = _make_music_player()


func _make_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Music"
	add_child(p)
	return p


func play_music(path: String, fade_in: float = 0.0, from_position: float = 0.0, loop: bool = true) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Музыка не найдена: %s" % path)
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_kill_tween()
	_kill_loop()
	_music_b.stop()
	_music_b.stream = null
	_looping = loop
	_current_path = path
	_music.stream = stream
	_music.volume_db = SILENT_DB if fade_in > 0.0 else 0.0
	_music.play(from_position)
	music_started.emit(path)
	if fade_in > 0.0:
		_tween = create_tween()
		_tween.tween_property(_music, "volume_db", 0.0, fade_in)


func _process(_delta: float) -> void:
	if not _looping or not _music.playing or _music.stream == null:
		return
	if _loop_tween and _loop_tween.is_valid():
		return
	var length := _music.stream.get_length()
	if length <= LOOP_CROSSFADE * 2.0:
		return
	if _music.get_playback_position() >= length - LOOP_CROSSFADE:
		_crossfade_loop()


## Стык петли: новый круг с начала нарастает, старый затихает.
func _crossfade_loop() -> void:
	var old := _music
	var fresh := _music_b
	fresh.stream = old.stream
	fresh.volume_db = SILENT_DB
	fresh.play(0.0)
	_music = fresh
	_music_b = old
	_kill_tween()
	_loop_tween = create_tween().set_parallel(true)
	_loop_tween.tween_property(fresh, "volume_db", 0.0, LOOP_CROSSFADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_loop_tween.tween_property(old, "volume_db", SILENT_DB, LOOP_CROSSFADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_loop_tween.chain().tween_callback(old.stop)


func stop_music(fade_out: float = 0.0) -> void:
	_kill_tween()
	_kill_loop()
	_looping = false
	_current_path = ""
	_music_b.stop()
	if fade_out <= 0.0:
		_music.stop()
		return
	_tween = create_tween()
	_tween.tween_property(_music, "volume_db", SILENT_DB, fade_out)
	_tween.tween_callback(_music.stop)


func is_music_playing() -> bool:
	return _music.playing


func music_position() -> float:
	return _music.get_playback_position()


## Трек по id с плавным переходом от текущего. Тот же трек уже играет — ничего не делаем.
func play_track(id: String, fade: float = 2.0) -> void:
	if not MUSIC.has(id):
		push_warning("Неизвестная музыка: %s" % id)
		return
	var path: String = MUSIC[id]
	if path == _current_path and _music.playing:
		return
	if not _music.playing or fade <= 0.0:
		play_music(path, fade)
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Музыка не найдена: %s" % path)
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_kill_tween()
	_kill_loop()
	var old := _music
	var fresh := _music_b
	fresh.stream = stream
	fresh.volume_db = SILENT_DB
	fresh.play()
	_music = fresh
	_music_b = old
	_looping = true
	_current_path = path
	music_started.emit(path)
	# Перекрёстный переход, через _loop_tween: пока он идёт, петля не перезапускается.
	_loop_tween = create_tween().set_parallel(true)
	_loop_tween.tween_property(fresh, "volume_db", 0.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_loop_tween.tween_property(old, "volume_db", SILENT_DB, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_loop_tween.chain().tween_callback(old.stop)


func play_music_id(id: String, fade_in: float = 0.0) -> void:
	if not MUSIC.has(id):
		push_warning("Неизвестная музыка: %s" % id)
		return
	play_music(MUSIC[id], fade_in)


## Звук по id: assets/audio/sfx/<id>.ogg|wav|mp3. Если файла ещё нет — тихо пропускаем.
func play_sfx_id(id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	for ext in SFX_EXT:
		var path := "%s/%s.%s" % [SFX_DIR, id, ext]
		if ResourceLoader.exists(path):
			play_sfx(path, volume_db, pitch)
			return
	if not _missing_reported.has(id):
		_missing_reported[id] = true
		print_verbose("Звука пока нет: %s" % id)


func play_sfx(path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Звук не найден: %s" % path)
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = &"SFX"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _exit_tree() -> void:
	# Освобождаем поток, чтобы при выходе не оставалось удерживаемых ресурсов.
	_kill_tween()
	_kill_loop()
	# И музыка, и недоигранные звуки: иначе при выходе остаются удерживаемые потоки.
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null


func _kill_loop() -> void:
	if _loop_tween and _loop_tween.is_valid():
		_loop_tween.kill()


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
