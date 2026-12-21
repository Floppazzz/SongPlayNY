extends Node2D

const SONGS_DIR := "res://songs"
const USER_SONGS_DIR := "user://songs"
const USER_MAPS_DIR := "user://maps"
const SETTINGS_FILE := "user://settings.cfg"
const BACKGROUND := Color("090a0f")
const PANEL := Color("15161e")
const PANEL_HOVER := Color("24252f")
const BORDER := Color("343540")
const PAPER := Color("f5f3ec")
const MUTED := Color("9697a2")
const GOLD := Color("f4c84e")
const CORAL := Color("ff6872")
const BASE_SIZE := Vector2(1920, 1080)
const MIN_WINDOW_SIZE := Vector2i(1280, 720)
const EDITOR_MARGIN := 40.0
const BALL_MARGIN := 0.012
const BALL_HALF_WIDTH_SECONDS := 0.12
# Скорость отклика шарика по вертикали (вверх/вниз), 1/сек.
const BALL_RESPONSE_UP := 5.0
const BALL_RESPONSE_DOWN := 6.0
const MAP_SCREEN_SECONDS := 7.0
const OBSTACLE_SHAPES := ["triangle", "trapezoid", "rectangle", "dome"]
# Версия формата экспортируемой карты (чтобы в будущем можно было менять формат).
const MAP_FORMAT_VERSION := 1
# Карты для обмена лежат в папке «Карты» в документах пользователя.
const MAP_EXPORT_DIR_NAME := "Голосовой форсаж"

var mode := "menu"
var tracks: Array[Dictionary] = []
var selected_song := 0
var default_settings := {
	"voice_enabled": true,
	"voice_sensitivity": 1.0,
	"volume": 0.8,
	"mic_device": "Default",
	"fullscreen": false,
	"lyric_offset": 0.0,
	"map_start_time": 0.0,
}
var settings := default_settings.duplicate()
var device_names := PackedStringArray()
var hitboxes: Dictionary = {}
var notice := ""
var notice_left := 0.0
var scroll := 0

var music: AudioStreamPlayer
var mic_player: AudioStreamPlayer
var mic_capture: AudioEffectCapture
var mic_level := 0.0
var noise_floor := 0.003
var voice_level_smooth := 0.0
var mic_live := false
var mic_attempted := false
var mic_wait_elapsed := 0.0
var mic_warning_shown := false
var mic_signal_seen := false
var mic_raw_level := 0.0
var input_device_names := PackedStringArray()
var input_mix_rate := 48000.0
var input_frames_grabbed := 0

var elapsed := 0.0
var duration := 180.0
var playback_start := 0.0
var playback_end := 0.0
var ball_y := 0.5
var target_y := 0.5
var music_clock := 0.0
var music_start_time := 0.0
var music_offset := 0.0
var music_clock_active := false
var obstacles: Array[Dictionary] = []
var corridor: Array[Vector2] = []
var lyrics: Array[Dictionary] = []
var score := 0
var countdown := 0.0
var is_paused := false
var editor_playing := false
var editor_side := "top"
var editor_shape := "triangle"
var editor_obstacle_width := 1.8
var editor_obstacle_depth := 0.16
var editor_selected_obstacle := -1
var editor_drag_obstacle := -1
var editor_drag_offset_time := 0.0
var editor_obstacles: Array[Dictionary] = []
var editor_lyrics: Array[Dictionary] = []
var editor_lyric_text := ""
var editor_lyric_line := 0
var editor_list_scroll := 0
var editor_list_rect := Rect2()
var editor_list_visible := 1
var editor_timeline_rect := Rect2()
var editor_trim_rect := Rect2()
var editor_field_rect := Rect2()
var editor_song_picker := false
var editor_song_scroll := 0
var editor_song_index := -1
var editor_import_picker := false
var editor_import_paths: Array[String] = []
var editor_import_scroll := 0
var editor_import_hover_index := -1
var editor_trim_start := 0.0
var editor_trim_end := 0.0
# С какого момента начинать заезд (секунды). Общий и для обычной игры, и для теста карты.
var map_start_time := 0.0
# Действие, которое выполняется в меню паузы при возврате из теста карты.
var pause_from_editor := false
var menu_song_filter := ""
var menu_song_filtered: Array[int] = []
var menu_song_scroll := 0
var menu_song_rect := Rect2()
var pause_menu := false
var pause_settings := false
var editor_text_edit: TextEdit
var rng := RandomNumberGenerator.new()

var font: Font


func _ready() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var window := get_window()
	window.min_size = MIN_WINDOW_SIZE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(BASE_SIZE)
	font = ThemeDB.fallback_font
	_setup_editor_text()
	_setup_audio()
	_load_settings()
	# Сначала переносим окно на нужный монитор (если задан SONGPLAY_SCREEN),
	# затем применяем полноэкранный режим — так он откроется на этом же мониторе.
	_place_window_on_screen()
	_apply_window_mode()
	_scan_songs()
	get_window().files_dropped.connect(_on_files_dropped)
	queue_redraw()


func _setup_editor_text() -> void:
	editor_text_edit = TextEdit.new()
	editor_text_edit.position = Vector2(EDITOR_MARGIN + 10.0, 216.0)
	editor_text_edit.size = Vector2(460, 120)
	editor_text_edit.placeholder_text = "Вставь текст песни: одна строка — одна строка."
	editor_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor_text_edit.add_theme_font_size_override("font_size", 14)
	editor_text_edit.add_theme_color_override("font_color", PAPER)
	editor_text_edit.add_theme_color_override("font_placeholder_color", MUTED)
	editor_text_edit.add_theme_color_override("caret_color", GOLD)
	editor_text_edit.add_theme_color_override("selection_color", Color(0.96, 0.78, 0.31, 0.3))
	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color("101119")
	normal_style.border_color = BORDER
	normal_style.set_border_width_all(1)
	normal_style.set_corner_radius_all(8)
	normal_style.content_margin_left = 10.0
	normal_style.content_margin_right = 10.0
	normal_style.content_margin_top = 8.0
	normal_style.content_margin_bottom = 8.0
	var focus_style := normal_style.duplicate()
	focus_style.border_color = GOLD
	editor_text_edit.add_theme_stylebox_override("normal", normal_style)
	editor_text_edit.add_theme_stylebox_override("focus", focus_style)
	editor_text_edit.text_changed.connect(_on_editor_text_changed)
	editor_text_edit.visible = false
	add_child(editor_text_edit)


func _apply_window_mode() -> void:
	var window := get_window()
	if bool(settings.fullscreen):
		window.mode = Window.MODE_FULLSCREEN
	else:
		if window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			window.mode = Window.MODE_WINDOWED
		window.size = Vector2i(BASE_SIZE)
	_place_window_on_screen()


func _place_window_on_screen() -> void:
	# Позволяет запускать/перемещать окно на нужный монитор через переменную окружения
	# SONGPLAY_SCREEN (номер экрана: 0 — основной, 1 — второй и т.д.).
	if not OS.has_environment("SONGPLAY_SCREEN"):
		return
	var screen_text := OS.get_environment("SONGPLAY_SCREEN").strip_edges()
	if not screen_text.is_valid_int():
		return
	var screen_count := DisplayServer.get_screen_count()
	if screen_count <= 1:
		return
	var screen_index := clampi(screen_text.to_int(), 0, screen_count - 1)
	var window := get_window()
	if window.mode == Window.MODE_WINDOWED:
		window.current_screen = screen_index
		var usable := DisplayServer.screen_get_usable_rect(screen_index)
		var target_size := window.size
		window.position = usable.position + Vector2i(maxi(0, (usable.size.x - target_size.x) / 2), maxi(0, (usable.size.y - target_size.y) / 2))


func _process(delta: float) -> void:
	_read_microphone(delta)
	if mode == "countdown":
		countdown -= delta
		if countdown <= 0.0:
			mode = "game"
			countdown = 0.0
			music.stream_paused = false
			_start_music_clock(elapsed)
			if elapsed >= playback_end:
				elapsed = playback_end
				_finish(true)
	elif mode == "map_editor":
		if editor_playing:
			elapsed = minf(duration, _music_time())
			if elapsed >= minf(duration, playback_end):
				elapsed = minf(duration, playback_end)
				editor_playing = false
				music.stop()
	elif mode == "game" and not is_paused:
		elapsed = _music_time()
		if elapsed >= playback_end:
			elapsed = playback_end
			_finish(true)
			return
		if bool(settings.voice_enabled) and (mic_live or mic_attempted):
			target_y = lerpf(1.0, 0.0, _voice_strength())
		# Шарик реагирует на голос заметно быстрее по вертикали: подъём и спуск
		# проходят в несколько раз бодрее, чем раньше.
		var response := BALL_RESPONSE_UP if target_y < ball_y else BALL_RESPONSE_DOWN
		ball_y = lerpf(ball_y, target_y, 1.0 - exp(-response * delta))
		# Пол и потолок трассы (0 и 1) — не препятствия: шарик может касаться их и скользить по ним.
		# Разбиться можно только о выступы-препятствия, которые сужают коридор.
		ball_y = clampf(ball_y, 0.0, 1.0)
		if _obstacle_at(elapsed, ball_y):
			_finish(false)
		elif elapsed >= duration:
			_finish(true)
		else:
			score = _obstacles_cleared()
	if notice_left > 0.0:
		notice_left -= delta
	queue_redraw()


func _voice_strength() -> float:
	# Громкость голоса сглаживается по времени, чтобы шарик не дёргался от
	# отдельных всплесков и пропусков сэмплов (в том числе после захвата микрофона).
	var level := maxf(voice_level_smooth, maxf(mic_level, mic_raw_level))
	var threshold := maxf(0.008, noise_floor * 2.5)
	var span := maxf(0.05, 0.18 / clampf(float(settings.voice_sensitivity), 0.5, 2.0))
	return clampf((level - threshold) / span, 0.0, 1.0)


func _start_music_clock(offset := 0.0) -> void:
	music_offset = maxf(0.0, offset)
	music_start_time = Time.get_ticks_usec() / 1000000.0
	music_clock = music_offset
	music_clock_active = true


func _resume_music_clock() -> void:
	# При возобновлении после паузы/окна паузы звук продолжает играть с места,
	# где остановился, поэтому часы перезапускаем от текущего времени.
	if music != null and music.playing:
		_start_music_clock(elapsed)


