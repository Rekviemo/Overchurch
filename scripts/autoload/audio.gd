extends Node
## Музыка и звуки. Audio.play_music(Audio.MUSIC_SACRED_SPACE)

signal music_started(path: String)

const MUSIC_SACRED_SPACE := "res://assets/audio/music/Sacred Space.mp3"
## id музыки из текстов (events play_music) → файл.
const MUSIC := {
	"sacred_space": MUSIC_SACRED_SPACE,
}
const SFX_DIR := "res://assets/audio/sfx"
const SFX_EXT: Array[String] = ["ogg", "wav", "mp3"]

var _missing_reported: Dictionary = {}

var _music: AudioStreamPlayer
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)


func play_music(path: String, fade_in: float = 0.0, from_position: float = 0.0) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		push_error("Музыка не найдена: %s" % path)
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_kill_tween()
	_music.stream = stream
	_music.volume_db = -40.0 if fade_in > 0.0 else 0.0
	_music.play(from_position)
	music_started.emit(path)
	if fade_in > 0.0:
		_tween = create_tween()
		_tween.tween_property(_music, "volume_db", 0.0, fade_in)


func stop_music(fade_out: float = 0.0) -> void:
	_kill_tween()
	if fade_out <= 0.0:
		_music.stop()
		return
	_tween = create_tween()
	_tween.tween_property(_music, "volume_db", -40.0, fade_out)
	_tween.tween_callback(_music.stop)


func is_music_playing() -> bool:
	return _music.playing


func music_position() -> float:
	return _music.get_playback_position()


func play_music_id(id: String, fade_in: float = 0.0) -> void:
	if not MUSIC.has(id):
		push_warning("Неизвестная музыка: %s" % id)
		return
	play_music(MUSIC[id], fade_in)


## Звук по id: assets/audio/sfx/<id>.ogg|wav|mp3. Если файла ещё нет — тихо пропускаем.
func play_sfx_id(id: String, volume_db: float = 0.0) -> void:
	for ext in SFX_EXT:
		var path := "%s/%s.%s" % [SFX_DIR, id, ext]
		if ResourceLoader.exists(path):
			play_sfx(path, volume_db)
			return
	if not _missing_reported.has(id):
		_missing_reported[id] = true
		print_verbose("Звука пока нет: %s" % id)


func play_sfx(path: String, volume_db: float = 0.0) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Звук не найден: %s" % path)
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = &"SFX"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _exit_tree() -> void:
	# Освобождаем поток, чтобы при выходе не оставалось удерживаемых ресурсов.
	_kill_tween()
	if _music:
		_music.stop()
		_music.stream = null


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