func _music_time() -> float:
	# Время ведём по монотонным часам, синхронизируя со звуком: get_playback_position()
	# у AudioStreamPlayer может отставать/дёргаться на старте, из-за чего полоска и
	# препятствия раньше шли рывками.
	if music == null or not music.playing:
		return elapsed
	if not music_clock_active:
		_start_music_clock(elapsed)
	var now := Time.get_ticks_usec() / 1000000.0
	var clock_pos := music_offset + (now - music_start_time)
	var audio_pos := maxf(0.0, music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
	if absf(clock_pos - audio_pos) > 0.25:
		# Сильное расхождение (например, буферизация) — подтягиваем часы к звуку.
		music_offset = audio_pos
		music_start_time = now
		music_clock = audio_pos
	else:
		music_clock = clock_pos
	return clampf(maxf(music_clock, 0.0), 0.0, maxf(duration, 0.0))


func _draw() -> void:
	hitboxes.clear()
	# Реальный размер видимой области в единицах базового разрешения:
	# при растяжении/полном экране (aspect expand) он может быть больше BASE_SIZE.
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	match mode:
		"menu": _draw_menu(size)
		"songs": _draw_songs(size)
		"settings": _draw_settings(size)
		"map_editor": _draw_map_editor(size)
		"game", "countdown": _draw_game(size)
		_: _draw_result(size)
	var pause_panel_hit := pause_menu
	if editor_text_edit != null:
		editor_text_edit.visible = mode == "map_editor" and not editor_song_picker and not editor_import_picker
	if pause_panel_hit:
		# В меню паузы активны только его кнопки (или настройки паузы).
		for key in hitboxes.keys():
			var hit_id := str(key)
			if pause_settings:
				var keep := hit_id == "pause_settings_back" or hit_id.begins_with("setting_")
				if not keep:
					hitboxes.erase(key)
			else:
				if hit_id != "pause_continue" and hit_id != "pause_restart" and hit_id != "pause_settings" and hit_id != "pause_main_menu":
					hitboxes.erase(key)
	if notice_left > 0.0 and not notice.is_empty() and not (mode in ["game", "countdown"] and not is_paused) and mode != "settings" and not (pause_menu and not pause_settings):
		if mode == "map_editor":
			var toast_w := minf(520.0, size.x * 0.42)
			var toast := Rect2(size.x - toast_w - 18.0, 12.0, toast_w, 42.0)
			draw_rect(toast, Color("15161e"), true, -1.0, 8.0)
			draw_rect(toast, BORDER, false, 1.0, 8.0)
			var toast_text := _ellipsize(notice, maxi(12, int((toast_w - 24.0) / 7.5)))
			draw_string(font, Vector2(toast.position.x + 12.0, toast.position.y + 26.0), toast_text, HORIZONTAL_ALIGNMENT_LEFT, toast.size.x - 24.0, 12, CORAL)
		else:
			_center_text(notice, Vector2(size.x * 0.5, size.y - 25.0), 14, CORAL)


func _header(size: Vector2) -> void:
	draw_line(Vector2(0, 67), Vector2(size.x, 67), Color("292a32"), 1.0, true)
	draw_rect(Rect2(28, 19, 30, 30), GOLD, true)
	draw_circle(Vector2(43, 34), 9.0, BACKGROUND)
	draw_circle(Vector2(43, 34), 3.2, GOLD)
	draw_string(font, Vector2(70, 39), "ГОЛОСОВОЙ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
	draw_string(font, Vector2(166, 39), "ФОРСАЖ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)


func _draw_menu(size: Vector2) -> void:
	_header(size)
	draw_string(font, Vector2(36, 111), "МУЗЫКАЛЬНАЯ ИГРА С УПРАВЛЕНИЕМ ГОЛОСОМ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(font, Vector2(32, 190), "Голосовой", HORIZONTAL_ALIGNMENT_LEFT, -1, 49, PAPER)
	draw_string(font, Vector2(32, 242), "форсаж", HORIZONTAL_ALIGNMENT_LEFT, -1, 49, GOLD)
	draw_string(font, Vector2(38, 280), "Пой, чтобы вести шарик по трассе.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, MUTED)
	draw_string(font, Vector2(38, 306), "Избегай стен и дойди до конца песни.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, MUTED)
	var center := Vector2(size.x * 0.32, size.y * 0.64)
	var radius := minf(195.0, minf(size.x * 0.2, size.y * 0.25))
	_draw_record(center, radius)
	if not tracks.is_empty():
		_center_text(_ellipsize(str(tracks[selected_song].title), 37), Vector2(center.x, center.y + radius + 23), 13, MUTED)
	var x := maxf(size.x * 0.61, center.x + radius + 42.0)
	var w := minf(330.0, size.x - x - 36.0)
	var y := size.y * 0.34
	_button("play", Rect2(x, y, w, 52), "ИГРАТЬ", true)
	_button("songs", Rect2(x, y + 68, w, 52), "ВЫБОР ПЕСНИ")
	_button("settings", Rect2(x, y + 136, w, 52), "НАСТРОЙКИ")
	_button("map_editor", Rect2(x, y + 204, w, 52), "СОЗДАТЬ КАРТУ")
	_button("exit", Rect2(x, y + 272, w, 52), "ВЫХОД")
	draw_string(font, Vector2(x, y + 350), "Песен в библиотеке: %d" % tracks.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)


func _draw_record(center: Vector2, radius: float) -> void:
	draw_circle(center + Vector2(10, 14), radius, Color(0, 0, 0, 0.65))
	draw_circle(center, radius, Color("08090b"))
	draw_arc(center, radius - 4.0, 0.0, TAU, 200, Color("44444a"), 2.0, true)
	for i in range(31):
		var groove := radius - 13.0 - float(i) * 4.0
		if groove < radius * 0.39:
			break
		var shade := 0.11 + float(i % 3) * 0.018
		draw_arc(center, groove, 0.0, TAU, 180, Color(shade, shade, shade + 0.015, 0.96), 1.0, true)
	draw_arc(center, radius - 10.0, 0.0, TAU, 180, Color("59595f"), 1.0, true)
	var label_radius := radius * 0.35
	draw_circle(center, label_radius + 3.0, Color("b73843"))
	draw_circle(center, label_radius, CORAL)
	_center_text("ГОЛОСОВОЙ", center + Vector2(0, -22), 10, Color("4d171c"))
	_center_text("♫", center + Vector2(0, 7), 27, PAPER)
	_center_text("ФОРСАЖ", center + Vector2(0, 34), 10, Color("4d171c"))
	draw_circle(center, 4.0, BACKGROUND)


func _draw_songs(size: Vector2) -> void:
	_header(size)
	draw_string(font, Vector2(31, 103), "ВЫБОР ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(font, Vector2(28, 153), "Твоя коллекция", HORIZONTAL_ALIGNMENT_LEFT, -1, 39, PAPER)
	draw_string(font, Vector2(32, 182), "Песни и тексты синхронизируются по одинаковому имени файла.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	_button("songs_back", Rect2(size.x - 155, 82, 125, 34), "В МЕНЮ")
	var list := Rect2(25, 210, minf(465.0, size.x * 0.39), size.y - 242)
	_panel(list)
	draw_string(font, list.position + Vector2(18, 31), "ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	var row_h := 60.0
	var visible := maxi(1, int((list.size.y - 125.0) / row_h))
	var start := clampi(scroll, 0, maxi(0, tracks.size() - visible))
	for i in range(start, mini(tracks.size(), start + visible)):
		var row := Rect2(list.position + Vector2(12, 48 + (i - start) * row_h), Vector2(list.size.x - 24, 52))
		_panel(row, Color("24291e") if i == selected_song else PANEL_HOVER)
		if i == selected_song:
			draw_rect(row, Color("778e43"), false, 1.0, 8.0)
		draw_circle(row.position + Vector2(26, 26), 17, [GOLD, Color("a182ff"), CORAL][i % 3])
		_center_text("♫", row.position + Vector2(26, 26), 15, BACKGROUND)
		draw_string(font, row.position + Vector2(52, 22), _ellipsize(str(tracks[i].title), 40), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 74, 13, PAPER)
		var lyrics_badge := "LRC" if str(tracks[i].lyrics).get_extension().to_lower() == "lrc" else ("TXT" if not str(tracks[i].lyrics).is_empty() else "НЕТ ТЕКСТА")
		draw_string(font, row.position + Vector2(52, 41), "%s  ·  %s" % [_clock(float(tracks[i].duration)), lyrics_badge], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
		_add_hit("song_%d" % i, row)
	_button("add_song", Rect2(list.position + Vector2(14, list.size.y - 57), Vector2(list.size.x - 28, 39)), "ОТКРЫТЬ ПАПКУ С ПЕСНЯМИ", true)
	var preview := Rect2(list.end.x + 18, 210, size.x - list.end.x - 43, size.y - 242)
	_panel(preview)
	_draw_corridor(preview.grow(-1), true)
	if tracks.is_empty():
		_center_text("Добавь аудио и текст в папку:\n" + ProjectSettings.globalize_path(SONGS_DIR), preview.get_center(), 14, PAPER)
	else:
		_center_text("ВЫБРАННЫЙ ТРЕК", Vector2(preview.get_center().x, preview.position.y + 36), 11, MUTED)
		_center_text(_ellipsize(str(tracks[selected_song].title), 37), preview.get_center(), 19, PAPER)
		_button("start_selected", Rect2(preview.end.x - 153, preview.end.y - 56, 133, 39), "СТАРТ", true)


func _draw_map_editor(size: Vector2) -> void:
	_header(size)
	var margin := 32.0
	var right := size.x - margin
	var left_width := clampf(size.x * 0.30, 360.0, 500.0)
	var gap := 16.0
	var field_x := margin + left_width + gap
	var field_width := right - field_x
	var main_top := 128.0
	var main_bottom := size.y - 248.0
	var main_height := maxf(220.0, main_bottom - main_top)
	var song_y := main_top + 2.0
	var song_h := 30.0
	var field_header := Rect2(field_x, song_y, field_width, 28.0)
	var field := Rect2(field_x, field_header.end.y + 4.0, field_width, maxf(120.0, main_bottom - field_header.end.y - 4.0))
	editor_field_rect = field
	var timeline := Rect2(margin, size.y - 224.0, size.x - margin * 2.0, 18.0)
	editor_timeline_rect = timeline
	var controls_y := size.y - 145.0
	var obstacle_y := size.y - 50.0
	var trim_y := size.y - 102.0

	if not tracks.is_empty():
		_center_text(_ellipsize(str(tracks[selected_song].title), 60), Vector2(size.x * 0.5, 83.0), 12, MUTED)
	_center_text("РЕДАКТОР КАРТЫ", Vector2(size.x * 0.5, 105.0), 20, PAPER)

	# Панель текста и строк занимает фиксированную колонку, чтобы ширина трассы оставалась удобной.
	var left_panel := Rect2(margin, main_top, left_width, main_height)
	_panel(left_panel, Color("101119"))
	_button("editor_song_prev", Rect2(margin + 8.0, song_y, 30.0, song_h), "‹")
	var song_name := str(tracks[selected_song].title) if not tracks.is_empty() else "Нет песен"
	_button("editor_song_pick", Rect2(margin + 44.0, song_y, left_width - 88.0, song_h), "♪ " + _ellipsize(song_name, 46))
	_button("editor_song_next", Rect2(margin + left_width - 38.0, song_y, 30.0, song_h), "›")
	draw_string(font, Vector2(margin + 12.0, main_top + 70.0), "ТЕКСТ ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	var hint := "Вставь текст и отмечай строки под музыку"
	draw_string(font, Vector2(margin + 12.0, main_top + 88.0), hint, HORIZONTAL_ALIGNMENT_LEFT, left_width - 24.0, 10, MUTED)
	var text_y := main_top + 98.0
	var text_h := clampf(main_height * 0.25, 78.0, 126.0)
	editor_text_edit.position = Vector2(margin + 10.0, text_y)
	editor_text_edit.size = Vector2(left_width - 20.0, text_h)
	var list_y := text_y + text_h + 10.0
	var actions_y := main_bottom - 38.0
	var list_rect := Rect2(margin + 8.0, list_y, left_width - 16.0, maxf(76.0, actions_y - list_y - 8.0))
	editor_list_rect = list_rect
	_panel(list_rect, Color("0e0f16"))
	var timed_count := 0
	for line in editor_lyrics:
		if float(line.time) >= 0.0:
			timed_count += 1
	draw_string(font, list_rect.position + Vector2(10.0, 20.0), "%d / %d СТРОК" % [timed_count, editor_lyrics.size()], HORIZONTAL_ALIGNMENT_LEFT, 110.0, 10, MUTED)
	_button("editor_line_minus", Rect2(list_rect.end.x - 170.0, list_rect.position.y + 4.0, 48.0, 22.0), "−0.1")
	_button("editor_line_plus", Rect2(list_rect.end.x - 116.0, list_rect.position.y + 4.0, 48.0, 22.0), "+0.1")
	_button("editor_line_clear", Rect2(list_rect.end.x - 62.0, list_rect.position.y + 4.0, 56.0, 22.0), "СБРОС")
	var row_h := 26.0
	var list_top := list_rect.position.y + 31.0
	var visible := maxi(1, int((list_rect.size.y - 36.0) / row_h))
	editor_list_visible = visible
	if editor_lyric_line < 0:
		editor_lyric_line = 0
	if editor_lyric_line >= editor_lyrics.size():
		editor_lyric_line = maxi(0, editor_lyrics.size() - 1)
	if editor_lyric_line < editor_list_scroll:
		editor_list_scroll = editor_lyric_line
	elif editor_lyric_line >= editor_list_scroll + visible:
		editor_list_scroll = editor_lyric_line - visible + 1
	editor_list_scroll = clampi(editor_list_scroll, 0, maxi(0, editor_lyrics.size() - visible))
	if editor_lyrics.is_empty():
		_center_text("Вставь текст песни выше", Vector2(list_rect.get_center().x, list_top + 24.0), 11, MUTED)
	else:
		for row_index in range(editor_list_scroll, mini(editor_lyrics.size(), editor_list_scroll + visible)):
			var line: Dictionary = editor_lyrics[row_index]
			var row := Rect2(list_rect.position.x + 5.0, list_top + float(row_index - editor_list_scroll) * row_h, list_rect.size.x - 10.0, row_h - 2.0)
			var selected := row_index == editor_lyric_line
			if selected:
				draw_rect(row, Color("24291e"), true)
				draw_rect(row, Color("778e43"), false, 1.0)
			elif row.has_point(get_local_mouse_position()):
				draw_rect(row, Color(1, 1, 1, 0.05), true)
			var stamp := _clock_ms(float(line.time)) if float(line.time) >= 0.0 else "без времени"
			draw_string(font, row.position + Vector2(7.0, 16.0), stamp, HORIZONTAL_ALIGNMENT_LEFT, 82.0, 10, GOLD if float(line.time) >= 0.0 else MUTED)
			draw_string(font, row.position + Vector2(91.0, 16.0), _ellipsize(str(line.text), 48), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 98.0, 11, PAPER if selected else Color("d7d5cf"))
			_add_hit("editor_line_%d" % row_index, row)
	var lyric_w := (left_width - 24.0) / 3.0
	_button("editor_add_lyric", Rect2(margin + 8.0, actions_y, lyric_w, 32.0), "ОТМЕТИТЬ", true)
	_button("editor_distribute_lyrics", Rect2(margin + 12.0 + lyric_w, actions_y, lyric_w, 32.0), "РАСПРЕДЕЛИТЬ")
	_button("editor_save_lyrics", Rect2(margin + 16.0 + lyric_w * 2.0, actions_y, lyric_w, 32.0), "СОХРАНИТЬ ТЕКСТ")

	# Заголовок трассы объединяет подсказку и частые действия, не перекрывая само поле.
	draw_rect(field_header, Color("0e0f16"), true, -1.0, 7.0)
	draw_rect(field_header, BORDER, false, 1.0, 7.0)
	var toolbar_right := field_header.end.x - 6.0
	var toolbar_y := field_header.position.y + 2.0
	var toolbar_h := 24.0
	var toolbar_items := [
		["editor_export", "ЭКСПОРТ", 82.0],
		["editor_import", "ИМПОРТ", 78.0],
		["editor_open_maps_folder", "ПАПКА", 66.0],
		["editor_save", "СОХРАНИТЬ", 94.0],
		["editor_test", "ТЕСТ", 58.0],
	]
	for item in toolbar_items:
		var item_width: float = item[2]
		toolbar_right -= item_width
		_button(str(item[0]), Rect2(toolbar_right, toolbar_y, item_width, toolbar_h), str(item[1]), str(item[0]) == "editor_save")
		toolbar_right -= 4.0
	var obstacle_count := "%d ВЫСТУПОВ" % editor_obstacles.size()
	draw_string(font, Vector2(field_header.position.x + 10.0, field_header.position.y + 18.0), obstacle_count, HORIZONTAL_ALIGNMENT_LEFT, maxf(70.0, toolbar_right - field_header.position.x - 18.0), 10, GOLD if not editor_obstacles.is_empty() else MUTED)
	_panel(field, Color("0e0f16"))
	_draw_corridor(field.grow(-1.0), true)
	var selected_obstacle := editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size()

	# Метки песни и выступов читаются независимо друг от друга на общей шкале.
	draw_rect(timeline, Color("30313b"), true, -1.0, 7.0)
	for obstacle_index in range(editor_obstacles.size()):
		var obstacle: Dictionary = editor_obstacles[obstacle_index]
		var fraction := clampf(float(obstacle.time) / maxf(duration, 1.0), 0.0, 1.0)
		var marker_x := timeline.position.x + timeline.size.x * fraction
		var obstacle_selected := obstacle_index == editor_selected_obstacle
		draw_rect(Rect2(marker_x - 2.0, timeline.position.y - 3.0, 4.0, timeline.size.y + 6.0), PAPER if obstacle_selected else GOLD, true)
		_add_hit("editor_obstacle_marker_%d" % obstacle_index, Rect2(marker_x - 7.0, timeline.position.y - 5.0, 14.0, timeline.size.y + 10.0))
	for line in editor_lyrics:
		if float(line.time) < 0.0:
			continue
		var lyric_x := timeline.position.x + timeline.size.x * clampf(float(line.time) / maxf(duration, 1.0), 0.0, 1.0)
		draw_circle(Vector2(lyric_x, timeline.get_center().y), 4.0, CORAL)
	var progress_x := timeline.position.x + timeline.size.x * clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
	draw_line(Vector2(progress_x, timeline.position.y - 5.0), Vector2(progress_x, timeline.end.y + 5.0), Color("ffffff"), 2.0)
	var start_x := timeline.position.x + timeline.size.x * clampf(map_start_time / maxf(duration, 1.0), 0.0, 1.0)
	draw_line(Vector2(start_x, timeline.position.y - 7.0), Vector2(start_x, timeline.end.y + 7.0), Color("6fd36f"), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(start_x, timeline.position.y - 7.0), Vector2(start_x + 12.0, timeline.position.y - 3.0), Vector2(start_x, timeline.position.y + 1.0)]), Color("6fd36f"))
	_add_hit("editor_timeline", timeline.grow(8.0))
	_center_text("ОТРЕЗОК %s — %s" % [_clock_ms(editor_trim_start), _clock_ms(editor_trim_end)], Vector2(size.x * 0.5, timeline.position.y - 16.0), 12, GOLD)
	_center_text("ВРЕМЯ %s / %s" % [_clock(elapsed), _clock(duration)], Vector2(size.x * 0.5, size.y - 192.0), 14, MUTED)
	if not editor_import_picker:
		var preview_line := _lyric_now()
		if preview_line.is_empty() and not editor_lyrics.is_empty() and editor_lyric_line >= 0 and editor_lyric_line < editor_lyrics.size():
			var selected_line: Dictionary = editor_lyrics[editor_lyric_line]
			var selected_stamp := _clock_ms(float(selected_line.time)) if float(selected_line.time) >= 0.0 else "без времени"
			preview_line = "ВЫБРАНО [%s] %s" % [selected_stamp, str(selected_line.text)]
		if preview_line.is_empty():
			preview_line = "Добавь текст песни в левую панель"
		var preview_font_size := 19
		var preview_max_width := size.x - margin * 2.0
		while preview_font_size > 12 and font.get_string_size(preview_line, HORIZONTAL_ALIGNMENT_LEFT, -1, preview_font_size).x > preview_max_width:
			preview_font_size -= 1
		var preview_text := preview_line
		if preview_font_size <= 12:
			var char_w := font.get_string_size("М", HORIZONTAL_ALIGNMENT_LEFT, -1, preview_font_size).x + 0.5
			preview_text = _ellipsize(preview_line, maxi(10, int(preview_max_width / char_w)))
		_center_text(preview_text, Vector2(size.x * 0.5, size.y - 163.0), preview_font_size, GOLD if not editor_lyrics.is_empty() else MUTED)

	# Верхняя строка дока — прослушивание и точная установка старта заезда.
	_button("editor_back", Rect2(margin, controls_y, 86.0, 34.0), "НАЗАД")
	_button("editor_seek_back", Rect2(margin + 92.0, controls_y, 62.0, 34.0), "−5 СЕК")
	_button("editor_play", Rect2(margin + 160.0, controls_y, 112.0, 34.0), "СТОП" if editor_playing else "СЛУШАТЬ", true)
	_button("editor_seek_forward", Rect2(margin + 278.0, controls_y, 62.0, 34.0), "+5 СЕК")
	var start_clock := _clock_ms(map_start_time)
	var start_w := font.get_string_size(start_clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var start_group_w := 28.0 + 8.0 + start_w + 8.0 + 28.0 + 8.0 + 132.0 + 6.0 + 68.0
	var start_group_x := right - start_group_w
	draw_string(font, Vector2(start_group_x, controls_y - 4.0), "СТАРТ ЗАЕЗДА", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
	_button("editor_start_minus", Rect2(start_group_x, controls_y + 3.0, 28.0, 28.0), "−1")
	_center_text(start_clock, Vector2(start_group_x + 36.0 + start_w * 0.5, controls_y + 17.0), 12, GOLD)
	_button("editor_start_plus", Rect2(start_group_x + 44.0 + start_w, controls_y + 3.0, 28.0, 28.0), "+1")
	var start_here_x := start_group_x + 80.0 + start_w
	_button("editor_start_here", Rect2(start_here_x, controls_y + 3.0, 132.0, 28.0), "С ТЕКУЩЕГО")
	_button("editor_start_clear", Rect2(start_here_x + 138.0, controls_y + 3.0, 68.0, 28.0), "С НУЛЯ")

	# Отрезок исходной песни ограничивает аудио разметки, не меняя длительность карты.
	var trim_label := "ОБРЕЗКА ПЕСНИ · ПЛЮС · %s — %s" % [_clock_ms(editor_trim_start), _clock_ms(editor_trim_end)]
	draw_string(font, Vector2(margin + 6.0, trim_y + 14.0), trim_label, HORIZONTAL_ALIGNMENT_LEFT, 500.0, 9, MUTED)
	_button("editor_trim_mark_start", Rect2(right - 294.0, trim_y - 2.0, 142.0, 24.0), "НАЧАЛО = ТЕКУЩЕЕ")
	_button("editor_trim_mark_end", Rect2(right - 146.0, trim_y - 2.0, 142.0, 24.0), "КОНЕЦ = ТЕКУЩЕЕ")
	var trim_bar := Rect2(margin, trim_y + 22.0, size.x - margin * 2.0, 12.0)
	editor_trim_rect = trim_bar
	draw_rect(trim_bar, Color("30313b"), true, -1.0, 6.0)
	var trim_start_x := trim_bar.position.x + trim_bar.size.x * clampf(editor_trim_start / maxf(duration, 1.0), 0.0, 1.0)
	var trim_end_x := trim_bar.position.x + trim_bar.size.x * clampf(editor_trim_end / maxf(duration, 1.0), 0.0, 1.0)
	draw_rect(Rect2(trim_start_x, trim_bar.position.y, maxf(2.0, trim_end_x - trim_start_x), trim_bar.size.y), Color("8b7130"), true)
	draw_line(Vector2(trim_start_x, trim_bar.position.y - 4.0), Vector2(trim_start_x, trim_bar.end.y + 4.0), GOLD, 3.0)
	draw_line(Vector2(trim_end_x, trim_bar.position.y - 4.0), Vector2(trim_end_x, trim_bar.end.y + 4.0), GOLD, 3.0)
	_add_hit("editor_trim_timeline", trim_bar.grow(5.0))

	# Нижняя строка держит создание и настройку выступа в одном месте.
	var shown_side := editor_side
	var shown_shape := editor_shape
	var shown_width := float(editor_obstacle_width)
	var shown_depth := float(editor_obstacle_depth)
	if selected_obstacle:
		var selected_data: Dictionary = editor_obstacles[editor_selected_obstacle]
		shown_width = float(selected_data.width)
		shown_depth = float(selected_data.depth)
		shown_side = str(selected_data.side)
		shown_shape = str(selected_data.shape)
	var obstacle_bar := Rect2(margin, obstacle_y - 4.0, size.x - margin * 2.0, 44.0)
	draw_rect(obstacle_bar, Color("0e0f16"), true, -1.0, 9.0)
	draw_rect(obstacle_bar, BORDER, false, 1.0, 9.0)
	_button("editor_add", Rect2(margin + 6.0, obstacle_y, 138.0, 34.0), "ДОБАВИТЬ ВЫСТУП", true)
	_button("editor_remove", Rect2(margin + 150.0, obstacle_y, 158.0, 34.0), "УДАЛИТЬ ВЫБРАННЫЙ" if selected_obstacle else "УДАЛИТЬ ПОСЛЕДНИЙ")
	_button("editor_side", Rect2(margin + 314.0, obstacle_y, 88.0, 34.0), "СВЕРХУ" if shown_side == "top" else "СНИЗУ")
	_button("editor_shape", Rect2(margin + 408.0, obstacle_y, 132.0, 34.0), _shape_label(shown_shape))
	var params_x := right - 224.0
	draw_line(Vector2(params_x - 10.0, obstacle_y + 5.0), Vector2(params_x - 10.0, obstacle_y + 30.0), BORDER, 1.0)
	_button("editor_obs_width_minus", Rect2(params_x, obstacle_y, 24.0, 34.0), "−")
	_center_text("%.1f с" % shown_width, Vector2(params_x + 54.0, obstacle_y + 17.0), 11, GOLD)
	_button("editor_obs_width_plus", Rect2(params_x + 84.0, obstacle_y, 24.0, 34.0), "+")
	_button("editor_obs_depth_minus", Rect2(params_x + 116.0, obstacle_y, 24.0, 34.0), "−")
	_center_text("%d%%" % roundi(shown_depth * 100.0), Vector2(params_x + 170.0, obstacle_y + 17.0), 11, GOLD)
	_button("editor_obs_depth_plus", Rect2(params_x + 200.0, obstacle_y, 24.0, 34.0), "+")

	if not editor_song_picker:
		for obstacle_index in range(editor_obstacles.size()):
			var hit_rect := _obstacle_screen_rect(field.grow(-1.0), editor_obstacles[obstacle_index])
			if hit_rect.size.x > 0.0:
				_add_hit("editor_obstacle_%d" % obstacle_index, hit_rect)
	if editor_song_picker:
		_draw_editor_song_picker(size)
		for key in hitboxes.keys():
			var hit_id := str(key)
			if not hit_id.begins_with("editor_song_") and not hit_id.begins_with("editor_pick_song_"):
				hitboxes.erase(key)
	elif editor_import_picker:
		_draw_editor_import_picker(size)
		for key in hitboxes.keys():
			var hit_id := str(key)
			if not hit_id.begins_with("editor_import_"):
				hitboxes.erase(key)


func _draw_editor_import_picker(size: Vector2) -> void:
	editor_import_hover_index = -1
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.72), true)
	var panel := Rect2(size.x * 0.5 - 330.0, 150.0, 660.0, size.y - 300.0)
	_panel(panel, Color("15161e"))
	_center_text("ИМПОРТ КАРТЫ", Vector2(panel.get_center().x, panel.position.y + 26.0), 14, GOLD)
	_button("editor_import_picker_close", Rect2(panel.end.x - 110.0, panel.position.y + 12.0, 94.0, 28.0), "ЗАКРЫТЬ")
	if editor_import_paths.is_empty():
		_center_text("В папке нет файлов карт", panel.get_center(), 14, MUTED)
		return
	var row_h := 48.0
	var list_top := panel.position.y + 52.0
	var visible := maxi(1, int((panel.size.y - 72.0) / row_h))
	editor_import_scroll = clampi(editor_import_scroll, 0, maxi(0, editor_import_paths.size() - visible))
	for i in range(editor_import_scroll, mini(editor_import_paths.size(), editor_import_scroll + visible)):
		var path := editor_import_paths[i]
		var row := Rect2(panel.position.x + 14.0, list_top + float(i - editor_import_scroll) * row_h, panel.size.x - 28.0, row_h - 5.0)
		if row.has_point(get_local_mouse_position()):
			editor_import_hover_index = i
		var document := _parse_map_document(FileAccess.get_file_as_string(path))
		var source_song := str(document.get("song_title", document.get("song", "Карта без названия")))
		var count := (document.get("obstacles", []) as Array).size()
		var current_group := _map_group_key(str(tracks[selected_song].id)) if not tracks.is_empty() else ""
		var same_song := _song_pair_key(source_song) == current_group
		draw_rect(row, Color("24291e") if row.has_point(get_local_mouse_position()) else Color("20212b"), true)
		draw_rect(row, Color("778e43") if row.has_point(get_local_mouse_position()) else BORDER, false, 1.0)
		var song_label := source_song + (" · КАРТА ЭТОЙ ПЕСНИ" if same_song else "")
		draw_string(font, row.position + Vector2(12, 18), _ellipsize(song_label, 58), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24, 12, PAPER)
		var mismatch := absf(float(document.get("duration", 0.0)) - duration) > 0.5
		var subtitle := "%d выступов · %s" % [count, path.get_file()]
		if mismatch:
			subtitle += " · другая длительность"
		draw_string(font, row.position + Vector2(12, 35), subtitle, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24, 10, CORAL if mismatch else MUTED)
		_add_hit("editor_import_map_%d" % i, row)
	if editor_import_paths.size() > visible:
		_button("editor_import_scroll_up", Rect2(panel.end.x - 44.0, panel.position.y + 52.0, 30.0, 30.0), "↑")
		_button("editor_import_scroll_down", Rect2(panel.end.x - 44.0, panel.end.y - 40.0, 30.0, 30.0), "↓")


func _draw_editor_song_picker(size: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.72), true)
	var panel := Rect2(size.x * 0.5 - 330.0, 150.0, 660.0, size.y - 300.0)
	_panel(panel, Color("15161e"))
	_center_text("ВЫБОР ПЕСНИ ДЛЯ КАРТЫ", Vector2(panel.get_center().x, panel.position.y + 26.0), 14, GOLD)
	_button("editor_song_picker_close", Rect2(panel.end.x - 110.0, panel.position.y + 12.0, 94.0, 28.0), "ЗАКРЫТЬ")
	var row_h := 52.0
	var list_top := panel.position.y + 52.0
	var visible := maxi(1, int((panel.size.y - 72.0) / row_h))
	var song_indices: Array[int] = []
	for song_index in range(tracks.size()):
		if _song_version(str(tracks[song_index].title)) == "plus":
			song_indices.append(song_index)
	if song_indices.is_empty():
		for song_index in range(tracks.size()):
			if _song_version(str(tracks[song_index].title)) == "":
				song_indices.append(song_index)
	editor_song_scroll = clampi(editor_song_scroll, 0, maxi(0, song_indices.size() - visible))
	if tracks.is_empty():
		_center_text("Библиотека пуста", panel.get_center(), 14, MUTED)
		return
	for row_index in range(editor_song_scroll, mini(song_indices.size(), editor_song_scroll + visible)):
		var i := song_indices[row_index]
		var row := Rect2(panel.position.x + 14.0, list_top + float(row_index - editor_song_scroll) * row_h, panel.size.x - 28.0, row_h - 6.0)
		var selected := i == selected_song
		draw_rect(row, Color("24291e") if selected else (PANEL_HOVER if row.has_point(get_local_mouse_position()) else Color("20212b")), true)
		draw_rect(row, Color("778e43") if selected else BORDER, false, 1.0)
		draw_circle(row.position + Vector2(24, row.size.y * 0.5), 14.0, [GOLD, Color("a182ff"), CORAL][i % 3])
		_center_text("♫", row.position + Vector2(24, row.size.y * 0.5), 13, BACKGROUND)
		draw_string(font, row.position + Vector2(48, 20), _ellipsize(str(tracks[i].title), 44), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 160, 13, PAPER)
		draw_string(font, row.position + Vector2(48, 38), "%s  ·  %s" % [_clock(float(tracks[i].duration)), "LRC" if str(tracks[i].lyrics).get_extension().to_lower() == "lrc" else ("TXT" if not str(tracks[i].lyrics).is_empty() else "НЕТ ТЕКСТА")], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
		if selected:
			_center_text("ВЫБРАНА", Vector2(row.end.x - 56.0, row.get_center().y), 10, GOLD)
		_add_hit("editor_pick_song_%d" % i, row)
	# Прокрутка списка в окне выбора.
	if song_indices.size() > visible:
		_button("editor_song_scroll_up", Rect2(panel.end.x - 44.0, panel.position.y + 52.0, 30.0, 30.0), "↑")
		_button("editor_song_scroll_down", Rect2(panel.end.x - 44.0, panel.end.y - 40.0, 30.0, 30.0), "↓")


func _draw_settings(size: Vector2) -> void:
	_header(size)
	draw_string(font, Vector2(34, 111), "НАСТРОЙКИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(font, Vector2(31, 167), "Подстрой игру под себя", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, PAPER)
	var panel := Rect2(34, 190, minf(880.0, size.x - 68), size.y - 212)
	_draw_settings_panel(panel)
	var back_rect := Rect2(panel.position.x + 24.0, panel.end.y - 54.0, 150.0, 36.0)
	_button("settings_back", back_rect, "НАЗАД", true)
	draw_string(font, Vector2(panel.position.x + 195.0, back_rect.position.y + 23.0), "Голос анализируется локально и не записывается.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)


func _draw_settings_panel(panel: Rect2, show_back := true) -> void:
	_panel(panel)
	var y := panel.position.y + 30
	var gap := 40.0
	_setting("voice", "Управление голосом", "ВКЛ" if settings.voice_enabled else "ВЫКЛ", 0, panel, y, gap)
	var mic_label := _ellipsize(str(settings.mic_device), 20)
	_setting("mic", "Устройство микрофона", mic_label, 1, panel, y, gap, "‹", "›")
	_setting("sensitivity", "Чувствительность", "%.1f×" % float(settings.voice_sensitivity), 2, panel, y, gap, "−", "+")
	_setting("volume", "Громкость музыки", "%d%%" % roundi(float(settings.volume) * 100.0), 3, panel, y, gap, "−", "+")
	_setting("fullscreen", "Полноэкранный режим", "ВКЛ" if settings.fullscreen else "ВЫКЛ", 4, panel, y, gap)
	_setting("lyric_offset", "Сдвиг текста песни", "%+.1f сек" % float(settings.lyric_offset), 5, panel, y, gap, "−", "+")
	var mic_y := panel.end.y - 82.0
	var meter_rect := Rect2(panel.position.x + 25.0, mic_y, panel.size.x - 50.0, 12.0)
	var mic_status := "СИГНАЛ ЕСТЬ" if mic_live else ("НЕТ СИГНАЛА" if mic_attempted else "ВЫКЛЮЧЕН")
	draw_string(font, Vector2(meter_rect.position.x, mic_y - 6.0), "МИКРОФОН: %s" % mic_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD if mic_live else MUTED)
	draw_rect(meter_rect, Color("30313b"), true)
	var mic_amount := clampf(maxf(mic_level, mic_raw_level) / 0.09, 0.0, 1.0)
	if mic_amount > 0.0 and mic_live:
		draw_rect(Rect2(meter_rect.position, Vector2(meter_rect.size.x * mic_amount, meter_rect.size.y)), GOLD, true)
	if show_back:
		var back_rect := Rect2(panel.position.x + 24.0, panel.end.y - 54.0, 150.0, 36.0)
		_button("settings_back", back_rect, "НАЗАД", true)


func _setting(id: String, label: String, value: String, row: int, panel: Rect2, top: float, gap: float, left := "", right := "") -> void:
	var y := top + float(row) * gap
	draw_string(font, Vector2(panel.position.x + 25.0, y + 23.0), label, HORIZONTAL_ALIGNMENT_LEFT, 350, 16, PAPER)
	_button("setting_%s_value" % id, Rect2(panel.end.x - 268.0, y, 190.0, 36.0), value)
	if not left.is_empty():
		_button("setting_%s_left" % id, Rect2(panel.end.x - 322.0, y, 38.0, 36.0), left)
	if not right.is_empty():
		_button("setting_%s_right" % id, Rect2(panel.end.x - 64.0, y, 38.0, 36.0), right)


func _draw_game(size: Vector2) -> void:
	_header(size)
	var status := "%s / %s · ПРОЙДЕНО %d" % [_clock(elapsed), _clock(duration), score]
	var title_width := size.x * 0.5
	var status_width := font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var name := str(tracks[selected_song].title) if not tracks.is_empty() else "Трасса"
	if pause_from_editor:
		name = _map_group_key(str(tracks[selected_song].id)) + " · МИНУС"
	name = _ellipsize(name, maxi(12, int((size.x - 60.0 - status_width - 20.0) / 8.5)))
	draw_string(font, Vector2(30, 104), name, HORIZONTAL_ALIGNMENT_LEFT, title_width, 19, PAPER)
	draw_string(font, Vector2(30, 101), status, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 60.0, 11, MUTED)
	var field := Rect2(10, 123, size.x - 20, size.y - 274)
	_panel(field, Color("0e0f16"))
	_draw_corridor(field.grow(-1), false)
	_draw_voice_meter(field)
	var progress := clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
	var progress_rect := Rect2(14, size.y - 131, size.x - 28, 4)
	draw_rect(progress_rect, Color("31323d"), true)
	var filled := progress_rect.size.x * progress
	if filled > 0.0:
		draw_rect(Rect2(progress_rect.position, Vector2(filled, progress_rect.size.y)), GOLD, true)
	# Бегунок и данные для клика по полосе: во время игры по ней можно перемотаться.
	var knob_x := progress_rect.position.x + filled
	draw_circle(Vector2(knob_x, progress_rect.get_center().y), 6.0, GOLD)
	draw_circle(Vector2(knob_x, progress_rect.get_center().y), 2.5, BACKGROUND)
	_add_hit("game_progress", progress_rect.grow(8.0))
	var lyric_box := Rect2(10, size.y - 116, size.x - 20, 63)
	draw_rect(lyric_box, PANEL, true)
	draw_rect(lyric_box, BORDER, false, 1.0)
	_center_text("ТЕКСТ ПЕСНИ", Vector2(lyric_box.get_center().x, lyric_box.position.y + 13), 11, MUTED)
	var current_lyric := _lyric_now()
	if current_lyric.is_empty():
		current_lyric = "♪" if not lyrics.is_empty() else "Добавь строки в редакторе карты или файл .lrc"
	var lyric_font_size := 25
	var max_lyric_width := lyric_box.size.x - 40.0
	while lyric_font_size > 12 and font.get_string_size(current_lyric, HORIZONTAL_ALIGNMENT_LEFT, -1, lyric_font_size).x > max_lyric_width:
		lyric_font_size -= 1
	if lyric_font_size <= 12:
		var max_chars := maxi(10, int(max_lyric_width / (font.get_string_size("М", HORIZONTAL_ALIGNMENT_LEFT, -1, lyric_font_size).x + 0.5)))
		current_lyric = _ellipsize(current_lyric, max_chars)
	_center_text(current_lyric, Vector2(lyric_box.get_center().x, lyric_box.position.y + 41), lyric_font_size, GOLD if not lyrics.is_empty() else MUTED)
	_button("game_menu", Rect2(25, size.y - 45, 130, 31), "В МЕНЮ")
	_button("pause", Rect2(size.x - 142, size.y - 45, 117, 31), "ПАУЗА" if not is_paused else "ПРОДОЛЖИТЬ")
	if pause_menu:
		_draw_pause_menu(size)
	elif mode == "countdown":
		var countdown_hint := "Наушники уменьшают попадание песни в микрофон"
		if elapsed >= 0.05:
			countdown_hint = "Старт с %s · %s" % [_clock_ms(elapsed), countdown_hint]
		_overlay("%.0f" % ceilf(countdown), "ПРИГОТОВЬСЯ ПЕТЬ", countdown_hint)
	elif is_paused:
		_overlay("II", "ПАУЗА", "Нажми пробел, чтобы продолжить")
	elif not settings.voice_enabled or (mic_attempted and not mic_live and notice_left > 0.0):
		var hint := "Управление голосом выключено" if not settings.voice_enabled else notice
		_center_text(hint, Vector2(size.x * 0.5, 108), 11, CORAL)


func _draw_pause_menu(size: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.78), true)
	if pause_settings:
		_draw_settings_panel(Rect2(size.x * 0.5 - 430.0, 90.0, 860.0, size.y - 180.0), false)
		_button("pause_settings_back", Rect2(size.x * 0.5 - 115.0, size.y - 126.0, 230.0, 38.0), "НАЗАД", true)
		return
	var panel := Rect2(size.x * 0.5 - 190.0, size.y * 0.5 - 205.0, 380.0, 410.0)
	_panel(panel, Color("15161e"))
	_center_text("ПАУЗА", Vector2(panel.get_center().x, panel.position.y + 34.0), 11, GOLD)
	_center_text("Заезд приостановлен", Vector2(panel.get_center().x, panel.position.y + 68.0), 22, PAPER)
	if not tracks.is_empty():
		_center_text(_ellipsize(str(tracks[selected_song].title), 34), Vector2(panel.get_center().x, panel.position.y + 98.0), 12, MUTED)
	_button("pause_continue", Rect2(panel.position.x + 30.0, panel.position.y + 124.0, panel.size.x - 60.0, 46.0), "ПРОДОЛЖИТЬ", true)
	_button("pause_restart", Rect2(panel.position.x + 30.0, panel.position.y + 182.0, panel.size.x - 60.0, 46.0), "ЗАНОВО")
	_button("pause_settings", Rect2(panel.position.x + 30.0, panel.position.y + 240.0, panel.size.x - 60.0, 46.0), "НАСТРОЙКИ")
	_button("pause_main_menu", Rect2(panel.position.x + 30.0, panel.position.y + 298.0, panel.size.x - 60.0, 46.0), "В РЕДАКТОР" if pause_from_editor else "В ГЛАВНОЕ МЕНЮ")
	_center_text("Esc — продолжить · Пробел — пауза", Vector2(panel.get_center().x, panel.end.y - 22.0), 10, MUTED)


func _obstacle_screen_rect(rect: Rect2, obstacle: Dictionary) -> Rect2:
	var ball_x := rect.position.x + rect.size.x * (0.24 if mode == "map_editor" else 0.5)
	var screen_speed := rect.size.x / MAP_SCREEN_SECONDS
	var center_time := float(obstacle.time) + float(obstacle.width) * 0.5
	var center_x := ball_x + (center_time - elapsed) * screen_speed
	var half_width := maxf(float(obstacle.width) * screen_speed * 0.5, 2.0)
	var depth := float(obstacle.depth) * rect.size.y
	if center_x + half_width < rect.position.x or center_x - half_width > rect.end.x:
		return Rect2()
	if str(obstacle.side) == "top":
		return Rect2(center_x - half_width, rect.position.y, half_width * 2.0, maxf(depth, 8.0))
	return Rect2(center_x - half_width, rect.end.y - maxf(depth, 8.0), half_width * 2.0, maxf(depth, 8.0))


func _hit_test_obstacle(rect: Rect2, obstacle: Dictionary, point: Vector2) -> bool:
	var ball_x := rect.position.x + rect.size.x * (0.24 if mode == "map_editor" else 0.5)
	var screen_speed := rect.size.x / MAP_SCREEN_SECONDS
	var center_time := float(obstacle.time) + float(obstacle.width) * 0.5
	var center_x := ball_x + (center_time - elapsed) * screen_speed
	var half_width := maxf(float(obstacle.width) * screen_speed * 0.5, 2.0)
	if point.x < center_x - half_width or point.x > center_x + half_width:
		return false
	var from_top := str(obstacle.side) == "top"
	var base_y := rect.position.y if from_top else rect.end.y
	var depth := maxf(float(obstacle.depth) * rect.size.y, 8.0)
	var offset := (point.y - base_y) if from_top else (base_y - point.y)
	if offset < 0.0 or offset > depth:
		return false
	var local_x := (point.x - (center_x - half_width)) / (half_width * 2.0)
	var progress := 0.5
	if not from_top:
		progress = 1.0 - local_x
	else:
		progress = local_x
	var envelope := _obstacle_envelope(str(obstacle.shape), progress)
	if offset <= depth * envelope + 6.0:
		return true
	# Треугольник/трапеция/купол сужаются к центру — допускаем клик чуть шире вершины.
	return false


func _draw_finish_line(rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var screen_speed := rect.size.x / MAP_SCREEN_SECONDS
	var ball_x := rect.position.x + rect.size.x * (0.24 if mode == "map_editor" else 0.5)
	var finish_time := editor_trim_end if mode == "map_editor" else playback_end
	var finish_x := ball_x + (finish_time - elapsed) * screen_speed
	if finish_x + 22.0 < rect.position.x or finish_x - 22.0 > rect.end.x:
		return
	draw_rect(Rect2(finish_x - 4.0, rect.position.y, 8.0, rect.size.y), Color("f4c84e"), true)
	var cell := 12.0
	var rows := maxi(1, int(ceil(rect.size.y / cell)))
	for row in range(rows):
		var left_y := rect.position.y + float(row) * cell
		var left_h := minf(cell, rect.end.y - left_y)
		draw_rect(Rect2(finish_x - 22.0, left_y, 18.0, left_h), Color("f5f3ec") if row % 2 == 0 else Color("1a1b22"), true)
		draw_rect(Rect2(finish_x + 4.0, left_y, 18.0, left_h), Color("1a1b22") if row % 2 == 0 else Color("f5f3ec"), true)
	draw_line(Vector2(finish_x - 22.0, rect.position.y), Vector2(finish_x - 22.0, rect.end.y), Color("f4c84e"), 2.0)
	draw_line(Vector2(finish_x + 22.0, rect.position.y), Vector2(finish_x + 22.0, rect.end.y), Color("f4c84e"), 2.0)
	_center_text("ФИНИШ", Vector2(finish_x, rect.position.y + 22.0), 13, Color("f4c84e"))


func _draw_corridor(rect: Rect2, preview: bool) -> void:
	if preview and mode != "map_editor":
		_draw_preview_corridor(rect)
		return
	var ball_x := rect.position.x + rect.size.x * 0.24 if preview and mode == "map_editor" else rect.position.x + rect.size.x * 0.5
	var screen_speed := rect.size.x / MAP_SCREEN_SECONDS
	draw_rect(rect, Color("111116"))
	var samples := maxi(192, int(ceil(rect.size.x / 3.0)))
	var top_edge := PackedVector2Array()
	var bottom_edge := PackedVector2Array()
	for i in range(samples + 1):
		var x := rect.position.x + rect.size.x * float(i) / float(samples)
		var time := elapsed + (x - ball_x) / screen_speed
		var bounds := _editor_bounds(time) if mode == "map_editor" else _corridor_at(time)
		top_edge.append(Vector2(x, rect.position.y + bounds.x * rect.size.y))
		bottom_edge.append(Vector2(x, rect.position.y + bounds.y * rect.size.y))
	var track := top_edge.duplicate()
	for i in range(bottom_edge.size() - 1, -1, -1):
		track.append(bottom_edge[i])
	draw_colored_polygon(track, Color("8b8b89"))
	for edge in [top_edge, bottom_edge]:
		var smooth_edge := _smooth_track_edge(edge)
		draw_polyline(smooth_edge, Color(0.02, 0.02, 0.025, 0.95), 14.0, true)
		draw_polyline(smooth_edge, Color("c18c1e"), 9.0, true)
		draw_polyline(smooth_edge, Color("f4c84e"), 5.0, true)
		draw_polyline(smooth_edge, Color("fff0a0"), 1.5, true)
	_draw_finish_line(rect)
	if preview and mode == "map_editor" and editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
		var obstacle: Dictionary = editor_obstacles[editor_selected_obstacle]
		var marker_time := float(obstacle.time) + float(obstacle.width) * 0.5
		var marker_x := ball_x + (marker_time - elapsed) * screen_speed
		var marker_y := rect.position.y + (0.04 if obstacle.side == "top" else 0.96) * rect.size.y
		draw_circle(Vector2(marker_x, marker_y), 7.0, Color("15161e"), true)
		draw_arc(Vector2(marker_x, marker_y), 7.0, 0.0, TAU, 24, GOLD, 2.0, true)
	if not preview or mode == "map_editor":
		var ball_radius := clampf(rect.size.y * 0.043, 20.0, 32.0)
		var ball_y_position := 0.5 if preview else ball_y
		var ball_center_y := clampf(rect.position.y + ball_y_position * rect.size.y, rect.position.y + ball_radius, rect.end.y - ball_radius)
		_draw_ball(Vector2(ball_x, ball_center_y), ball_radius)


func _smooth_track_edge(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var smooth := PackedVector2Array([points[0]])
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		smooth.append(a.lerp(b, 0.25))
		smooth.append(a.lerp(b, 0.75))
	smooth.append(points[points.size() - 1])
	return smooth


func _fill_wall(rect: Rect2, depths: PackedVector2Array, from_top: bool) -> void:
	# Заливаем каждую непрерывную область, где глубина выступа > 0, трапециями между соседними точками.
	var i := 0
	var n := depths.size()
	while i < n:
		if depths[i].y <= 0.5:
			i += 1
			continue
		var start := i
		while i < n and depths[i].y > 0.5:
			i += 1
		var finish := mini(i, n - 1)
		var wall_color := Color("20201f")
		var base_y := rect.position.y if from_top else rect.end.y
		# Контур выступа: начинается и заканчивается на краю трассы.
		var profile := PackedVector2Array([Vector2(depths[start].x, base_y)])
		for k in range(start, finish + 1):
			var px := depths[k].x
			var py := base_y + depths[k].y if from_top else base_y - depths[k].y
			profile.append(Vector2(px, py))
		profile.append(Vector2(depths[finish].x, base_y))
		# Заливка тонкими вертикальными прямоугольниками от края трассы до контура.
		for k in range(profile.size() - 1):
			var a := profile[k]
			var b := profile[k + 1]
			var x0 := a.x
			var x1 := b.x
			if x1 - x0 <= 0.01:
				continue
			var steps := maxi(1, int(ceil((x1 - x0) / 2.0)))
			for step in range(steps):
				var u0 := float(step) / steps
				var u1 := float(step + 1) / steps
				var ya := lerpf(a.y, b.y, u0)
				var yb := lerpf(a.y, b.y, u1)
				var top := minf(ya, yb)
				var bottom := maxf(ya, yb)
				var sx0 := lerpf(x0, x1, u0)
				var sx1 := lerpf(x0, x1, u1)
				if from_top:
					draw_rect(Rect2(sx0, base_y, sx1 - sx0 + 0.6, top - base_y), wall_color, true)
				else:
					draw_rect(Rect2(sx0, bottom, sx1 - sx0 + 0.6, base_y - bottom), wall_color, true)


func _draw_wall_outline(points: PackedVector2Array, base_y: float, from_top: bool, rect: Rect2) -> void:
	var i := 0
	var n := points.size()
	while i < n:
		var depth := points[i].y - base_y if from_top else base_y - points[i].y
		if depth <= 0.5:
			i += 1
			continue
		var start := i
		while i < n:
			var d := points[i].y - base_y if from_top else base_y - points[i].y
			if d <= 0.5:
				break
			i += 1
		var finish := i - 1
		var segment := PackedVector2Array()
		segment.append(Vector2(points[start].x, base_y))
		for k in range(start, finish + 1):
			segment.append(points[k])
		segment.append(Vector2(points[finish].x, base_y))
		if segment.size() >= 2:
			draw_polyline(segment, Color(0.04, 0.04, 0.04, 0.9), 13.0, true)
			draw_polyline(segment, Color("e9bd30"), 6.0, true)
			draw_polyline(segment, Color("ffe064"), 2.0, true)


func _editor_bounds(t: float) -> Vector2:
	var top := 0.0
	var bottom := 0.0
	for obstacle in editor_obstacles:
		var local: float = t - float(obstacle.time)
		var width: float = float(obstacle.width)
		if local < 0.0 or local > width:
			continue
		var progress := local / width
		var envelope := _obstacle_envelope(str(obstacle.shape), progress)
		var depth := float(obstacle.depth) * clampf(envelope, 0.0, 1.0)
		if obstacle.side == "top": top = maxf(top, depth)
		else: bottom = maxf(bottom, depth)
	return Vector2(top, 1.0 - bottom)


func _preview_bounds(t: float) -> Vector2:
	var top := 0.12 + pow(maxf(0.0, sin(t * 0.83 + 0.5)), 12.0) * 0.24 + pow(maxf(0.0, sin(t * 1.72)), 24.0) * 0.12
	var bottom := 0.88 - pow(maxf(0.0, sin(t * 0.69 + 2.0)), 10.0) * 0.27 - pow(maxf(0.0, sin(t * 1.21 + 1.3)), 20.0) * 0.10
	return Vector2(top, bottom)


func _draw_preview_corridor(rect: Rect2) -> void:
	draw_rect(rect, Color("8b8b89"))
	var samples := 72
	var top_points := PackedVector2Array()
	var bottom_points := PackedVector2Array()
	for i in range(samples + 1):
		var u := float(i) / float(samples)
		var x := rect.position.x + rect.size.x * u
		var bounds := _preview_bounds(u * 18.0)
		top_points.append(Vector2(x, rect.position.y + bounds.x * rect.size.y))
		bottom_points.append(Vector2(x, rect.position.y + bounds.y * rect.size.y))
	var top_poly := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y)])
	for i in range(top_points.size() - 1, -1, -1):
		top_poly.append(top_points[i])
	draw_colored_polygon(top_poly, Color("111116"))
	var bottom_poly := PackedVector2Array([Vector2(rect.position.x, rect.end.y)])
	for i in range(bottom_points.size()):
		bottom_poly.append(bottom_points[i])
	bottom_poly.append(Vector2(rect.end.x, rect.end.y))
	draw_colored_polygon(bottom_poly, Color("111116"))
	for edge in [top_points, bottom_points]:
		draw_polyline(edge, Color(0.04, 0.04, 0.04, 0.9), 12.0, true)
		draw_polyline(edge, Color("e9bd30"), 6.0, true)
		draw_polyline(edge, Color("ffe064"), 2.0, true)


func _draw_ball(center: Vector2, radius: float) -> void:
	# Глянцевый золотой шарик: тёмный ободок, золотая заливка, блик и контровой свет.
	draw_circle(center + Vector2(2.0, 3.0), radius + 2.0, Color(0.22, 0.15, 0.02, 0.9), true, -1.0, true)
	draw_circle(center, radius, Color("c8961f"), true, -1.0, true)
	draw_circle(center + Vector2(-radius * 0.06, -radius * 0.08), radius * 0.86, Color("e8bb3c"), true, -1.0, true)
	draw_circle(center + Vector2(-radius * 0.2, -radius * 0.24), radius * 0.52, Color("f8d768"), true, -1.0, true)
	draw_arc(center, radius - 1.5, 0.0, TAU, 64, Color("8f6a14"), 2.0, true)
	draw_arc(center, radius - 3.5, -2.7, 1.4, 48, Color("fff2b0"), 3.0, true)
	draw_circle(center + Vector2(-radius * 0.34, -radius * 0.38), radius * 0.2, Color("fffbe6"), true, -1.0, true)
	draw_circle(center + Vector2(-radius * 0.46, -radius * 0.52), radius * 0.08, Color.WHITE, true, -1.0, true)


func _draw_voice_meter(field: Rect2) -> void:
	var box := Rect2(field.position + Vector2(12, 11), Vector2(214, 40))
	draw_rect(box, Color(0.07, 0.075, 0.09, 0.96), true)
	draw_rect(box, BORDER, false, 1.0)
	var label := "ГОЛОС" if settings.voice_enabled else "КЛАВИАТУРА"
	draw_string(font, box.position + Vector2(10, 25), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD if mic_live else MUTED)
	var meter := Rect2(box.position + Vector2(92, 15), Vector2(108, 10))
	draw_rect(meter, Color("363741"), true)
	var value := _voice_strength()
	if value > 0.0:
		draw_rect(Rect2(meter.position, Vector2(meter.size.x * value, meter.size.y)), GOLD, true)
	if settings.voice_enabled and not mic_live:
		draw_circle(Vector2(box.end.x - 12, box.position.y + 12), 4.0, CORAL)


func _overlay(title: String, kicker: String, subtitle: String) -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.78))
	_center_text(kicker, Vector2(size.x * 0.5, size.y * 0.5 - 66), 12, GOLD)
	_center_text(title, Vector2(size.x * 0.5, size.y * 0.5), 50, PAPER)
	_center_text(subtitle, Vector2(size.x * 0.5, size.y * 0.5 + 56), 14, MUTED)


func _draw_result(size: Vector2) -> void:
	_header(size)
	var won := mode == "win"
	_center_text("УРОВЕНЬ ПРОЙДЕН" if won else "ЗАЕЗД ОКОНЧЕН", Vector2(size.x * 0.5, size.y * 0.5 - 104), 13, GOLD if won else CORAL)
	_center_text("КРАСИВО!" if won else "ПРЕПЯТСТВИЕ!", Vector2(size.x * 0.5, size.y * 0.5 - 46), 42, PAPER)
	_center_text("Пройдено секций: %d" % score, Vector2(size.x * 0.5, size.y * 0.5 + 8), 17, MUTED)
	_button("retry", Rect2(size.x * 0.5 - 150, size.y * 0.5 + 63, 140, 45), "ЕЩЁ РАЗ", true)
	_button("result_menu", Rect2(size.x * 0.5 + 10, size.y * 0.5 + 63, 140, 45), "В РЕДАКТОР" if pause_from_editor else "В МЕНЮ")


func _panel(rect: Rect2, color := PANEL) -> void:
	draw_rect(rect, color, true, -1.0, 12.0)
	draw_rect(rect, BORDER, false, 1.0, 12.0)
	if rect.has_point(get_local_mouse_position()):
		draw_rect(rect, Color(1, 1, 1, 0.04), true, -1.0, 12.0)


func _button(id: String, rect: Rect2, label: String, accent := false) -> void:
	var fill := GOLD if accent else (PANEL_HOVER if rect.has_point(get_local_mouse_position()) else Color("20212b"))
	draw_rect(rect, fill, true, -1.0, 9.0)
	draw_rect(rect, Color("a68c47") if accent else BORDER, false, 1.0, 9.0)
	_center_text(label, rect.get_center(), 13, BACKGROUND if accent else PAPER)
	_add_hit(id, rect)


func _add_hit(id: String, rect: Rect2) -> void:
	hitboxes[id] = rect


func _center_text(value: String, center: Vector2, size: int, color: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(center.x - width * 0.5, center.y + size * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _ellipsize(value: String, max_chars: int) -> String:
	if value.length() <= max_chars: return value
	return value.substr(0, maxi(1, max_chars - 1)) + "…"


func _clock(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	return "%02d:%02d" % [total / 60, total % 60]


func _clock_ms(seconds: float) -> String:
	var value := maxf(0.0, seconds)
	var minutes := int(value / 60.0)
	var rest := value - float(minutes) * 60.0
	return "%02d:%05.2f" % [minutes, rest]


func _editor_clean_lines() -> Array[String]:
	var clean_lines: Array[String] = []
	for line in editor_text_edit.text.split("\n", false):
		var clean := line.strip_edges()
		if not clean.is_empty():
			clean_lines.append(clean)
	return clean_lines


func _on_editor_text_changed() -> void:
	if mode != "map_editor":
		return
	_sync_editor_lines_from_text()


# Структура строк синхронизируется с полем ввода, но уже расставленное время сохраняется.
func _sync_editor_lines_from_text() -> void:
	var clean_lines := _editor_clean_lines()
	editor_lyric_text = editor_text_edit.text
	var result: Array[Dictionary] = []
	if clean_lines.size() == editor_lyrics.size():
		# При правке текста тех же строк сохраняем время по позиции.
		for i in range(clean_lines.size()):
			result.append({"time": float(editor_lyrics[i].time), "text": clean_lines[i]})
	else:
		var used: Array[bool] = []
		used.resize(editor_lyrics.size())
		used.fill(false)
		for i in range(clean_lines.size()):
			result.append({"time": -1.0, "text": clean_lines[i]})
		# Строки, оставшиеся с тем же текстом, сохраняют своё время.
		for i in range(clean_lines.size()):
			for j in range(editor_lyrics.size()):
				if not used[j] and str(editor_lyrics[j].text) == clean_lines[i]:
					used[j] = true
					result[i].time = float(editor_lyrics[j].time)
					break
	editor_lyrics = result
	editor_lyric_line = clampi(editor_lyric_line, 0, maxi(0, editor_lyrics.size() - 1))
	lyrics = _built_timed_lyrics()


func _built_timed_lyrics() -> Array[Dictionary]:
	var timed: Array[Dictionary] = []
	for line in editor_lyrics:
		if float(line.time) >= 0.0:
			timed.append({"time": float(line.time), "text": str(line.text)})
	timed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.time) < float(b.time))
	return timed


func _editor_mark_line() -> void:
	_sync_editor_lines_from_text()
	if editor_lyrics.is_empty():
		_show_notice("Сначала вставь текст песни в поле слева")
		return
	editor_lyric_line = clampi(editor_lyric_line, 0, editor_lyrics.size() - 1)
	editor_lyrics[editor_lyric_line].time = elapsed
	lyrics = _built_timed_lyrics()
	_show_notice("Строка %d отмечена на %s" % [editor_lyric_line + 1, _clock_ms(elapsed)])
	if editor_lyric_line < editor_lyrics.size() - 1:
		editor_lyric_line += 1
	_sync_editor_selection()


func _sync_editor_selection() -> void:
	if editor_text_edit == null:
		return
	var clean_lines := _editor_clean_lines()
	if editor_lyric_line < 0 or editor_lyric_line >= clean_lines.size():
		return
	var line_start := 0
	var seen := -1
	for raw in editor_text_edit.text.split("\n", true):
		if not raw.strip_edges().is_empty():
			seen += 1
			if seen == editor_lyric_line:
				editor_text_edit.select(line_start, 0, line_start, 0)
				editor_text_edit.scroll_vertical = maxi(0, line_start - 2)
				break
		line_start += 1


func _editor_seek_to(new_time: float) -> void:
	elapsed = clampf(new_time, editor_trim_start, editor_trim_end)
	if editor_playing:
		_start_editor_audio()


func _set_editor_trim(start_time: float, end_time: float) -> void:
	var min_gap := minf(0.1, duration)
	var start := clampf(start_time, 0.0, maxf(0.0, duration - min_gap))
	var finish := clampf(end_time, start + min_gap, duration)
	if finish <= start:
		_show_notice("Оставь в отрезке хотя бы %.1f сек" % min_gap)
		return
	editor_trim_start = start
	editor_trim_end = finish
	map_start_time = clampf(map_start_time, start, maxf(start, finish - 0.05))
	if elapsed < start or elapsed > finish:
		elapsed = start
	if editor_playing:
		_start_editor_audio()
	_show_notice("Отрезок плюсовой песни: %s — %s" % [_clock_ms(start), _clock_ms(finish)])


func _hit_obstacle_at_point(point: Vector2) -> int:
	var field := editor_field_rect.grow(-1.0)
	if field.size.x <= 0.0 or not field.has_point(point):
		return -1
	for obstacle_index in range(editor_obstacles.size()):
		if _obstacle_screen_rect(field, editor_obstacles[obstacle_index]).has_point(point) and _hit_test_obstacle(field, editor_obstacles[obstacle_index], point):
			return obstacle_index
	return -1


func _editor_add_obstacle() -> void:
	var new_obstacle := {"time": elapsed, "width": editor_obstacle_width, "side": editor_side, "depth": editor_obstacle_depth, "shape": editor_shape}
	var insert_at := editor_obstacles.size()
	for i in range(editor_obstacles.size()):
		if float(editor_obstacles[i].time) > elapsed:
			insert_at = i
			break
	editor_obstacles.insert(insert_at, new_obstacle)
	editor_selected_obstacle = insert_at


func _select_editor_obstacle(obstacle_index: int, seek := true) -> void:
	if obstacle_index < 0 or obstacle_index >= editor_obstacles.size():
		return
	editor_selected_obstacle = obstacle_index
	var obstacle: Dictionary = editor_obstacles[obstacle_index]
	editor_side = str(obstacle.side)
	editor_shape = str(obstacle.shape)
	editor_obstacle_width = float(obstacle.width)
	editor_obstacle_depth = float(obstacle.depth)
	if seek:
		_editor_seek_to(float(obstacle.time) + float(obstacle.width) * 0.5)


func _open_map_editor() -> void:
	if tracks.is_empty():
		_go_songs()
		return
	if editor_playing:
		music.stop()
		editor_playing = false
	if _song_version(str(tracks[selected_song].title)) == "minus":
		var plus_index := _paired_song_index(selected_song, "plus")
		if _song_version(str(tracks[plus_index].title)) != "plus":
			_show_notice("Не найдена плюсовая версия песни для создания карты")
			return
		selected_song = plus_index
	if music.playing:
		music.stop()
	music_clock_active = false
	music_clock = 0.0
	editor_song_picker = false
	selected_song = _paired_song_index(selected_song, "plus")
	editor_song_index = selected_song
	var item: Dictionary = tracks[selected_song]
	duration = maxf(1.0, float(item.duration))
	var saved_trim := _load_map_trim(str(item.id), duration)
	editor_trim_start = saved_trim.x
	editor_trim_end = saved_trim.y
	playback_start = editor_trim_start
	playback_end = editor_trim_end
	lyrics = _read_lyrics(str(item.lyrics), duration)
	var saved_lyrics := _load_map_lyrics(str(item.id))
	editor_lyrics.clear()
	if not saved_lyrics.is_empty():
		for line in saved_lyrics:
			editor_lyrics.append({"time": float(line.time), "text": str(line.text)})
	else:
		# Уже сохранённый LRC загружаем со временем; обычный TXT — без времени,
		# чтобы строки можно было отметить вручную под музыку.
		var lyrics_path := str(item.lyrics)
		if lyrics_path.get_extension().to_lower() == "lrc":
			for line in lyrics:
				editor_lyrics.append({"time": float(line.time), "text": str(line.text)})
		elif not lyrics.is_empty():
			for line in lyrics:
				editor_lyrics.append({"time": -1.0, "text": str(line.text)})
	editor_lyric_line = 0
	editor_list_scroll = 0
	editor_lyric_text = "\n".join(PackedStringArray(editor_lyrics.map(func(line: Dictionary) -> String: return str(line.text))))
	editor_text_edit.text = editor_lyric_text
	editor_obstacles = _load_map(str(item.id))
	map_start_time = _load_map_start(str(item.id), duration)
	map_start_time = clampf(map_start_time, editor_trim_start, editor_trim_end)
	editor_selected_obstacle = -1
	elapsed = map_start_time
	editor_playing = false
	if music.playing:
		music.stop()
	mode = "map_editor"


func _start_editor_audio(track_index := -1) -> void:
	if tracks.is_empty():
		return
	if music.playing:
		music.stop()
	music.stream_paused = false
	var audio_index := selected_song if track_index < 0 else clampi(track_index, 0, tracks.size() - 1)
	var audio_track := tracks[audio_index]
	var stream := _load_audio(str(audio_track.audio))
	if stream == null:
		_show_notice("Не удалось открыть аудио для редактора")
		return
	music.stream = stream
	_apply_volume()
	var is_plus_source := _song_version(str(audio_track.title)) == "plus"
	var audio_start := editor_trim_start if audio_index == selected_song and is_plus_source else playback_start
	var audio_end := editor_trim_end if audio_index == selected_song and is_plus_source else playback_end
	var audio_time := elapsed
	if audio_time < audio_start or audio_time >= audio_end - 0.05:
		audio_time = audio_start
	music.play(audio_time)
	elapsed = audio_time
	_start_music_clock(elapsed)
	editor_playing = true


func _open_song_for_editor(new_index: int) -> void:
	if new_index < 0 or new_index >= tracks.size():
		editor_song_picker = false
		return
	var plus_index := _paired_song_index(new_index, "plus")
	if plus_index == editor_song_index:
		editor_song_picker = false
		return
	if editor_playing:
		music.stop()
		editor_playing = false
	selected_song = plus_index
	_save_settings()
	editor_song_picker = false
	editor_song_scroll = 0
	_open_map_editor()


func _editor_cycle_song(direction: int) -> void:
	if tracks.is_empty():
		return
	var song_indices: Array[int] = []
	for i in range(tracks.size()):
		if _song_version(str(tracks[i].title)) == "plus":
			song_indices.append(i)
	if song_indices.is_empty():
		for i in range(tracks.size()):
			if _song_version(str(tracks[i].title)) == "":
				song_indices.append(i)
	if song_indices.is_empty():
		return
	var current_position := song_indices.find(selected_song)
	if current_position < 0:
		current_position = 0
	var next_position := posmod(current_position + direction, song_indices.size())
	_open_song_for_editor(song_indices[next_position])


func _shape_label(shape: String) -> String:
	match shape:
		"triangle": return "ТРЕУГОЛЬНИК"
		"trapezoid": return "ТРАПЕЦИЯ"
		"rectangle": return "ПРЯМОУГОЛЬНИК"
		"dome": return "КУПОЛ"
	return "ТРЕУГОЛЬНИК"


func _obstacle_envelope(shape: String, progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	match shape:
		"trapezoid": return minf(1.0, minf(p / 0.22, (1.0 - p) / 0.22))
		"rectangle": return 1.0
		"dome": return sqrt(maxf(0.0, 1.0 - pow(p * 2.0 - 1.0, 2.0)))
		_: return 1.0 - absf(p * 2.0 - 1.0)


func _editor_set_obstacle_width(value: float) -> void:
	editor_obstacle_width = clampf(value, 0.4, 6.0)
	if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
		editor_obstacles[editor_selected_obstacle].width = editor_obstacle_width


func _editor_set_obstacle_depth(value: float) -> void:
	editor_obstacle_depth = clampf(value, 0.04, 1.0)
	if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
		editor_obstacles[editor_selected_obstacle].depth = editor_obstacle_depth


func _editor_clicked(id: String) -> void:
	if id == "editor_song_pick":
		editor_song_picker = not editor_song_picker
		editor_import_picker = false
		editor_song_scroll = clampi(selected_song, 0, maxi(0, tracks.size() - 1))
		return
	if id == "editor_song_picker_close":
		editor_song_picker = false
		return
	if id == "editor_import":
		_open_import_picker()
		return
	if id == "editor_import_picker_close":
		editor_import_picker = false
		return
	if id.begins_with("editor_import_map_"):
		var import_index := int(id.trim_prefix("editor_import_map_"))
		if import_index >= 0 and import_index < editor_import_paths.size():
			_import_map_file(editor_import_paths[import_index])
		return
	if id == "editor_import_scroll_up":
		editor_import_scroll = maxi(0, editor_import_scroll - 1)
		return
	if id == "editor_import_scroll_down":
		editor_import_scroll += 1
		return
	if id == "editor_song_prev":
		_editor_cycle_song(-1)
		return
	if id == "editor_song_next":
		_editor_cycle_song(1)
		return
	if id.begins_with("editor_pick_song_"):
		_open_song_for_editor(int(id.trim_prefix("editor_pick_song_")))
		return
	if id == "editor_song_scroll_up":
		editor_song_scroll = maxi(0, editor_song_scroll - 1)
		return
	if id == "editor_song_scroll_down":
		editor_song_scroll += 1
		return
	if editor_song_picker or editor_import_picker:
		return
	if id.begins_with("editor_line_") and id != "editor_line_minus" and id != "editor_line_plus" and id != "editor_line_clear":
		editor_lyric_line = clampi(int(id.trim_prefix("editor_line_")), 0, maxi(0, editor_lyrics.size() - 1))
		_sync_editor_selection()
		return
	if id == "editor_line_minus" or id == "editor_line_plus" or id == "editor_line_clear":
		_sync_editor_lines_from_text()
		if editor_lyrics.is_empty():
			return
		editor_lyric_line = clampi(editor_lyric_line, 0, editor_lyrics.size() - 1)
		if id == "editor_line_clear":
			editor_lyrics[editor_lyric_line].time = -1.0
			lyrics = _built_timed_lyrics()
			_show_notice("Время строки %d сброшено" % [editor_lyric_line + 1])
		else:
			var current := float(editor_lyrics[editor_lyric_line].time)
			if current < 0.0:
				current = elapsed
			editor_lyrics[editor_lyric_line].time = clampf(current + (-0.1 if id == "editor_line_minus" else 0.1), 0.0, duration)
			lyrics = _built_timed_lyrics()
		_sync_editor_selection()
		return
	if id == "editor_obstacle_deselect":
		editor_selected_obstacle = -1
		return
	if id.begins_with("editor_obstacle_marker_"):
		_select_editor_obstacle(int(id.trim_prefix("editor_obstacle_marker_")))
		return
	if id.begins_with("editor_obstacle_") and id != "editor_obstacle_deselect":
		_select_editor_obstacle(int(id.trim_prefix("editor_obstacle_")))
		return
	match id:
		"editor_back":
			if editor_playing:
				music.stop()
			music_clock_active = false
			editor_playing = false
			editor_song_picker = false
			editor_import_picker = false
			mode = "menu"
		"editor_play":
			if editor_playing:
				elapsed = _music_time()
				music.stop()
				music_clock_active = false
				editor_playing = false
			else:
				_start_editor_audio()
		"editor_start_minus", "editor_start_plus":
			_editor_set_start_time(map_start_time + (-1.0 if id == "editor_start_minus" else 1.0))
		"editor_start_here":
			_editor_set_start_time(elapsed)
		"editor_start_clear":
			_editor_set_start_time(0.0)
		"editor_trim_mark_start":
			_set_editor_trim(elapsed, editor_trim_end)
		"editor_trim_mark_end":
			_set_editor_trim(editor_trim_start, elapsed)
		"editor_trim_timeline":
			var trim_fraction := clampf((get_local_mouse_position().x - editor_trim_rect.position.x) / maxf(1.0, editor_trim_rect.size.x), 0.0, 1.0)
			var trim_time := trim_fraction * duration
			if absf(trim_time - editor_trim_start) <= absf(trim_time - editor_trim_end):
				_set_editor_trim(trim_time, editor_trim_end)
			else:
				_set_editor_trim(editor_trim_start, trim_time)
		"editor_export":
			_export_map()
		"editor_import":
			_open_import_picker()
		"editor_open_maps_folder":
			var folder := _maps_exchange_dir()
			DirAccess.make_dir_recursive_absolute(folder)
			OS.shell_open(folder)
			_show_notice("Папка карт: " + folder)
		"editor_seek_back", "editor_seek_forward":
			_editor_seek_to(elapsed + (-5.0 if id == "editor_seek_back" else 5.0))
		"editor_timeline":
			var mouse_x := get_local_mouse_position().x
			var fraction := clampf((mouse_x - editor_timeline_rect.position.x) / maxf(1.0, editor_timeline_rect.size.x), 0.0, 1.0)
			_editor_seek_to(fraction * duration)
		"editor_obs_width_minus", "editor_obs_width_plus":
			_editor_set_obstacle_width(editor_obstacle_width + (-0.2 if id == "editor_obs_width_minus" else 0.2))
		"editor_obs_depth_minus", "editor_obs_depth_plus":
			_editor_set_obstacle_depth(editor_obstacle_depth + (-0.02 if id == "editor_obs_depth_minus" else 0.02))
		"editor_side":
			editor_side = "bottom" if editor_side == "top" else "top"
			if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
				editor_obstacles[editor_selected_obstacle].side = editor_side
		"editor_shape":
			var shape_index := OBSTACLE_SHAPES.find(editor_shape)
			editor_shape = OBSTACLE_SHAPES[(shape_index + 1) % OBSTACLE_SHAPES.size()]
			if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
				editor_obstacles[editor_selected_obstacle].shape = editor_shape
		"editor_add":
			_editor_add_obstacle()
		"editor_remove":
			if not editor_obstacles.is_empty():
				if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
					editor_obstacles.remove_at(editor_selected_obstacle)
					editor_selected_obstacle = -1
				else:
					editor_obstacles.pop_back()
		"editor_save": _save_map()
		"editor_add_lyric": _editor_mark_line()
		"editor_save_lyrics":
			_save_editor_lyrics()
		"editor_distribute_lyrics":
			_distribute_editor_lyrics()
		"editor_test":
			_start_map_test()


func _start_map_test() -> void:
	# Карту размечаем под плюсовую версию, а играем на связанной минусовой.
	if tracks.is_empty():
		return
	var play_index := _paired_song_index(selected_song, "minus")
	if play_index == selected_song and _song_version(str(tracks[selected_song].title)) != "minus":
		_show_notice("Добавь минусовую версию песни, чтобы играть карту")
		return
	if _song_version(str(tracks[play_index].title)) != "minus":
		_show_notice("Не найдена минусовая версия песни для этой карты")
		return
	if editor_playing:
		elapsed = _music_time()
		music.stop()
		editor_playing = false
	music_clock_active = false
	music_clock = 0.0
	_sync_editor_lines_from_text()
	_save_map()
	var chart_duration := duration
	var trim_start := editor_trim_start
	var trim_end := editor_trim_end
	selected_song = play_index
	var minus_duration := maxf(1.0, float(tracks[selected_song].duration))
	duration = minus_duration
	var time_scale := duration / maxf(chart_duration, 0.05)
	playback_start = clampf(trim_start * time_scale, 0.0, maxf(0.0, duration - 0.05))
	playback_end = clampf(trim_end * time_scale, playback_start + 0.05, duration)
	obstacles = editor_obstacles.duplicate(true)
	for obstacle in obstacles:
		obstacle.time = float(obstacle.time) * time_scale
		obstacle.width = float(obstacle.width) * time_scale
	_build_corridor()
	ball_y = 0.5
	target_y = 0.5
	elapsed = clampf(map_start_time * time_scale, playback_start, maxf(playback_start, playback_end - 0.05))
	lyrics = _built_timed_lyrics()
	for line in lyrics:
		line.time = float(line.time) * time_scale
	if absf(duration - chart_duration) > 0.5:
		_show_notice("Длительность минуса отличается от плюса: проверь синхронизацию")
	# Перед пробным заездом микрофон перезапускаем: после музыкального
	# редактора захват мог остаться выключенным — тогда голос не работал.
	_stop_microphone()
	_start_microphone()
	_start_editor_audio(selected_song)
	pause_from_editor = true
	pause_menu = false
	pause_settings = false
	mode = "game"
	is_paused = false
	_resume_music_clock()


func _distribute_editor_lyrics() -> void:
	var clean_lines := _editor_clean_lines()
	if clean_lines.is_empty():
		_show_notice("Сначала вставь текст песни в поле слева")
		return
	editor_lyric_text = editor_text_edit.text
	editor_lyrics.clear()
	var step := duration / float(clean_lines.size())
	for i in range(clean_lines.size()):
		editor_lyrics.append({"time": step * float(i), "text": clean_lines[i]})
	lyrics = _built_timed_lyrics()
	_show_notice("Строки распределены по длительности песни — при необходимости поправь время")


func _save_editor_lyrics() -> void:
	_sync_editor_lines_from_text()
	var clean_lines := _editor_clean_lines()
	if clean_lines.is_empty():
		_show_notice("Введи текст песни перед сохранением")
		return
	var timed_count := 0
	for line in editor_lyrics:
		if float(line.time) >= 0.0:
			timed_count += 1
	if timed_count == 0:
		_show_notice("Отметь хотя бы одну строку по очереди под песню или нажми «Распределить»")
		return
	lyrics = _built_timed_lyrics()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_SONGS_DIR))
	var basename := str(tracks[selected_song].id).get_basename()
	var path := USER_SONGS_DIR.path_join(basename + ".lrc")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_show_notice("Не удалось сохранить текст песни")
		return
	for line in lyrics:
		file.store_line("[%s]%s" % [_clock_ms(float(line.time)), str(line.text)])
	file.close()
	var item: Dictionary = tracks[selected_song]
	var index := -1
	for i in range(tracks.size()):
		if str(tracks[i].id) == str(item.id): index = i
	if index >= 0:
		tracks[index].lyrics = path
		var related_index := _paired_song_index(index, "minus")
		if related_index >= 0 and related_index < tracks.size():
			tracks[related_index].lyrics = path
	_show_notice("Текст сохранён: размечено строк — %d" % timed_count)


func _save_map_document() -> bool:
	if tracks.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_MAPS_DIR))
	var file := FileAccess.open(_map_path(str(tracks[selected_song].id)), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_build_map_document(), "\t"))
	file.close()
	var related_index := _paired_song_index(selected_song, "minus")
	if related_index >= 0 and related_index < tracks.size() and related_index != selected_song:
		var alias_path := USER_MAPS_DIR.path_join("%s.json" % str(hash(str(tracks[related_index].id))))
		if FileAccess.file_exists(alias_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(alias_path))
	return true


func _save_map() -> void:
	if tracks.is_empty():
		return
	_sync_editor_lines_from_text()
	if not _save_map_document():
		_show_notice("Не удалось сохранить карту")
		return
	settings.map_start_time = map_start_time
	_save_settings()
	_save_editor_lyrics()
	_show_notice("Карта и текст сохранены для выбранной песни")


func _build_map_document() -> Dictionary:
	# Полное содержимое карты: препятствия, начало заезда, текст и сведения о песне.
	var document := {
		"version": MAP_FORMAT_VERSION,
		"song": _map_group_key(str(tracks[selected_song].id)) if not tracks.is_empty() else "",
		"song_title": _map_group_key(str(tracks[selected_song].id)) if not tracks.is_empty() else "",
		"source_version": "plus",
		"duration": duration,
		"trim_start": editor_trim_start,
		"trim_end": editor_trim_end,
		"start_time": map_start_time,
		"obstacles": editor_obstacles.duplicate(true),
		"lyrics": _built_timed_lyrics(),
	}
	return document


func _map_path(song_id: String) -> String:
	return USER_MAPS_DIR.path_join("%s.json" % str(hash(_map_group_key(song_id))))


func _legacy_map_path(song_id: String) -> String:
	return USER_MAPS_DIR.path_join("%s.json" % str(hash(song_id)))


func _map_group_key(song_id: String) -> String:
	for track in tracks:
		if str(track.id) == song_id:
			return _song_pair_key(str(track.title))
	return _song_pair_key(song_id)


func _song_pair_key(title: String) -> String:
	var key := title.strip_edges().to_lower()
	for suffix in [" (плюс)", " плюс", "_плюс", "-плюс", " (минус)", " минус", "_минус", "-минус", " (plus)", " plus", "_plus", "-plus", " (minus)", " minus", "_minus", "-minus", " (+)", "(+)", " +", " (-)", "(-)", " (−)", "(−)", " −"]:
		if key.ends_with(suffix):
			key = key.substr(0, key.length() - suffix.length()).strip_edges()
			break
	return key


func _song_version(title: String) -> String:
	var key := title.strip_edges().to_lower()
	if key.ends_with("плюс") or key.ends_with("plus") or key.ends_with("(+)") or key.ends_with("+"):
		return "plus"
	if key.ends_with("минус") or key.ends_with("minus") or key.ends_with("(-)") or key.ends_with("(−)") or key.ends_with("−"):
		return "minus"
	return ""


func _paired_song_index(index: int, version: String) -> int:
	if index < 0 or index >= tracks.size():
		return index
	var group := _song_pair_key(str(tracks[index].title))
	var fallback := index
	for i in range(tracks.size()):
		if _song_pair_key(str(tracks[i].title)) != group:
			continue
		if _song_version(str(tracks[i].title)) == version:
			return i
		if _song_version(str(tracks[i].title)).is_empty():
			fallback = i
	return fallback


func _parse_map_document(text: String) -> Dictionary:
	# Возвращает {"obstacles": Array, "start_time": float, "lyrics": Array} или пустой словарь,
	# если файл не является картой. Понимает и новый формат (объект), и старый (просто список выступов).
	var result := {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Array:
		var obstacles: Array[Dictionary] = []
		for item in parsed:
			if item is Dictionary and item.has_all(["time", "width", "side", "depth", "shape"]):
				obstacles.append(item)
		result = {"obstacles": obstacles, "start_time": 0.0, "lyrics": []}
	elif parsed is Dictionary:
		var raw_obstacles: Variant = parsed.get("obstacles", [])
		var obstacles: Array[Dictionary] = []
		if raw_obstacles is Array:
			for item in raw_obstacles:
				if item is Dictionary and item.has_all(["time", "width", "side", "depth", "shape"]):
					obstacles.append(item)
		var start_time := maxf(0.0, float(parsed.get("start_time", 0.0)))
		var parsed_lyrics: Array[Dictionary] = []
		var raw_lyrics: Variant = parsed.get("lyrics", [])
		if raw_lyrics is Array:
			for line in raw_lyrics:
				if line is Dictionary and line.has("time") and line.has("text"):
					parsed_lyrics.append({"time": float(line.time), "text": str(line.text)})
		result = {"obstacles": obstacles, "start_time": start_time, "trim_start": float(parsed.get("trim_start", 0.0)), "trim_end": float(parsed.get("trim_end", parsed.get("duration", 0.0))), "lyrics": parsed_lyrics, "song_title": str(parsed.get("song_title", parsed.get("song", ""))), "duration": float(parsed.get("duration", 0.0))}
	return result


func _map_document_for_song(song_id: String) -> Dictionary:
	var path := _map_path(song_id)
	if not FileAccess.file_exists(path):
		path = _legacy_map_path(song_id)
	if not FileAccess.file_exists(path):
		return {}
	var document := _parse_map_document(FileAccess.get_file_as_string(path))
	if document.has("duration"):
		for track in tracks:
			if str(track.id) == song_id:
				var track_length := float(track.duration)
				var chart_length := float(document.duration)
				if chart_length > 0.0 and absf(track_length - chart_length) > 0.5:
					var ratio := track_length / chart_length
					for obstacle in document.get("obstacles", []):
						obstacle.time = float(obstacle.time) * ratio
						obstacle.width = float(obstacle.width) * ratio
					for line in document.get("lyrics", []):
						line.time = float(line.time) * ratio
					document.start_time = float(document.get("start_time", 0.0)) * ratio
					document.trim_start = float(document.get("trim_start", 0.0)) * ratio
					document.trim_end = float(document.get("trim_end", chart_length)) * ratio
					document.duration = track_length
				break
	return document


func _load_map_trim(song_id: String, song_length: float) -> Vector2:
	var document := _map_document_for_song(song_id)
	var start := clampf(float(document.get("trim_start", 0.0)), 0.0, maxf(0.0, song_length - 0.1))
	var finish := clampf(float(document.get("trim_end", song_length)), start + minf(0.1, song_length), song_length)
	return Vector2(start, finish)


func _load_map(song_id: String) -> Array[Dictionary]:
	var document := _map_document_for_song(song_id)
	var result: Array[Dictionary] = []
	for item in document.get("obstacles", []):
		result.append(item)
	return result


func _load_map_lyrics(song_id: String) -> Array[Dictionary]:
	var document := _map_document_for_song(song_id)
	var result: Array[Dictionary] = []
	for line in document.get("lyrics", []):
		result.append({"time": float(line.time), "text": str(line.text)})
	return result


func _load_map_start(song_id: String, song_length: float) -> float:
	var document := _map_document_for_song(song_id)
	if not document.is_empty():
		return clampf(float(document.get("start_time", 0.0)), 0.0, maxf(0.0, song_length - 0.05))
	# Старые карты (список выступов) начало заезда не хранили — берём общее значение из настроек.
	return clampf(float(settings.map_start_time), 0.0, maxf(0.0, song_length - 0.05))


func _export_map() -> void:
	if tracks.is_empty():
		return
	_sync_editor_lines_from_text()
	var folder := _maps_exchange_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	var file_name := _safe_file_name(_map_group_key(str(tracks[selected_song].id))) + ".gfmap.json"
	var path := folder.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_show_notice("Не удалось экспортировать карту")
		return
	file.store_string(JSON.stringify(_build_map_document(), "\t"))
	file.close()
	_show_notice("Карта экспортирована: " + path)


func _open_import_picker() -> void:
	var folder := _maps_exchange_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	editor_import_paths.clear()
	var directory := DirAccess.open(folder)
	if directory != null:
		directory.list_dir_begin()
		var name := directory.get_next()
		while not name.is_empty():
			if not directory.current_is_dir() and name.get_extension().to_lower() == "json":
				editor_import_paths.append(folder.path_join(name))
			name = directory.get_next()
		directory.list_dir_end()
	editor_import_paths.sort()
	if editor_import_paths.is_empty():
		editor_import_picker = false
		_show_notice("Папка карт пуста: " + folder)
		return
	editor_import_picker = true
	editor_import_scroll = 0


func _import_map_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		_show_notice("Файл карты не найден")
		return
	var document := _parse_map_document(FileAccess.get_file_as_string(path))
	if document.is_empty():
		_show_notice("Файл не распознан как карта")
		return
	editor_obstacles.clear()
	for item in document.get("obstacles", []):
		editor_obstacles.append(item.duplicate())
	map_start_time = clampf(float(document.get("start_time", 0.0)), 0.0, maxf(0.0, duration - 0.05))
	editor_selected_obstacle = -1
	var imported_lyrics: Array[Dictionary] = []
	for line in document.get("lyrics", []):
		imported_lyrics.append({"time": float(line.time), "text": str(line.text)})
	if not imported_lyrics.is_empty():
		editor_lyrics = imported_lyrics
		editor_lyric_text = "\n".join(PackedStringArray(editor_lyrics.map(func(line: Dictionary) -> String: return str(line.text))))
		editor_text_edit.text = editor_lyric_text
		editor_lyric_line = 0
		editor_list_scroll = 0
	lyrics = _built_timed_lyrics()
	editor_import_picker = false
	_save_map()
	_show_notice("Карта импортирована: %s · выступов %d · старт %s" % [path.get_file(), editor_obstacles.size(), _clock_ms(map_start_time)])


func _maps_exchange_dir() -> String:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if base.is_empty():
		base = OS.get_user_data_dir()
	return base.path_join(MAP_EXPORT_DIR_NAME).path_join("Карты")


func _safe_file_name(value: String) -> String:
	var result := ""
	for ch in value:
		if ch in "\\/:*?\"<>|":
			result += "_"
		else:
			result += ch
	result = result.strip_edges()
	return result if not result.is_empty() else "map"


func _editor_set_start_time(value: float) -> void:
	map_start_time = clampf(value, editor_trim_start, maxf(editor_trim_start, editor_trim_end - 0.05))
	elapsed = map_start_time
	settings.map_start_time = map_start_time
	_save_settings()
	if editor_playing:
		_start_editor_audio()
	if not _save_map_document():
		_show_notice("Не удалось сохранить старт заезда")
		return
	_show_notice("Старт заезда сохранён: %s" % _clock_ms(map_start_time))


func _start_game() -> void:
	if tracks.is_empty():
		_go_songs()
		return
	selected_song = clampi(selected_song, 0, tracks.size() - 1)
	var play_index := _paired_song_index(selected_song, "minus")
	if play_index == selected_song and _song_version(str(tracks[selected_song].title)) == "plus":
		_show_notice("Для этой песни не найдена минусовая версия")
		return
	selected_song = play_index
	var item: Dictionary = tracks[selected_song]
	var stream := _load_audio(str(item.audio))
	if stream == null:
		_show_notice("Не удалось открыть песню: " + str(item.audio.get_file()))
		return
	duration = maxf(1.0, float(item.duration))
	var saved_trim := _load_map_trim(str(item.id), duration)
	playback_start = saved_trim.x
	playback_end = saved_trim.y
	music_clock_active = false
	music_clock = 0.0
	pause_menu = false
	pause_settings = false
	pause_from_editor = false
	map_start_time = clampf(_load_map_start(str(item.id), duration), playback_start, maxf(playback_start, playback_end - 0.05))
	elapsed = map_start_time
	ball_y = 0.5
	target_y = 0.5
	score = 0
	is_paused = false
	noise_floor = 0.003
	lyrics = _load_map_lyrics(str(item.id))
	if lyrics.is_empty():
		lyrics = _read_lyrics(str(item.lyrics), duration)
	_make_level()
	# Карта общая для плюса и минуса и хранится по группе песни.
	var start_at := clampf(_load_map_start(str(item.id), duration), 0.0, maxf(0.0, duration - 0.05))
	elapsed = start_at
	score = _obstacles_cleared()
	music.stream = stream
	_apply_volume()
	music.play(start_at)
	music.stream_paused = true
	_stop_microphone()
	_start_microphone()
	countdown = 3.0
	mode = "countdown"


func _seek_game(new_time: float) -> void:
	var target := clampf(new_time, 0.0, maxf(0.0, duration - 0.05))
	elapsed = target
	ball_y = 0.5
	target_y = 0.5
	score = _obstacles_cleared()
	if music.playing:
		music.play(target)
		_start_music_clock(target)
	elif music.stream != null and mode == "game" and not is_paused:
		music.play(target)
		_start_music_clock(target)


func _finish(won: bool) -> void:
	mode = "win" if won else "crash"
	music.stop()
	music.stream_paused = false
	music_clock_active = false
	_stop_microphone()
	is_paused = false


func _make_level() -> void:
	obstacles.clear()
	corridor.clear()
	var saved_map := _load_map(str(tracks[selected_song].id))
	if not saved_map.is_empty():
		obstacles = saved_map
		_build_corridor()
		return
	rng.seed = hash(_map_group_key(str(tracks[selected_song].id)))
	var spacing := Vector2(7.0, 9.5)
	var depth_range := Vector2(0.12, 0.21)
	var next_time := 3.0
	if not lyrics.is_empty():
		for line in lyrics:
			var lyric_time := float(line.time) - float(settings.lyric_offset)
			if lyric_time < next_time or lyric_time >= duration - 2.0:
				continue
			var width := rng.randf_range(1.25, 2.0)
			obstacles.append({
				"time": lyric_time - width * 0.5,
				"width": width,
				"side": "top" if rng.randf() < 0.5 else "bottom",
				"depth": rng.randf_range(depth_range.x, depth_range.y),
				"shape": OBSTACLE_SHAPES[rng.randi() % OBSTACLE_SHAPES.size()],
			})
			next_time = lyric_time + rng.randf_range(spacing.x, spacing.y)
	else:
		while next_time < duration - 2.0:
			obstacles.append({
				"time": next_time,
				"width": rng.randf_range(1.25, 2.0),
				"side": "top" if rng.randf() < 0.5 else "bottom",
				"depth": rng.randf_range(depth_range.x, depth_range.y),
				"shape": OBSTACLE_SHAPES[rng.randi() % OBSTACLE_SHAPES.size()],
			})
			next_time += rng.randf_range(spacing.x, spacing.y)
	_build_corridor()


func _build_corridor() -> void:
	corridor.clear()
	var step := 0.12
	for i in range(ceili(duration / step) + 2):
		var t := float(i) * step
		var top_depth := 0.0
		var bottom_depth := 0.0
		for obstacle in obstacles:
			var local: float = t - float(obstacle.time)
			var width: float = float(obstacle.width)
			if local < 0.0 or local > width:
				continue
			var progress := local / width
			var envelope := _obstacle_envelope(str(obstacle.shape), progress)
			var depth := float(obstacle.depth) * clampf(envelope, 0.0, 1.0)
			if obstacle.side == "top": top_depth = maxf(top_depth, depth)
			else: bottom_depth = maxf(bottom_depth, depth)
		corridor.append(Vector2(top_depth, 1.0 - bottom_depth))


func _obstacle_at(t: float, y: float) -> bool:
	# Пол и потолок (0 и 1) не считаются препятствием: верхняя граница коридора
	# проверяется как выступ сверху (0 + глубина), а нижняя — как выступ снизу (1 - глубина).
	# Шарик имеет ширину, поэтому проверяем коридор в нескольких точках вокруг него.
	for offset in [-BALL_HALF_WIDTH_SECONDS, -BALL_HALF_WIDTH_SECONDS * 0.5, 0.0, BALL_HALF_WIDTH_SECONDS * 0.5, BALL_HALF_WIDTH_SECONDS]:
		var limits := _corridor_at(t + offset)
		if limits.x > 0.0001 and y < limits.x + BALL_MARGIN:
			return true
		if limits.y < 0.9999 and y > limits.y - BALL_MARGIN:
			return true
	return false


func _corridor_at(t: float) -> Vector2:
	if corridor.size() < 2: return Vector2(0.0, 1.0)
	var step := 0.12
	var clamped := clampf(t, 0.0, float(corridor.size() - 1) * step)
	var index := clampi(int(clamped / step), 0, corridor.size() - 2)
	return corridor[index].lerp(corridor[index + 1], clampf((clamped - float(index) * step) / step, 0.0, 1.0))


func _obstacles_cleared() -> int:
	var total := 0
	for item in obstacles:
		if float(item.time) + float(item.width) < elapsed: total += 1
	return total


func _scan_songs() -> void:
	var selected_id_before_scan := str(tracks[selected_song].id) if not tracks.is_empty() and selected_song >= 0 and selected_song < tracks.size() else ""
	var previous_id := selected_id_before_scan
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_SONGS_DIR))
	_import_bundled_songs()
	var saved_config := ConfigFile.new()
	if previous_id.is_empty() and saved_config.load(SETTINGS_FILE) == OK:
		previous_id = str(saved_config.get_value("game", "selected_song_id", ""))
	tracks.clear()
	var directory := DirAccess.open(USER_SONGS_DIR)
	if directory == null: return
	directory.list_dir_begin()
	var name := directory.get_next()
	while not name.is_empty():
		if not directory.current_is_dir() and name.get_extension().to_lower() in ["mp3", "ogg", "oga", "wav"]:
			var path := USER_SONGS_DIR.path_join(name)
			var stream := _load_audio(path)
			var basename := name.get_basename()
			var lrc := USER_SONGS_DIR.path_join(basename + ".lrc")
			var txt := USER_SONGS_DIR.path_join(basename + ".txt")
			var text_path := lrc if FileAccess.file_exists(lrc) else (txt if FileAccess.file_exists(txt) else "")
			if not FileAccess.file_exists(lrc) and FileAccess.file_exists(SONGS_DIR.path_join(basename + ".lrc")):
				text_path = SONGS_DIR.path_join(basename + ".lrc")
			var length := stream.get_length() if stream != null else 180.0
			tracks.append({"id": name, "title": basename, "audio": path, "lyrics": text_path, "duration": length})
		name = directory.get_next()
	directory.list_dir_end()
	tracks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.title).nocasecmp_to(str(b.title)) < 0)
	if tracks.is_empty():
		selected_song = 0
	else:
		var found := -1
		for i in range(tracks.size()):
			if str(tracks[i].id) == previous_id: found = i
		selected_song = clampi(found if found >= 0 else selected_song, 0, tracks.size() - 1)
	_save_settings()


func _load_audio(path: String) -> AudioStream:
	var absolute_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(absolute_path)
		"ogg", "oga": return AudioStreamOggVorbis.load_from_file(absolute_path)
		"wav": return AudioStreamWAV.load_from_file(absolute_path)
		_: return null


func _import_bundled_songs() -> void:
	var bundled := DirAccess.open(SONGS_DIR)
	if bundled == null: return
	bundled.list_dir_begin()
	var name := bundled.get_next()
	while not name.is_empty():
		if not bundled.current_is_dir() and name.get_extension().to_lower() in ["mp3", "ogg", "oga", "wav", "lrc", "txt"]:
			var destination := USER_SONGS_DIR.path_join(name)
			if not FileAccess.file_exists(destination):
				var source_path := SONGS_DIR.path_join(name)
				var source_file := FileAccess.open(source_path, FileAccess.READ)
				var target_file := FileAccess.open(destination, FileAccess.WRITE)
				var copied := false
				if source_file != null and target_file != null:
					target_file.store_buffer(source_file.get_buffer(source_file.get_length()))
					copied = source_file.get_length() > 0
				if source_file != null: source_file.close()
				if target_file != null: target_file.close()
				# В экспортированной сборке исходный файл может быть упакован как импортированный ресурс.
				if not copied and name.get_extension().to_lower() in ["mp3", "ogg", "oga", "wav"]:
					var stream := _load_audio(source_path)
					if stream != null and ResourceSaver.save(stream, destination) == OK:
						copied = true
		# В экспортированной сборке исходный MP3 заменён на .import; берём из него имя и импортированный ресурс.
		elif not bundled.current_is_dir() and name.get_extension().to_lower() == "import":
			var source_path := SONGS_DIR.path_join(name)
			var original_name := name.trim_suffix(".import")
			var audio_ext := original_name.get_extension().to_lower()
			var destination := USER_SONGS_DIR.path_join(original_name)
			if audio_ext in ["mp3", "ogg", "oga", "wav"] and not FileAccess.file_exists(destination):
				var import_path := _imported_resource_path(source_path)
				var stream: AudioStream = null
				if not import_path.is_empty() and ResourceLoader.exists(import_path):
					stream = ResourceLoader.load(import_path) as AudioStream
				if stream != null and ResourceSaver.save(stream, destination) == OK:
					pass
		name = bundled.get_next()
	bundled.list_dir_end()


func _imported_resource_path(source_path: String) -> String:
	var import_file := source_path + ".import"
	if not FileAccess.file_exists(import_file):
		return ""
	var config := ConfigFile.new()
	if config.load(import_file) != OK:
		return ""
	return str(config.get_value("remap", "path", ""))


func _read_lyrics(path: String, song_length: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if path.is_empty() or not FileAccess.file_exists(path): return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return result
	var lines := file.get_as_text().split("\n")
	var lrc_regex := RegEx.new()
	lrc_regex.compile("\\[(\\d+):(\\d{1,2}(?:\\.\\d{1,3})?)\\]")
	for line in lines:
		var stripped := line.strip_edges()
		var matches := lrc_regex.search_all(stripped)
		if not matches.is_empty():
			var text := stripped
			for found in matches:
				text = text.replace(found.get_string(0), "")
			text = text.strip_edges()
			if not text.is_empty():
				for found in matches:
					var stamp := float(found.get_string(1)) * 60.0 + float(found.get_string(2))
					result.append({"time": stamp, "text": text})
	if not result.is_empty():
		result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.time) < float(b.time))
		return result
	var plain: Array[String] = []
	for line in lines:
		var clean := line.strip_edges()
		if not clean.is_empty() and not clean.begins_with("["): plain.append(clean)
	var step := maxf(2.5, song_length / maxf(1.0, float(plain.size())))
	for i in range(plain.size()): result.append({"time": float(i) * step, "text": plain[i]})
	return result


func _lyric_now() -> String:
	if mode == "map_editor" and not editor_lyrics.is_empty():
		var editor_current := ""
		for line in _built_timed_lyrics():
			if float(line.time) <= elapsed: editor_current = str(line.text)
			else: break
		return editor_current
	var current := ""
	for line in lyrics:
		var line_time := float(line.time)
		if line_time <= elapsed + float(settings.lyric_offset): current = str(line.text)
		else: break
	return current


func _open_song_directory() -> void:
	var path := ProjectSettings.globalize_path(SONGS_DIR)
	DirAccess.make_dir_recursive_absolute(path)
	OS.shell_open(path)
	_show_notice("Имена пары должны совпадать: песня.mp3 и песня.lrc")


func _on_files_dropped(files: PackedStringArray) -> void:
	var target := ProjectSettings.globalize_path(SONGS_DIR)
	DirAccess.make_dir_recursive_absolute(target)
	var copied := 0
	for source in files:
		if source.get_extension().to_lower() in ["mp3", "ogg", "oga", "wav", "lrc", "txt"]:
			var destination := target.path_join(source.get_file())
			if source != destination and DirAccess.copy_absolute(source, destination) == OK: copied += 1
		elif source.get_extension().to_lower() == "json":
			var maps_folder := _maps_exchange_dir()
			DirAccess.make_dir_recursive_absolute(maps_folder)
			var destination := maps_folder.path_join(source.get_file())
			if source != destination and DirAccess.copy_absolute(source, destination) == OK: copied += 1
	_scan_songs()
	_show_notice("Добавлено файлов: %d · карты можно импортировать из редактора" % copied)


func _setup_audio() -> void:
	music = AudioStreamPlayer.new()
	add_child(music)
	_refresh_input_devices()


func _refresh_input_devices() -> void:
	input_device_names = AudioServer.get_input_device_list()
	device_names = PackedStringArray(["Default"])
	for device in input_device_names:
		if not device_names.has(device):
			device_names.append(device)
	if not device_names.has(str(settings.mic_device)):
		settings.mic_device = "Default"
	AudioServer.input_device = str(settings.mic_device)
	input_mix_rate = maxf(1.0, AudioServer.get_input_mix_rate())


func _has_direct_input() -> bool:
	return ClassDB.class_exists("AudioServer") and AudioServer.has_method("set_input_device_active")


func _start_microphone() -> void:
	# Повторный запуск (возврат в меню, перезапуск карты, выход из редактора)
	# сначала освобождает прежний захват, чтобы голос работал с первой попытки.
	_release_microphone()
	notice_left = 0.0
	mic_attempted = true
	mic_live = false
	mic_signal_seen = false
	mic_level = 0.0
	mic_raw_level = 0.0
	voice_level_smooth = 0.0
	noise_floor = 0.003
	mic_wait_elapsed = 0.0
	mic_warning_shown = false
	input_frames_grabbed = 0
	if not bool(settings.voice_enabled):
		mic_attempted = false
		return
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
		mic_attempted = false
		_show_notice("Включи аудиовход в настройках проекта и ОС")
		return
	# Применяем устройство ввода до запуска AudioStreamMicrophone: если менять
	# input_device, когда поток захвата уже открыт, PulseAudio может оборвать
	# его (pa_stream_disconnect), и голос перестаёт работать.
	AudioServer.input_device = str(settings.mic_device)
	input_mix_rate = maxf(1.0, AudioServer.get_input_mix_rate())
	# Захват через шину с AudioEffectCapture (работает на всех версиях Godot 4.4+).
	var bus_index := AudioServer.get_bus_index("MicCapture")
	if bus_index < 0:
		bus_index = AudioServer.bus_count
		AudioServer.add_bus(bus_index)
		AudioServer.set_bus_name(bus_index, "MicCapture")
		AudioServer.set_bus_send(bus_index, "Master")
		AudioServer.set_bus_mute(bus_index, true)
	mic_capture = _find_mic_capture()
	if mic_capture == null:
		var capture_effect := AudioEffectCapture.new()
		capture_effect.buffer_length = 1.0
		AudioServer.add_bus_effect(bus_index, capture_effect)
		mic_capture = AudioServer.get_bus_effect(bus_index, 0)
	if mic_player == null:
		mic_player = AudioStreamPlayer.new()
		mic_player.stream = AudioStreamMicrophone.new()
		mic_player.bus = "MicCapture"
		add_child(mic_player)
	# Не останавливаем уже работающий AudioStreamMicrophone: некоторые аудиодрайверы
	# после stop() не открывают устройство повторно до перезапуска игры.
	if not mic_player.playing:
		mic_player.play()
	if mic_capture != null:
		mic_capture.clear_buffer()


func _release_microphone() -> void:
	# Освобождает устройство ввода и сбрасывает всё состояние захвата.
	# Плеер микрофона не останавливаем: AudioStreamMicrophone переиспользует
	# уже открытый поток ввода, и повторный старт после stop() в PulseAudio
	# иногда не поднимает захват (голос не работал в первой попытке).
	mic_attempted = false
	mic_live = false
	mic_signal_seen = false
	mic_wait_elapsed = 0.0
	mic_warning_shown = false
	input_frames_grabbed = 0
	mic_level = 0.0
	mic_raw_level = 0.0
	voice_level_smooth = 0.0


func _stop_microphone() -> void:
	_release_microphone()


func _seconds_to_frames(seconds: float) -> int:
	return maxi(1, int(seconds * input_mix_rate))


func _read_microphone(delta: float) -> void:
	if mic_attempted and not mic_live:
		mic_wait_elapsed += delta
	if not mic_attempted:
		mic_level = move_toward(mic_level, 0.0, delta * 8.0)
		mic_raw_level = 0.0
		voice_level_smooth = move_toward(voice_level_smooth, 0.0, delta * 8.0)
		return
	var rms := -1.0
	var frames := 0
	if mic_capture != null and mic_player != null and mic_player.playing:
		if not is_instance_valid(mic_capture):
			mic_capture = _find_mic_capture()
		if mic_capture != null:
			var available := mic_capture.get_frames_available()
			if available > 0:
				frames = mini(available, _seconds_to_frames(0.1))
				var samples := mic_capture.get_buffer(frames)
				if samples.size() > 0:
					rms = _samples_rms(samples)
				else:
					frames = 0
	if frames > 0 and rms >= 0.0:
		input_frames_grabbed += frames
		mic_raw_level = rms
		# Тишина всё равно приходит нулевыми сэмплами — это рабочий микрофон.
		if not mic_signal_seen:
			mic_signal_seen = true
			_show_notice("Микрофон подключён — пой громче, чтобы поднять шарик")
		mic_level = lerpf(mic_level, rms, 1.0 - exp(-delta * 22.0))
		voice_level_smooth = lerpf(voice_level_smooth, mic_level, 1.0 - exp(-delta * 16.0))
		# Автоматический шумовой порог: тянется к тишине и быстро замирает,
		# когда в микрофон поют.
		var target_floor := clampf(rms * 1.2, 0.001, 0.04)
		var k := 1.0 - exp(-delta * (0.6 if rms < noise_floor * 2.0 else 0.05))
		noise_floor = lerpf(noise_floor, target_floor, k)
		if not mic_live:
			mic_live = true
		return
	if not mic_live:
		mic_level = move_toward(mic_level, 0.0, delta * 8.0)
		mic_raw_level = 0.0
		voice_level_smooth = move_toward(voice_level_smooth, 0.0, delta * 8.0)
	if mic_wait_elapsed > 1.5 and not mic_live and not mic_warning_shown:
		mic_warning_shown = true
		_show_notice("Микрофон не захватывается: проверь устройство и разрешение ОС")


func _find_mic_capture() -> AudioEffectCapture:
	var bus_index := AudioServer.get_bus_index("MicCapture")
	if bus_index < 0:
		return null
	for i in range(AudioServer.get_bus_effect_count(bus_index)):
		var effect := AudioServer.get_bus_effect(bus_index, i)
		if effect is AudioEffectCapture:
			return effect
	return null


func _samples_rms(samples: PackedVector2Array) -> float:
	var energy := 0.0
	var count := samples.size()
	for i in range(count):
		var sample := samples[i]
		energy += (sample.x * sample.x + sample.y * sample.y) * 0.5
	return sqrt(energy / float(maxi(1, count)))


func _load_settings() -> void:
	settings = default_settings.duplicate()
	var config := ConfigFile.new()
	if config.load(SETTINGS_FILE) != OK: return
	for key in settings.keys():
		settings[key] = config.get_value("game", key, settings[key])
	settings.voice_enabled = bool(settings.voice_enabled)
	settings.voice_sensitivity = clampf(float(settings.voice_sensitivity), 0.5, 2.0)
	settings.volume = clampf(float(settings.volume), 0.0, 1.0)
	settings.fullscreen = bool(settings.fullscreen)
	settings.lyric_offset = clampf(float(settings.lyric_offset), -10.0, 10.0)
	settings.map_start_time = maxf(0.0, float(settings.map_start_time))
	settings.mic_device = str(settings.mic_device)


func _save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings.keys(): config.set_value("game", key, settings[key])
	config.set_value("game", "selected_song_id", str(tracks[selected_song].id) if not tracks.is_empty() else "")
	config.save(SETTINGS_FILE)


func _apply_volume() -> void:
	if music != null: music.volume_db = linear_to_db(maxf(float(settings.volume), 0.0001))


func _show_notice(value: String) -> void:
	notice = value
	notice_left = 4.0


func _setting_clicked(id: String) -> void:
	match id:
		"settings_back":
			_stop_microphone()
			mode = "menu"
			return
		"pause_settings_back":
			pause_settings = false
			return
		"setting_voice_value":
			settings.voice_enabled = not settings.voice_enabled
			if settings.voice_enabled: _start_microphone()
			else: _stop_microphone()
		"setting_mic_left", "setting_mic_right":
			if not device_names.is_empty():
				var i := maxi(0, device_names.find(str(settings.mic_device)))
				i = posmod(i + (-1 if id.ends_with("left") else 1), device_names.size())
				settings.mic_device = device_names[i]
			if mic_player != null and mic_player.playing:
				_stop_microphone()
			# Сначала применяем устройство ввода, затем запускаем захват:
			# раньше _refresh_input_devices() вызывался после старта микрофона
			# и мог сбросить открытый поток PulseAudio (pa_stream_disconnect).
			_refresh_input_devices()
			_start_microphone()
		"setting_sensitivity_left": settings.voice_sensitivity = maxf(0.5, float(settings.voice_sensitivity) - 0.1)
		"setting_sensitivity_right": settings.voice_sensitivity = minf(2.0, float(settings.voice_sensitivity) + 0.1)
		"setting_volume_left": settings.volume = maxf(0.0, float(settings.volume) - 0.1)
		"setting_volume_right": settings.volume = minf(1.0, float(settings.volume) + 0.1)
		"setting_lyric_offset_left": settings.lyric_offset = maxf(-10.0, float(settings.lyric_offset) - 0.1)
		"setting_lyric_offset_right": settings.lyric_offset = minf(10.0, float(settings.lyric_offset) + 0.1)
		"setting_fullscreen_value":
			settings.fullscreen = not settings.fullscreen
			_apply_window_mode()
	_save_settings()
	_apply_volume()
	if mode != "game" and mode != "countdown":
		_apply_window_mode()


func _hitbox_contains_control(point: Vector2) -> bool:
	for key in hitboxes.keys():
		var id := str(key)
		if id.begins_with("editor_obstacle_") or id == "editor_timeline" or id.begins_with("editor_map_"):
			continue
		if (hitboxes[key] as Rect2).has_point(point):
			return true
	return false


func _click(point: Vector2) -> void:
	for key in hitboxes.keys():
		if not (hitboxes[key] as Rect2).has_point(point): continue
		var id := str(key)
		if mode == "map_editor" and editor_import_picker and id.begins_with("editor_import_map_"):
			var hovered_index := int(id.trim_prefix("editor_import_map_"))
			if hovered_index != editor_import_hover_index:
				continue
		match mode:
			"menu":
				match id:
					"play": _start_game() if not tracks.is_empty() else _go_songs()
					"songs": _go_songs()
					"settings":
						mode = "settings"
						if settings.voice_enabled: _start_microphone()
					"map_editor": _open_map_editor()
					"exit": get_tree().quit()
			"songs":
				if id == "songs_back":
					_stop_microphone()
					mode = "menu"
				elif id == "add_song": _open_song_directory()
				elif id == "start_selected": _start_game()
				elif id.begins_with("song_"):
					selected_song = int(id.trim_prefix("song_"))
					_save_settings()
			"settings": _setting_clicked(id)
			"map_editor": _editor_clicked(id)
			"game", "countdown":
				if pause_menu and pause_settings:
					if id == "pause_settings_back" or id.begins_with("setting_"):
						_setting_clicked(id)
				elif id == "game_menu":
					if not pause_menu:
						_open_pause_menu()
					else:
						pause_menu = false
						pause_settings = false
				elif id == "pause":
					_toggle_pause()
				elif id == "pause_continue":
					_close_pause_menu()
				elif id == "pause_restart":
					_close_pause_menu()
					if pause_from_editor:
						_start_map_test()
					else:
						_start_game()
				elif id == "pause_settings":
					pause_settings = true
				elif id == "pause_main_menu":
					var was_editor := pause_from_editor
					_close_pause_menu()
					if was_editor:
						_resume_map_editor()
					else:
						_go_menu()
				elif id == "game_progress" and mode == "game" and not pause_menu:
					var progress_width := maxf(1.0, get_viewport_rect().size.x - 56.0)
					var fraction := clampf((get_local_mouse_position().x - 28.0) / progress_width, 0.0, 1.0)
					_seek_game(fraction * duration)
			"win", "crash":
				if id == "retry":
					if pause_from_editor:
						_start_map_test()
					else:
						_start_game()
				elif id == "result_menu":
					if pause_from_editor:
						_resume_map_editor()
					else:
						_go_menu()
		queue_redraw()
		return


func _go_songs() -> void:
	_stop_microphone()
	_scan_songs()
	mode = "songs"


func _resume_map_editor() -> void:
	# Возврат из пробного заезда обратно к плюсовой версии в редакторе.
	music.stop()
	music.stream_paused = false
	music_clock_active = false
	_stop_microphone()
	is_paused = false
	pause_menu = false
	pause_settings = false
	pause_from_editor = false
	if tracks.is_empty():
		mode = "menu"
		return
	var editor_song_id := str(tracks[editor_song_index].id) if editor_song_index >= 0 and editor_song_index < tracks.size() else ""
	_scan_songs()
	selected_song = 0
	for i in range(tracks.size()):
		if str(tracks[i].id) == editor_song_id:
			selected_song = i
			break
	selected_song = _paired_song_index(selected_song, "plus")
	editor_song_index = selected_song
	mode = "map_editor"
	duration = maxf(1.0, float(tracks[selected_song].duration))
	var saved_trim := _load_map_trim(str(tracks[selected_song].id), duration)
	editor_trim_start = saved_trim.x
	editor_trim_end = saved_trim.y
	playback_start = editor_trim_start
	playback_end = editor_trim_end
	map_start_time = _load_map_start(str(tracks[selected_song].id), duration)
	elapsed = map_start_time
	editor_playing = false
	editor_selected_obstacle = -1


func _go_menu() -> void:
	music.stop()
	music.stream_paused = false
	music_clock_active = false
	_stop_microphone()
	is_paused = false
	pause_menu = false
	pause_settings = false
	pause_from_editor = false
	mode = "menu"


func _open_pause_menu() -> void:
	if mode != "game" and mode != "countdown":
		return
	pause_menu = true
	pause_settings = false
	is_paused = true
	if music != null:
		music.stream_paused = true
	music_clock_active = false


func _close_pause_menu() -> void:
	pause_menu = false
	pause_settings = false
	is_paused = false
	if music != null and music.stream != null:
		music.stream_paused = false
		_resume_music_clock()


func _toggle_pause() -> void:
	if pause_menu:
		_close_pause_menu()
		return
	is_paused = not is_paused
	if music != null:
		music.stream_paused = is_paused
	if is_paused:
		music_clock_active = false
	else:
		_resume_music_clock()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		editor_drag_obstacle = -1
		return
	if event is InputEventMouseMotion and mode == "map_editor" and editor_drag_obstacle >= 0 and editor_drag_obstacle < editor_obstacles.size():
		var field := editor_field_rect.grow(-1.0)
		var ball_x := field.position.x + field.size.x * 0.24
		var screen_speed := field.size.x / MAP_SCREEN_SECONDS
		var obstacle: Dictionary = editor_obstacles[editor_drag_obstacle]
		var center_time: float = elapsed + (event.position.x - ball_x) / screen_speed + editor_drag_offset_time
		obstacle.time = clampf(center_time - float(obstacle.width) * 0.5, 0.0, maxf(0.0, duration - float(obstacle.width)))
		queue_redraw()
		return
	if mode == "map_editor" and editor_text_edit != null and editor_text_edit.has_focus() and event is InputEventKey:
		# В поле текста Enter отмечает выбранную строку, Esc выходит из редактора, остальные клавиши работают как обычно.
		if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_editor_clicked("editor_back")
			queue_redraw()
		elif event.pressed and not event.echo and event.keycode == KEY_ENTER and not event.shift_pressed:
			get_viewport().set_input_as_handled()
			_editor_mark_line()
			queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed:
		if mode == "map_editor" and editor_text_edit != null and editor_text_edit.has_focus() and event.button_index == MOUSE_BUTTON_LEFT:
			var local_click := get_viewport().get_mouse_position()
			if not Rect2(editor_text_edit.position, editor_text_edit.size).has_point(local_click):
				editor_text_edit.release_focus()
		if mode == "songs" and event.button_index == MOUSE_BUTTON_WHEEL_UP: scroll = maxi(0, scroll - 1)
		elif mode == "songs" and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll += 1
		elif mode == "map_editor" and editor_song_picker and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			editor_song_scroll = maxi(0, editor_song_scroll - 1)
		elif mode == "map_editor" and editor_song_picker and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			editor_song_scroll += 1
		elif mode == "map_editor" and event.button_index == MOUSE_BUTTON_WHEEL_UP and editor_list_rect.has_point(event.position):
			editor_list_scroll = maxi(0, editor_list_scroll - 1)
		elif mode == "map_editor" and event.button_index == MOUSE_BUTTON_WHEEL_DOWN and editor_list_rect.has_point(event.position):
			editor_list_scroll += 1
		elif mode == "map_editor" and event.button_index == MOUSE_BUTTON_LEFT and editor_trim_rect.grow(5.0).has_point(event.position):
			var trim_fraction := clampf((event.position.x - editor_trim_rect.position.x) / maxf(1.0, editor_trim_rect.size.x), 0.0, 1.0)
			var trim_time := trim_fraction * duration
			if absf(trim_time - editor_trim_start) <= absf(trim_time - editor_trim_end):
				_set_editor_trim(trim_time, editor_trim_end)
			else:
				_set_editor_trim(editor_trim_start, trim_time)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if mode == "map_editor" and not editor_song_picker:
				# Клик прямо по выступу в поле трассы выбирает его для редактирования.
				var clicked_obstacle := _hit_obstacle_at_point(event.position)
				if clicked_obstacle >= 0 and not _hitbox_contains_control(event.position):
					_select_editor_obstacle(clicked_obstacle, false)
					var clicked_data: Dictionary = editor_obstacles[clicked_obstacle]
					var clicked_center_time := float(clicked_data.time) + float(clicked_data.width) * 0.5
					var ball_x := editor_field_rect.position.x + editor_field_rect.size.x * 0.24
					var screen_speed := editor_field_rect.size.x / MAP_SCREEN_SECONDS
					var pointer_time: float = elapsed + (event.position.x - ball_x) / screen_speed
					editor_drag_offset_time = clicked_center_time - pointer_time
					editor_drag_obstacle = clicked_obstacle
					queue_redraw()
					return
			_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if mode == "map_editor":
			if editor_import_picker:
				if event.keycode == KEY_ESCAPE:
					editor_import_picker = false
				elif event.keycode in [KEY_UP, KEY_W]:
					editor_import_scroll = maxi(0, editor_import_scroll - 1)
				elif event.keycode in [KEY_DOWN, KEY_S]:
					editor_import_scroll += 1
				queue_redraw()
				return
			if editor_song_picker:
				if event.keycode == KEY_ESCAPE:
					editor_song_picker = false
				elif event.keycode in [KEY_UP, KEY_W]:
					editor_song_scroll = maxi(0, editor_song_scroll - 1)
				elif event.keycode in [KEY_DOWN, KEY_S]:
					editor_song_scroll += 1
				queue_redraw()
				return
			if event.keycode == KEY_ESCAPE:
				_editor_clicked("editor_back")
			elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				_editor_mark_line()
			elif event.keycode == KEY_SPACE:
				_editor_clicked("editor_play")
			elif event.keycode in [KEY_UP, KEY_W]:
				editor_lyric_line = maxi(0, editor_lyric_line - 1)
				_sync_editor_selection()
			elif event.keycode in [KEY_DOWN, KEY_S]:
				editor_lyric_line = mini(maxi(0, editor_lyrics.size() - 1), editor_lyric_line + 1)
				_sync_editor_selection()
			elif event.keycode == KEY_LEFT:
				_editor_seek_to(elapsed - 1.0)
			elif event.keycode == KEY_RIGHT:
				_editor_seek_to(elapsed + 1.0)
			queue_redraw()
			return
		if event.keycode == KEY_ESCAPE:
			if mode in ["game", "countdown"]:
				if pause_menu:
					if pause_settings:
						pause_settings = false
					else:
						_close_pause_menu()
				else:
					_open_pause_menu()
			elif mode == "menu": get_tree().quit()
			else:
				_stop_microphone()
				mode = "menu"
		elif event.keycode == KEY_SPACE and mode == "game" and not pause_menu:
			_toggle_pause()
		elif mode == "menu" and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_start_game() if not tracks.is_empty() else _go_songs()
		queue_redraw()
