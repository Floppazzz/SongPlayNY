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
const TRACK_WALL_COLOR := Color("20201f")
const TRACK_INTERIOR_COLOR := Color("14192b")
const CYAN := Color("f4c84e")
const VIOLET := Color("f4c84e")
const PANEL_HIGHLIGHT := Color("f5f3ec")
const BG_SHADER_PATH := "res://scripts/studio_backdrop.gdshader"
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
var playback_version := "minus"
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
var menu_record_angle := 0.0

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
var mic_read_accumulator := 0.0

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
var editor_list_manual_scroll := false
var editor_list_rect := Rect2()
var editor_list_visible := 1
var editor_timeline_rect := Rect2()
var editor_trim_rect := Rect2()
var editor_field_rect := Rect2()
var editor_song_picker := false
var editor_song_scroll := 0
var editor_song_index := -1
var editor_song_hover_index := -1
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
var backdrop_rect: ColorRect
var ambient_particles_node: GPUParticles2D
var panel_stylebox: StyleBoxFlat
var button_stylebox: StyleBoxFlat
var button_hover_stylebox: StyleBoxFlat
var accent_stylebox: StyleBoxFlat
var result_glass_stylebox: StyleBoxFlat
var editor_playhead_line: Line2D
var editor_time_label: Label
var editor_lyric_preview_label: Label
var editor_lyric_refresh_elapsed := 0.0
var result_intro_progress := 1.0
var ambient_time := 0.0
var _last_backdrop_grid_strength := -1.0

# --- Производительность: кэши и статические предрасчёты ---
# Кэш строк (растяжка, время, склонения) — чтобы не создавать строки каждый кадр.
var _str_cache: Dictionary = {}
# Кэш верхнего/нижнего края трассы для игрового поля (пересчёт только при движении).
var _corridor_cache_valid := false
var _corridor_cache_sig := ""
var _corridor_cache_rect := Rect2()
var _corridor_cache_ball_x := 0.0
var _corridor_cache_elapsed := -1.0
var _corridor_cache_mode := ""
var _corridor_cache_editor_ver := -1
var _corridor_cache_time := -1.0
var _corridor_fill_indices := PackedInt32Array()
var _corridor_fill_points := PackedVector2Array()
var _track_fill_top := PackedVector2Array()
var _track_fill_bottom := PackedVector2Array()
var _corridor_fill_colors := PackedColorArray()
var _corridor_cache_top := PackedVector2Array()
var _corridor_cache_bottom := PackedVector2Array()
var _corridor_cache_track := PackedVector2Array()
var _corridor_cache_top_smooth := PackedVector2Array()
var _corridor_cache_bottom_smooth := PackedVector2Array()
var _corridor_cache_wall_rects_top: Array[PackedVector2Array] = []
var _corridor_cache_wall_rects_bottom: Array[PackedVector2Array] = []
var _corridor_cache_finish_x := NAN
var _corridor_cache_finish_rects: Array[Rect2] = []
var _corridor_cache_preview_rect := Rect2()
var _corridor_cache_preview_top := PackedVector2Array()
var _corridor_cache_preview_bottom := PackedVector2Array()
var _corridor_cache_preview_track := PackedVector2Array()
var _corridor_cache_preview_wall_rects_top: Array[PackedVector2Array] = []
var _corridor_cache_preview_wall_rects_bottom: Array[PackedVector2Array] = []
var _corridor_cache_preview_sig := ""
var _editor_data_version := 0
var _editor_corridor_ver := -1
var _editor_corridor_sig := ""
var _editor_corridor_rect := Rect2()
var _editor_corridor_time := -1.0
var _editor_corridor_top := PackedVector2Array()
var _editor_corridor_bottom := PackedVector2Array()
var _editor_corridor_track := PackedVector2Array()
var _editor_corridor_top_smooth := PackedVector2Array()
var _editor_corridor_bottom_smooth := PackedVector2Array()
var _editor_corridor_wall_rects_top: Array[PackedVector2Array] = []
var _editor_corridor_wall_rects_bottom: Array[PackedVector2Array] = []
var _editor_corridor_rect_size := Vector2.ZERO
var _editor_finish_rects: Array[Rect2] = []
var _editor_finish_x := NAN
var _editor_finish_y0 := 0.0
var _editor_finish_y1 := 0.0
# Редактор: отдельные слои перерисовки (сетка/трасса/статика/бегунок).
var _editor_layer_corridor: Node2D
var _editor_layer_static: Node2D
var _editor_layer_overlay: Node2D
var _menu_layer_static: Node2D
var _menu_layer_label: Node2D
var _menu_layer_sig := ""
var _menu_label_center := Vector2.ZERO
var _menu_label_radius := 0.0
var _editor_layer_sig := ""
var _editor_layer_static_sig := ""
var _editor_layer_overlay_sig := ""
var _editor_layer_rects: Dictionary = {}
var _editor_hover_row := -1
var _editor_hover_obstacle := -1
# Кэш превью в меню выбора песни (пересчитывается только при смене размера).
var _preview_sig := ""
var _preview_top := PackedVector2Array()
var _preview_bottom := PackedVector2Array()
var _preview_top_smooth := PackedVector2Array()
var _preview_bottom_smooth := PackedVector2Array()
var _preview_wall_rects_top: Array[PackedVector2Array] = []
var _preview_wall_rects_bottom: Array[PackedVector2Array] = []
var _preview_stars: Array[Vector3] = []
var _preview_stars_rect := Rect2()
var _preview_beams: Array[PackedVector2Array] = []
var _preview_beams_rect := Rect2()
var _preview_bg_ready := false
var _stage_stars: Array[Vector3] = []
var _stage_stars_rect := Rect2()
var _stage_beams: Array[PackedVector2Array] = []
var _stage_beams_rect := Rect2()
var _songs_list_cache: Array[int] = []
var _songs_list_key := ""
var _songs_rows_cache: Array[Dictionary] = []
var _songs_rows_key := ""
var _editor_song_indices_cache: Array[int] = []
var _editor_song_indices_key := ""
var _map_doc_cache: Dictionary = {}
var _map_doc_cache_key := ""
var _lyric_timed_cache: Array[Dictionary] = []
var _lyric_timed_key := ""
var _lyric_now_cache := ""
var _lyric_next_cache := ""
var _lyric_cache_elapsed := -1.0
var _lyric_cache_sig := ""
var _editor_lyric_readout_key := ""
var _editor_lyric_readout_text := ""
var _editor_lyric_readout_size := -1
var _editor_lyric_readout_color := Color.TRANSPARENT
var _editor_time_text_cache := ""
var _editor_time_label_text := ""
var _songs_selected_key := ""
var _songs_rows_built_key := ""
var _songs_selected_pair := ""
# FPS-счётчик.
const FPS_COUNTER_ENABLED := true
const FPS_TITLE_INTERVAL := 0.5
var _fps_title_elapsed := 0.0
var _fps_value := 0.0
var _fps_base_title := ""
var _fps_title_shown := -1
var _fps_frames := 0
var _fps_frames_elapsed := 0.0
# Защита от лишних queue_redraw при движении мыши вне интерактивных зон.
var _mouse_redraw_rects_key := ""
var _mouse_redraw_rects: Array[Rect2] = []
var _mouse_last_pos := Vector2(-1.0, -1.0)
var _drawing_editor_layer := ""
# Кэш размеров текста (font.get_string_size — дорогой вызов).
var _text_width_cache: Dictionary = {}
# Текущий CanvasItem, на который рисуют хелперы (root или слой редактора).
var _canvas: CanvasItem = self
# Хитбоксы, которые рисуют слои редактора (трасса/выступы и статичный слой).
var _editor_layer_hits: Dictionary = {}
var _editor_static_hits: Dictionary = {}
var _editor_overlay_hits: Dictionary = {}
var _in_editor_layer := ""


func _ready() -> void:
	Engine.max_fps = 120
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var window := get_window()
	window.min_size = MIN_WINDOW_SIZE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(BASE_SIZE)
	font = ThemeDB.fallback_font
	_build_visual_theme()
	_setup_studio_backdrop()
	_setup_editor_layers()
	_setup_menu_layers()
	_setup_ambient_particles()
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


func _setup_studio_backdrop() -> void:
	editor_time_label = Label.new()
	editor_time_label.name = "EditorTimeReadout"
	editor_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	editor_time_label.add_theme_font_size_override("font_size", 14)
	editor_time_label.add_theme_color_override("font_color", MUTED)
	editor_time_label.z_index = 5
	editor_time_label.visible = false
	add_child(editor_time_label)
	editor_lyric_preview_label = Label.new()
	editor_lyric_preview_label.name = "EditorLyricPreview"
	editor_lyric_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	editor_lyric_preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	editor_lyric_preview_label.add_theme_font_size_override("font_size", 19)
	editor_lyric_preview_label.add_theme_color_override("font_color", GOLD)
	editor_lyric_preview_label.z_index = 5
	editor_lyric_preview_label.visible = false
	add_child(editor_lyric_preview_label)
	editor_playhead_line = Line2D.new()
	editor_playhead_line.name = "EditorPlayhead"
	editor_playhead_line.points = PackedVector2Array([Vector2(0.0, -5.0), Vector2(0.0, 23.0)])
	editor_playhead_line.width = 2.0
	editor_playhead_line.default_color = Color.WHITE
	editor_playhead_line.z_index = 10
	editor_playhead_line.visible = false
	add_child(editor_playhead_line)
	var backdrop_shader := load(BG_SHADER_PATH) as Shader
	backdrop_rect = ColorRect.new()
	backdrop_rect.name = "StudioBackdrop"
	backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_rect.z_index = -100
	if backdrop_shader != null:
		var backdrop_material := ShaderMaterial.new()
		backdrop_material.shader = backdrop_shader
		backdrop_rect.material = backdrop_material
	else:
		backdrop_rect.color = BACKGROUND
	add_child(backdrop_rect)
	move_child(backdrop_rect, 0)


func _setup_editor_layers() -> void:
	# Слои редактора карт: трасса/выступы/сетка и статичный таймлайн рисуются
	# отдельными узлами и перерисовываются только при изменении данных или масштаба,
	# а бегунок времени двигается каждый кадр только через position.x.
	var layer_script := load("res://scripts/editor_layer.gd") as Script
	_editor_layer_corridor = _make_editor_layer("corridor", 1, layer_script)
	_editor_layer_static = _make_editor_layer("static", 2, layer_script)
	_editor_layer_overlay = _make_editor_layer("overlay", 3, layer_script)


func _make_editor_layer(layer_id: String, layer_z: int, layer_script: Script) -> Node2D:
	var node := Node2D.new()
	node.name = "EditorLayer_" + layer_id
	node.set_script(layer_script)
	node.set("game", self)
	node.set("layer_name", layer_id)
	node.z_index = layer_z
	node.visible = false
	add_child(node)
	return node


func _setup_menu_layers() -> void:
	# Статичная часть вертушки (корпус, винил, бороздки, тонарм) рисуется один раз
	# отдельным слоем, а вращается только лейбл поворотом узла (без перерисовки).
	var layer_script := load("res://scripts/editor_layer.gd") as Script
	_menu_layer_static = _make_editor_layer("menu_static", 0, layer_script)
	_menu_layer_label = _make_editor_layer("menu_label", 1, layer_script)


func _menu_layout(size: Vector2) -> Dictionary:
	var radius := minf(175.0, minf(size.x * 0.16, size.y * 0.22))
	var deck_width := radius * 2.76
	var gap := 48.0
	var button_width := minf(300.0, size.x * 0.25)
	var group_width := deck_width + gap + button_width
	var group_left := (size.x - group_width) * 0.5
	var center := Vector2(group_left + deck_width * 0.5, size.y * 0.5 - 8.0)
	var buttons_x := group_left + deck_width + gap
	var button_y := (size.y - 324.0) * 0.5
	return {"radius": radius, "center": center, "buttons_x": buttons_x, "button_y": button_y, "button_width": button_width}


func _sync_menu_layers(size: Vector2) -> void:
	if _menu_layer_static == null:
		return
	var layout := _menu_layout(size)
	var sig := "%.2f|%.2f|%.2f|%.2f" % [size.x, size.y, layout.radius, layout.center.x]
	var show_layers := mode == "menu"
	_menu_layer_static.visible = show_layers
	_menu_layer_label.visible = show_layers
	if not show_layers:
		_menu_layer_sig = ""
		return
	var radius: float = layout.radius
	var center: Vector2 = layout.center
	var label_center := center + Vector2(-radius * 0.18, 0.0)
	_menu_label_center = label_center
	_menu_label_radius = (radius * 0.84 - 4.0) * 0.35
	_menu_layer_label.position = label_center
	_menu_layer_label.rotation = menu_record_angle
	if sig != _menu_layer_sig:
		_menu_layer_sig = sig
		_menu_layer_static.queue_redraw()
		_menu_layer_label.queue_redraw()


func draw_menu_layer_static(canvas: CanvasItem) -> void:
	if mode != "menu":
		return
	_canvas = canvas
	var size := get_viewport_rect().size
	var layout := _menu_layout(size)
	_draw_turntable_static(layout.center, layout.radius)
	_canvas = self


func draw_menu_layer_label(canvas: CanvasItem) -> void:
	if mode != "menu":
		return
	_canvas = canvas
	_draw_record_label(_menu_label_radius, (_menu_label_center - _menu_label_center))
	_canvas = self


func _setup_ambient_particles() -> void:
	ambient_particles_node = GPUParticles2D.new()
	ambient_particles_node.name = "StudioDust"
	ambient_particles_node.position = Vector2(BASE_SIZE.x * 0.5, BASE_SIZE.y * 0.5)
	ambient_particles_node.amount = 32
	ambient_particles_node.lifetime = 12.0
	ambient_particles_node.preprocess = 0.0
	ambient_particles_node.emitting = true
	ambient_particles_node.visibility_rect = Rect2(-BASE_SIZE * 0.6, BASE_SIZE * 1.2)
	ambient_particles_node.texture = _make_particle_texture()
	var particle_material := ParticleProcessMaterial.new()
	particle_material.direction = Vector3(0.1, -1.0, 0.0)
	particle_material.spread = 16.0
	particle_material.initial_velocity_min = 2.0
	particle_material.initial_velocity_max = 8.0
	particle_material.gravity = Vector3(0.0, -0.2, 0.0)
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(BASE_SIZE.x * 0.55, BASE_SIZE.y * 0.58, 1.0)
	particle_material.scale_min = 0.25
	particle_material.scale_max = 0.8
	particle_material.color = Color(0.45, 0.74, 1.0, 0.24)
	ambient_particles_node.process_material = particle_material
	ambient_particles_node.visibility_rect = Rect2(-BASE_SIZE * 0.6, BASE_SIZE * 1.2)
	ambient_particles_node.z_index = 1
	ambient_particles_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(ambient_particles_node)
	move_child(ambient_particles_node, 1)


func _make_particle_texture() -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var distance := Vector2(x, y).distance_to(Vector2(15.5, 15.5)) / 15.5
			var alpha := pow(maxf(0.0, 1.0 - distance), 3.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func _build_visual_theme() -> void:
	panel_stylebox = _make_visual_style(PANEL, BORDER, 13, 0, Color.TRANSPARENT, Vector2.ZERO)
	button_stylebox = _make_visual_style(Color("20212b"), BORDER, 9, 0, Color.TRANSPARENT, Vector2.ZERO)
	button_hover_stylebox = _make_visual_style(PANEL_HOVER, VIOLET, 9, 0, Color.TRANSPARENT, Vector2.ZERO)
	accent_stylebox = _make_visual_style(GOLD, Color("a68c47"), 9, 0, Color.TRANSPARENT, Vector2.ZERO)
	result_glass_stylebox = _make_visual_style(Color.TRANSPARENT, GOLD, 18, 0, Color.TRANSPARENT, Vector2.ZERO)


func _make_visual_style(fill: Color, border: Color, radius: int, shadow: int, shadow_tint: Color, shadow_offset: Vector2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(radius)
	style.shadow_color = shadow_tint
	style.shadow_size = shadow
	style.shadow_offset = shadow_offset
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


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
	var normal_style := _make_visual_style(Color("0c1020"), Color("35405c"), 10, 0, Color.TRANSPARENT, Vector2.ZERO)
	normal_style.content_margin_left = 10.0
	normal_style.content_margin_right = 10.0
	normal_style.content_margin_top = 8.0
	normal_style.content_margin_bottom = 8.0
	var focus_style := normal_style.duplicate()
	focus_style.border_color = GOLD
	editor_text_edit.add_theme_stylebox_override("normal", normal_style)
	editor_text_edit.add_theme_stylebox_override("focus", focus_style)
	editor_text_edit.text_changed.connect(_on_editor_text_changed)
	editor_text_edit.z_index = 5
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
	if mode == "map_editor":
		var playhead_fraction := clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
		editor_playhead_line.position = Vector2(editor_timeline_rect.position.x + editor_timeline_rect.size.x * playhead_fraction, editor_timeline_rect.position.y)
		editor_playhead_line.default_color = Color.WHITE
		editor_playhead_line.visible = not editor_song_picker and not editor_import_picker
	var grid_strength := 0.0 if mode in ["game", "countdown"] else 0.008
	if grid_strength != _last_backdrop_grid_strength and backdrop_rect.material is ShaderMaterial:
		var backdrop_material := backdrop_rect.material as ShaderMaterial
		backdrop_material.set_shader_parameter("grid_strength", grid_strength)
		_last_backdrop_grid_strength = grid_strength
	if mode in ["menu", "game", "countdown", "win", "crash"]:
		ambient_time += delta
	if mode == "menu":
		menu_record_angle = fposmod(menu_record_angle + delta * 0.72, TAU)
		if _menu_layer_label != null:
			_menu_layer_label.rotation = menu_record_angle
	if mode == "map_editor":
		var playhead_fraction := clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
		editor_playhead_line.position = Vector2(editor_timeline_rect.position.x + editor_timeline_rect.size.x * playhead_fraction, editor_timeline_rect.position.y)
	if mode in ["win", "crash"]:
		result_intro_progress = minf(result_intro_progress + delta * 1.8, 1.0)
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
				_editor_view_time_cache = elapsed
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
	var notice_was_active := notice_left > 0.0
	if notice_was_active:
		notice_left = maxf(0.0, notice_left - delta)
	if mode == "map_editor":
		_update_editor_time_label()
		if editor_playing:
			editor_lyric_refresh_elapsed += delta
			if editor_lyric_refresh_elapsed >= 0.1:
				editor_lyric_refresh_elapsed = 0.0
				_update_editor_lyric_readout()
	# Один раз в кадр (в конце) — перерисовка только когда на экране есть анимация.
	var animate_screen := mode in ["menu", "countdown"] or (mode == "game" and not is_paused)
	animate_screen = animate_screen or (mode in ["win", "crash"] and result_intro_progress < 1.0)
	animate_screen = animate_screen or (mode == "settings" and mic_attempted)
	animate_screen = animate_screen or notice_was_active
	animate_screen = animate_screen or (mode == "map_editor" and editor_playing)
	if animate_screen:
		queue_redraw()
	_update_fps_title(delta)


func _update_fps_title(delta: float) -> void:
	if not FPS_COUNTER_ENABLED:
		return
	_fps_frames += 1
	_fps_frames_elapsed += delta
	_fps_title_elapsed += delta
	if _fps_frames_elapsed >= 0.25:
		_fps_value = float(_fps_frames) / maxf(_fps_frames_elapsed, 0.0001)
		_fps_frames = 0
		_fps_frames_elapsed = 0.0
	if _fps_title_elapsed < FPS_TITLE_INTERVAL:
		return
	_fps_title_elapsed = 0.0
	if _fps_base_title.is_empty():
		_fps_base_title = str(ProjectSettings.get_setting("application/config/name", "Голосовой форсаж"))
	var fps_int := int(roundf(_fps_value))
	if fps_int == _fps_title_shown:
		return
	_fps_title_shown = fps_int
	get_window().title = "%s — %d FPS" % [_fps_base_title, fps_int]


func _update_editor_time_label() -> void:
	if editor_time_label == null:
		return
	var time_text := "ВРЕМЯ %s / %s" % [_clock(elapsed), _clock(duration)]
	if _editor_time_label_text != time_text:
		_editor_time_label_text = time_text
		editor_time_label.text = time_text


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
	_canvas = self
	var is_map_editor := mode == "map_editor"
	editor_time_label.visible = is_map_editor and not editor_song_picker and not editor_import_picker
	editor_lyric_preview_label.visible = is_map_editor and not editor_song_picker and not editor_import_picker
	editor_playhead_line.visible = is_map_editor and not editor_song_picker and not editor_import_picker
	_editor_layer_corridor.visible = is_map_editor
	_editor_layer_static.visible = is_map_editor
	_editor_layer_overlay.visible = is_map_editor
	_editor_layer_overlay.z_index = 20 if editor_song_picker or editor_import_picker else 3
	if not is_map_editor:
		_sync_editor_layers(false)
	if mode != "menu":
		_sync_menu_layers(get_viewport_rect().size)
	hitboxes.clear()
	if is_map_editor:
		for key in _editor_layer_hits.keys():
			hitboxes[key] = _editor_layer_hits[key]
		for key in _editor_static_hits.keys():
			hitboxes[key] = _editor_static_hits[key]
		for key in _editor_overlay_hits.keys():
			hitboxes[key] = _editor_overlay_hits[key]
	# Реальный размер видимой области в единицах базового разрешения:
	# при растяжении/полном экране (aspect expand) он может быть больше BASE_SIZE.
	var size := get_viewport_rect().size
	if is_map_editor:
		_sync_editor_layers(false)
	# StudioBackdrop renders the shared background behind every screen.
	match mode:
		"menu": _draw_menu(size)
		"songs": _draw_songs(size)
		"settings": _draw_settings(size)
		"map_editor": _draw_editor_chrome(size)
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
	elif is_map_editor and (editor_song_picker or editor_import_picker):
		for key in hitboxes.keys():
			var hit_id := str(key)
			var keep := false
			if editor_song_picker:
				keep = hit_id == "editor_song_picker_close" or hit_id.begins_with("editor_pick_song_") or hit_id in ["editor_song_scroll_up", "editor_song_scroll_down"]
			else:
				keep = hit_id == "editor_import_picker_close" or hit_id.begins_with("editor_import_map_") or hit_id in ["editor_import_scroll_up", "editor_import_scroll_down"]
			if not keep:
				hitboxes.erase(key)
	if notice_left > 0.0 and not notice.is_empty() and not (mode in ["game", "countdown"] and not is_paused) and mode != "settings" and not (pause_menu and not pause_settings):
		if mode == "map_editor":
			var toast_w := minf(520.0, size.x * 0.42)
			var toast := Rect2(size.x - toast_w - 18.0, 12.0, toast_w, 42.0)
			_canvas.draw_rect(toast, Color("15161e"), true, -1.0, 8.0)
			_canvas.draw_rect(toast, BORDER, false, 1.0, 8.0)
			var toast_text := _ellipsize(notice, maxi(12, int((toast_w - 24.0) / 7.5)))
			_canvas.draw_string(font, Vector2(toast.position.x + 12.0, toast.position.y + 26.0), toast_text, HORIZONTAL_ALIGNMENT_LEFT, toast.size.x - 24.0, 12, CORAL)
		else:
			_center_text(notice, Vector2(size.x * 0.5, size.y - 25.0), 14, CORAL)


func _header(size: Vector2) -> void:
	_canvas.draw_rect(Rect2(0, 67, size.x, 3), Color(CYAN.r, CYAN.g, CYAN.b, 0.18))
	_canvas.draw_rect(Rect2(0, 69, size.x, 1), Color("29314a"))


func _draw_menu(size: Vector2) -> void:
	var layout := _menu_layout(size)
	var radius: float = layout.radius
	var center: Vector2 = layout.center
	var buttons_x: float = layout.buttons_x
	var button_y: float = layout.button_y
	var button_width: float = layout.button_width
	_sync_menu_layers(size)
	if not tracks.is_empty():
		_center_text(_ellipsize(str(tracks[selected_song].title), 37), Vector2(center.x, center.y + radius + 56), 13, MUTED)
	_button("play", Rect2(buttons_x, button_y, button_width, 52), "ИГРАТЬ", true)
	_button("songs", Rect2(buttons_x, button_y + 68, button_width, 52), "ВЫБОР ПЕСНИ")
	_button("settings", Rect2(buttons_x, button_y + 136, button_width, 52), "НАСТРОЙКИ")
	_button("map_editor", Rect2(buttons_x, button_y + 204, button_width, 52), "СОЗДАТЬ КАРТУ")
	_button("exit", Rect2(buttons_x, button_y + 272, button_width, 52), "ВЫХОД")
	_canvas.draw_string(font, Vector2(buttons_x, button_y + 350), "Песен в библиотеке: %d" % tracks.size(), HORIZONTAL_ALIGNMENT_LEFT, button_width, 13, MUTED)


func _draw_turntable(center: Vector2, radius: float) -> void:
	# Совместимость: полная отрисовка вертушки (статика + лейбл).
	_draw_turntable_static(center, radius)
	_canvas.draw_set_transform(center + Vector2(-radius * 0.18, 0.0), menu_record_angle)
	_draw_record_label((radius * 0.84 - 4.0) * 0.35, Vector2.ZERO)
	_canvas.draw_set_transform(Vector2.ZERO)
	_canvas.draw_circle(center, 4.0, BACKGROUND)


func _draw_turntable_static(center: Vector2, radius: float) -> void:
	# Стилизованный вид сверху: корпус, винил с бороздками и тонарм рисуются один раз
	# статичным слоем; вращается только лейбл поворотом узла.
	var deck := Rect2(center.x - radius * 1.38, center.y - radius * 1.12, radius * 2.76, radius * 2.24)
	_canvas.draw_rect(Rect2(deck.position + Vector2(8.0, 15.0), deck.size), Color(0.0, 0.0, 0.0, 0.56), true, -1.0, 28.0)
	_canvas.draw_rect(deck, Color("151827"), true, -1.0, 28.0)
	_canvas.draw_rect(deck, Color("49506b"), false, 2.0, 28.0)
	_canvas.draw_rect(Rect2(deck.position.x + 16.0, deck.position.y + 16.0, deck.size.x - 32.0, deck.size.y - 32.0), Color("1b1f31"), false, 1.0, 20.0)
	var platter_center := center + Vector2(-radius * 0.18, 0.0)
	var platter_radius := radius * 0.84
	_canvas.draw_circle(platter_center, platter_radius + 12.0, Color("090b14"))
	_canvas.draw_arc(platter_center, platter_radius + 9.0, 0.0, TAU, 96, Color("6d7590"), 2.0, true)
	_canvas.draw_circle(platter_center, platter_radius + 3.0, Color("20243a"))
	_draw_record_static(platter_center, platter_radius - 4.0)
	var tonearm_pivot := center + Vector2(radius * 0.92, -radius * 0.73)
	var tonearm_end := center + Vector2(radius * 0.60, radius * 0.56)
	_canvas.draw_circle(tonearm_pivot + Vector2(2.0, 3.0), radius * 0.13, Color("080a11"))
	_canvas.draw_circle(tonearm_pivot, radius * 0.13, Color("bbc2d8"))
	_canvas.draw_circle(tonearm_pivot, radius * 0.075, Color("41475c"))
	_canvas.draw_line(tonearm_pivot, tonearm_end, Color("080a11"), radius * 0.065, true)
	_canvas.draw_line(tonearm_pivot, tonearm_end, Color("c4c9d9"), radius * 0.036, true)
	_canvas.draw_line(tonearm_end, tonearm_end + Vector2(-radius * 0.09, radius * 0.05), CORAL, 4.0, true)
	_canvas.draw_circle(tonearm_end, radius * 0.055, Color("353a4e"))
	_canvas.draw_circle(tonearm_end, radius * 0.028, CYAN)
	var control_center := center + Vector2(radius * 1.02, radius * 0.76)
	_canvas.draw_circle(control_center, radius * 0.14, Color("0b0d16"))
	_canvas.draw_circle(control_center, radius * 0.095, GOLD)
	_canvas.draw_circle(control_center, radius * 0.045, Color("fff0bd"))
	var power_indicator := center + Vector2(-radius * 1.04, radius * 0.76)
	_canvas.draw_circle(power_indicator, 7.0, Color(CORAL.r, CORAL.g, CORAL.b, 0.14))
	_canvas.draw_circle(power_indicator, 3.0, CORAL)
	_center_text("33⅓ RPM", center + Vector2(radius * 0.92, radius * 0.28), 9, MUTED)
	_canvas.draw_circle(platter_center, 4.0, BACKGROUND)


func _draw_record_static(center: Vector2, radius: float) -> void:
	_canvas.draw_circle(center + Vector2(8, 11), radius, Color(0, 0, 0, 0.72))
	_canvas.draw_circle(center, radius, Color("08090f"))
	_canvas.draw_arc(center, radius - 4.0, 0.0, TAU, 96, Color("62677a"), 2.0, true)
	for i in range(16):
		var groove := radius - 13.0 - float(i) * 7.5
		if groove < radius * 0.39:
			break
		var shade := 0.11 + float(i % 3) * 0.018
		_canvas.draw_arc(center, groove, 0.0, TAU, 72, Color(shade, shade, shade + 0.025, 0.96), 1.0, true)
	_canvas.draw_arc(center, radius - 10.0, 0.0, TAU, 72, Color("777b8e"), 1.0, true)


func _draw_record_label(label_radius: float, _offset: Vector2) -> void:
	# Лейбл винила: рисуется в локальных координатах узла-лейбла, вращается узлом.
	_canvas.draw_circle(Vector2.ZERO, label_radius + 3.0, Color("b73858"))
	_canvas.draw_circle(Vector2.ZERO, label_radius, CORAL)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var mark_center := Vector2(cos(angle), sin(angle)) * label_radius * 0.74
		_canvas.draw_circle(mark_center, maxf(1.5, label_radius * 0.05), Color("5f1d37"))
	_canvas.draw_rect(Rect2(-label_radius * 0.08, -label_radius * 0.57, label_radius * 0.16, label_radius * 0.24), PAPER, true, -1.0, 2.0)
	_canvas.draw_circle(Vector2.ZERO, label_radius * 0.18, Color("5f1d37"))
	_canvas.draw_circle(Vector2.ZERO, 4.0, BACKGROUND)


func _draw_songs(size: Vector2) -> void:
	_header(size)
	_canvas.draw_string(font, Vector2(31, 103), "ВЫБОР ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	_canvas.draw_string(font, Vector2(28, 153), "Твоя коллекция", HORIZONTAL_ALIGNMENT_LEFT, -1, 39, PAPER)
	_canvas.draw_string(font, Vector2(32, 182), "Песни и тексты синхронизируются по одинаковому имени файла.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	_button("songs_back", Rect2(size.x - 155, 82, 125, 34), "В МЕНЮ")
	var list := Rect2(25, 210, minf(465.0, size.x * 0.39), size.y - 242)
	_panel(list)
	_canvas.draw_string(font, list.position + Vector2(18, 31), "ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	var row_h := 60.0
	var song_groups := _song_group_indices()
	var visible := maxi(1, int((list.size.y - 125.0) / row_h))
	var start := clampi(scroll, 0, maxi(0, song_groups.size() - visible))
	for slot in range(start, mini(song_groups.size(), start + visible)):
		var i: int = song_groups[slot]
		var pair_key := _song_pair_key(str(tracks[i].title))
		var group_selected := not tracks.is_empty() and pair_key == _song_pair_key(str(tracks[selected_song].title))
		var row_track := _paired_song_index(i, playback_version)
		if not _track_has_version(row_track, playback_version):
			row_track = i
		var row := Rect2(list.position + Vector2(12, 48 + (slot - start) * row_h), Vector2(list.size.x - 24, 52))
		_panel(row, Color("24291e") if group_selected else PANEL_HOVER)
		_canvas.draw_circle(row.position + Vector2(26, 26), 17, [GOLD, Color("a182ff"), CORAL][slot % 3])
		_center_text("♫", row.position + Vector2(26, 26), 15, BACKGROUND)
		_canvas.draw_string(font, row.position + Vector2(52, 22), _ellipsize(pair_key, 40), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 74, 13, PAPER)
		var lyrics_badge := "LRC" if str(tracks[row_track].lyrics).get_extension().to_lower() == "lrc" else ("TXT" if not str(tracks[row_track].lyrics).is_empty() else "НЕТ ТЕКСТА")
		var versions := ("ПЛЮС" if _track_has_version(_paired_song_index(i, "plus"), "plus") else "")
		if _track_has_version(_paired_song_index(i, "minus"), "minus"):
			versions += " · МИНУС" if not versions.is_empty() else "МИНУС"
		_canvas.draw_string(font, row.position + Vector2(52, 41), "%s  ·  %s  ·  %s" % [_clock(float(tracks[row_track].duration)), lyrics_badge, versions], HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 60, 10, MUTED)
		_add_hit("song_%d" % i, row)
	_button("add_song", Rect2(list.position + Vector2(14, list.size.y - 57), Vector2(list.size.x - 28, 39)), "ОТКРЫТЬ ПАПКУ С ПЕСНЯМИ", true)
	var preview := Rect2(list.end.x + 18, 210, size.x - list.end.x - 43, size.y - 242)
	_panel(preview)
	if tracks.is_empty():
		_center_text("Добавь аудио и текст в папку:\n" + ProjectSettings.globalize_path(SONGS_DIR), preview.get_center(), 14, PAPER)
	else:
		_center_text("ВЫБРАННЫЙ ТРЕК", Vector2(preview.get_center().x, preview.position.y + 36), 11, MUTED)
		_center_text(_ellipsize(_map_group_key(str(tracks[selected_song].title)), 37), Vector2(preview.get_center().x, preview.position.y + 68.0), 19, PAPER)
		var minus_index := _paired_song_index(selected_song, "minus")
		var plus_index := _paired_song_index(selected_song, "plus")
		var has_minus := _track_has_version(minus_index, "minus")
		var has_plus := _track_has_version(plus_index, "plus")
		var mode_y := preview.end.y - 118.0
		var track_rect := Rect2(preview.position.x + 14.0, preview.position.y + 100.0, preview.size.x - 28.0, maxf(120.0, mode_y - preview.position.y - 146.0))
		if not _draw_saved_map_preview(track_rect, selected_song):
			_draw_corridor(track_rect, true)
		_center_text("РЕЖИМ ВОСПРОИЗВЕДЕНИЯ", Vector2(preview.get_center().x, mode_y - 5.0), 11, MUTED)
		var mode_w := 138.0
		var mode_x := preview.get_center().x - mode_w - 6.0
		_button("play_minus", Rect2(mode_x, mode_y + 12.0, mode_w, 36.0), "МИНУС" if has_minus else "МИНУС · НЕТ", playback_version == "minus")
		_button("play_plus", Rect2(preview.get_center().x + 6.0, mode_y + 12.0, mode_w, 36.0), "ПЛЮС" if has_plus else "ПЛЮС · НЕТ", playback_version == "plus")
		_button("start_selected", Rect2(preview.end.x - 153, preview.end.y - 56, 133, 39), "СТАРТ", true)


func _editor_layout(size: Vector2) -> Dictionary:
	var margin := 32.0
	var right := size.x - margin
	var left_width := clampf(size.x * 0.30, 360.0, 500.0)
	var gap := 16.0
	var field_x := margin + left_width + gap
	var field_width := right - field_x
	var main_top := 130.0
	var main_bottom := size.y - 260.0
	var main_height := maxf(260.0, main_bottom - main_top)
	var song_y := main_top + 2.0
	var song_h := 30.0
	var field_header := Rect2(field_x, song_y, field_width, 28.0)
	var field := Rect2(field_x, field_header.end.y + 4.0, field_width, maxf(120.0, main_bottom - field_header.end.y - 4.0))
	var timeline := Rect2(margin, size.y - 220.0, size.x - margin * 2.0, 18.0)
	var controls_y := size.y - 154.0
	var obstacle_y := size.y - 50.0
	var trim_y := size.y - 102.0
	var text_y := main_top + 98.0
	var text_h := clampf(main_height * 0.25, 78.0, 126.0)
	var list_y := text_y + text_h + 10.0
	var actions_y := main_bottom - 38.0
	var list_rect := Rect2(margin + 8.0, list_y, left_width - 16.0, maxf(60.0, actions_y - list_y - 8.0))
	var trim_bar := Rect2(margin, trim_y + 22.0, size.x - margin * 2.0, 12.0)
	return {
		"margin": margin, "right": right, "left_width": left_width, "gap": gap,
		"field_x": field_x, "field_width": field_width, "main_top": main_top,
		"main_bottom": main_bottom, "main_height": main_height, "song_y": song_y,
		"song_h": song_h, "field_header": field_header, "field": field,
		"timeline": timeline, "controls_y": controls_y, "obstacle_y": obstacle_y,
		"trim_y": trim_y, "text_y": text_y, "text_h": text_h, "list_rect": list_rect,
		"actions_y": actions_y, "trim_bar": trim_bar,
	}


func _editor_state_sig() -> String:
	# Сигнатура статичных данных редактора: всё, от чего зависят слои трассы и таймлайна.
	# Меняется только при правке карты/текста/выбора — не каждый кадр.
	var parts := PackedStringArray()
	parts.append("%d|%d|%d|%d|%d" % [_editor_data_version, editor_obstacles.size(), editor_lyrics.size(), editor_selected_obstacle, editor_lyric_line])
	parts.append("%d|%d|%d" % [int(duration * 1000.0), int(editor_trim_start * 1000.0), int(editor_trim_end * 1000.0)])
	parts.append("%d" % int(map_start_time * 1000.0))
	for obstacle in editor_obstacles:
		parts.append("%.6f:%.6f:%s:%.6f:%s" % [float(obstacle.time), float(obstacle.width), str(obstacle.side), float(obstacle.depth), str(obstacle.shape)])
	for line in editor_lyrics:
		parts.append("%d" % int(float(line.time) * 1000.0))
	return "|".join(parts)


func _bump_editor_data() -> void:
	_editor_data_version += 1


func _sync_editor_layers(force_redraw: bool) -> void:
	# Раскладывает редактор на слои: трасса/сетка/выступы и статичный таймлайн
	# перерисовываются только при изменении данных или размера, бегунок — только position.x.
	if _editor_layer_corridor == null:
		return
	var size := get_viewport_rect().size
	var layout := _editor_layout(size)
	var field: Rect2 = layout.field
	var timeline: Rect2 = layout.timeline
	editor_field_rect = field
	editor_timeline_rect = timeline
	editor_trim_rect = layout.trim_bar
	editor_list_rect = layout.list_rect
	# Позиции Label-ов и поля ввода (лёгкие свойства, без перерисовки).
	editor_text_edit.position = Vector2(layout.margin + 10.0, layout.text_y)
	editor_text_edit.size = Vector2(layout.left_width - 20.0, layout.text_h)
	editor_time_label.position = Vector2(layout.margin, timeline.position.y + 27.0)
	editor_time_label.size = Vector2(size.x - layout.margin * 2.0, 24.0)
	editor_lyric_preview_label.position = Vector2(layout.margin, timeline.position.y + 47.0)
	editor_lyric_preview_label.size = Vector2(size.x - layout.margin * 2.0, 34.0)
	var state_sig := _editor_state_sig()
	var view_state_sig := "%.2f|%.2f|%s|%s" % [size.x, size.y, str(editor_song_picker), str(editor_playing)]
	var corridor_sig := "%s|%s|%.6f|%d" % [state_sig, view_state_sig, _editor_view_time(), editor_selected_obstacle]
	# Трасса обновляется по времени прослушивания, статичная часть — только по смене состояния.
	if force_redraw or corridor_sig != _editor_layer_sig:
		_editor_layer_sig = corridor_sig
		_editor_layer_corridor.queue_redraw()
	var static_sig := "%s|%s|%s|%d|%d" % [state_sig, view_state_sig, str(editor_import_picker), editor_lyric_line, _editor_data_version]
	# Статичный слой (текст, списки, таймлайн) — при правке текста/строк/выбора/масштаба.
	if force_redraw or static_sig != _editor_layer_static_sig:
		_editor_layer_static_sig = static_sig
		_editor_layer_static.queue_redraw()
	var overlay_sig := "%s|%s|%s" % [static_sig, str(editor_import_picker), str(editor_lyric_line)]
	# Оверлей (пикер песен/импорта, строка-подсказка) — только когда меняется его состояние.
	if force_redraw or overlay_sig != _editor_layer_overlay_sig:
		_editor_layer_overlay_sig = overlay_sig
		_editor_layer_overlay.queue_redraw()
	# Бегунок времени: каждый кадр двигаем только позицию, без перерисовки сетки и таймлайна.
	var progress_x := timeline.position.x + timeline.size.x * clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
	editor_playhead_line.position = Vector2(progress_x, timeline.position.y)
	editor_playhead_line.visible = mode == "map_editor" and not editor_song_picker and not editor_import_picker


func draw_editor_layer_corridor(canvas: CanvasItem) -> void:
	# Слой трассы и выступов редактора: перерисовывается только при правке карты/масштабе.
	if mode != "map_editor":
		return
	_canvas = canvas
	_in_editor_layer = "corridor"
	_editor_layer_hits.clear()
	_panel(editor_field_rect, Color("0e0f16"))
	_draw_editor_field_track(editor_field_rect.grow(-1.0))
	# Хитбоксы выступов (клик по выступу в поле трассы).
	if not editor_song_picker:
		var field := editor_field_rect.grow(-1.0)
		for obstacle_index in range(editor_obstacles.size()):
			var hit_rect := _obstacle_screen_rect(field, editor_obstacles[obstacle_index])
			if hit_rect.size.x > 0.0:
				_add_hit("editor_obstacle_%d" % obstacle_index, hit_rect)
	_in_editor_layer = ""
	_canvas = self


func draw_editor_layer_static(canvas: CanvasItem) -> void:
	# Статичный слой: заголовок, панель текста, таймлайн-метки, контролы.
	# Не перерисовывается, пока редактор играет — в это время меняется только бегунок.
	if mode != "map_editor":
		return
	_canvas = canvas
	_in_editor_layer = "static"
	_editor_static_hits.clear()
	var size := get_viewport_rect().size
	var layout := _editor_layout(size)
	_draw_editor_static(size, layout)
	_in_editor_layer = ""
	_canvas = self


func draw_editor_layer_overlay(canvas: CanvasItem) -> void:
	if mode != "map_editor":
		return
	_editor_overlay_hits.clear()
	_canvas = canvas
	_in_editor_layer = "overlay"
	var size := get_viewport_rect().size
	_draw_editor_overlay(size)
	_in_editor_layer = ""
	_canvas = self


var _editor_view_time_cache := -1.0


func _editor_view_time() -> float:
	# Во время прослушивания двигаем трассу синхронно с аудио и бегунком.
	if not editor_playing:
		_editor_view_time_cache = elapsed
		return elapsed
	_editor_view_time_cache = elapsed
	return elapsed


func _draw_editor_field_track(field: Rect2) -> void:
	# Трасса редактора: фон сцены, стекло, выступы и края рисуются из кэша,
	# который зависит от данных карты, размера поля и времени превью.
	# Во время прослушивания вид трассы не скроллится: двигается только бегунок.
	var time_now := _editor_view_time()
	var state_sig := _editor_state_sig()
	var sig := "%s|%.2f|%.2f|%.2f|%.2f|%.6f" % [state_sig, field.position.x, field.position.y, field.size.x, field.size.y, time_now]
	if sig == _editor_corridor_sig:
		_draw_cached_editor_track(field)
		return
	_editor_corridor_sig = sig
	_editor_corridor_rect = field
	_editor_corridor_time = time_now
	var ball_x := field.position.x + field.size.x * 0.24
	var screen_speed := field.size.x / MAP_SCREEN_SECONDS
	_build_track_cache(field, ball_x, screen_speed, time_now, true, _editor_corridor_top, _editor_corridor_bottom, _editor_corridor_track, _editor_corridor_top_smooth, _editor_corridor_bottom_smooth, _editor_corridor_wall_rects_top, _editor_corridor_wall_rects_bottom, _editor_finish_rects, true)
	_draw_cached_editor_track(field)


func _draw_cached_editor_track(field: Rect2) -> void:
	_draw_stage_backdrop(field)
	_canvas.draw_rect(field, TRACK_WALL_COLOR, true)
	_track_fill_top = _editor_corridor_top_smooth
	_track_fill_bottom = _editor_corridor_bottom_smooth
	_draw_track_cached(field, _editor_corridor_track, _editor_corridor_top_smooth, _editor_corridor_bottom_smooth, _editor_corridor_wall_rects_top, _editor_corridor_wall_rects_bottom)
	_draw_editor_finish(field)
	if editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size():
		var obstacle: Dictionary = editor_obstacles[editor_selected_obstacle]
		var ball_x := field.position.x + field.size.x * 0.24
		var screen_speed := field.size.x / MAP_SCREEN_SECONDS
		var marker_time := float(obstacle.time) + float(obstacle.width) * 0.5
		var marker_x := ball_x + (marker_time - elapsed) * screen_speed
		var marker_y := field.position.y + (0.04 if obstacle.side == "top" else 0.96) * field.size.y
		_canvas.draw_circle(Vector2(marker_x, marker_y), 7.0, Color("15161e"), true)
		_canvas.draw_arc(Vector2(marker_x, marker_y), 7.0, 0.0, TAU, 24, GOLD, 2.0, true)
	var ball_radius := clampf(field.size.y * 0.043, 20.0, 32.0)
	var ball_center_y := clampf(field.position.y + 0.5 * field.size.y, field.position.y + ball_radius, field.end.y - ball_radius)
	_draw_ball(Vector2(field.position.x + field.size.x * 0.24, ball_center_y), ball_radius)


func _draw_editor_finish(field: Rect2) -> void:
	var ball_x := field.position.x + field.size.x * 0.24
	var screen_speed := field.size.x / MAP_SCREEN_SECONDS
	var finish_time := editor_trim_end
	var finish_x := ball_x + (finish_time - elapsed) * screen_speed
	if finish_x + 22.0 < field.position.x or finish_x - 22.0 > field.end.x:
		return
	_canvas.draw_rect(Rect2(finish_x - 4.0, field.position.y, 8.0, field.size.y), Color("f4c84e"), true)
	var cell := 12.0
	var rows := maxi(1, int(ceil(field.size.y / cell)))
	for row in range(rows):
		var left_y := field.position.y + float(row) * cell
		var left_h := minf(cell, field.end.y - left_y)
		_canvas.draw_rect(Rect2(finish_x - 22.0, left_y, 18.0, left_h), Color("f5f3ec") if row % 2 == 0 else Color("1a1b22"), true)
		_canvas.draw_rect(Rect2(finish_x + 4.0, left_y, 18.0, left_h), Color("1a1b22") if row % 2 == 0 else Color("f5f3ec"), true)
	_canvas.draw_line(Vector2(finish_x - 22.0, field.position.y), Vector2(finish_x - 22.0, field.end.y), Color("f4c84e"), 2.0)
	_canvas.draw_line(Vector2(finish_x + 22.0, field.position.y), Vector2(finish_x + 22.0, field.end.y), Color("f4c84e"), 2.0)


func _draw_editor_chrome(size: Vector2) -> void:
	# Хитбоксы и поле ввода основного экрана редактора (перерисовывается в _draw).
	_header(size)
	var layout := _editor_layout(size)
	_editor_sync_hits(size, layout)
	var toolbar_items := [
		["editor_export", "ЭКСПОРТ", 82.0],
		["editor_import", "ИМПОРТ", 78.0],
		["editor_open_maps_folder", "ПАПКА", 66.0],
		["editor_save", "СОХРАНИТЬ", 94.0],
		["editor_test", "ТЕСТ", 58.0],
	]
	var field_header: Rect2 = layout.field_header
	var toolbar_right := field_header.end.x - 6.0
	var toolbar_y := field_header.position.y - 2.0
	var toolbar_h := 24.0
	for item in toolbar_items:
		var item_width: float = item[2]
		toolbar_right -= item_width
		_add_hit(str(item[0]), Rect2(toolbar_right, toolbar_y, item_width, toolbar_h))
		toolbar_right -= 4.0
	var margin: float = layout.margin
	var right: float = layout.right
	var controls_y: float = layout.controls_y
	_add_hit("editor_back", Rect2(margin, controls_y, 76.0, 34.0))
	_add_hit("editor_seek_back", Rect2(margin + 82.0, controls_y, 58.0, 34.0))
	_add_hit("editor_play", Rect2(margin + 146.0, controls_y, 100.0, 34.0))
	_add_hit("editor_seek_forward", Rect2(margin + 252.0, controls_y, 58.0, 34.0))
	var start_clock := _clock_ms(map_start_time)
	var start_w := _text_width(start_clock, 12)
	var start_group_w := 26.0 + 6.0 + start_w + 6.0 + 26.0 + 6.0 + 116.0 + 6.0 + 60.0
	var start_group_x := maxf(margin + 316.0, right - start_group_w)
	_add_hit("editor_start_minus", Rect2(start_group_x, controls_y + 3.0, 26.0, 28.0))
	_add_hit("editor_start_plus", Rect2(start_group_x + 38.0 + start_w, controls_y + 3.0, 26.0, 28.0))
	var start_here_x := start_group_x + 70.0 + start_w
	_add_hit("editor_start_here", Rect2(start_here_x, controls_y + 3.0, 116.0, 28.0))
	_add_hit("editor_start_clear", Rect2(start_here_x + 122.0, controls_y + 3.0, 60.0, 28.0))
	_add_hit("editor_trim_timeline", (layout.trim_bar as Rect2).grow(5.0))
	var obstacle_y: float = layout.obstacle_y
	_add_hit("editor_add", Rect2(margin + 6.0, obstacle_y, 138.0, 34.0))
	_add_hit("editor_remove", Rect2(margin + 150.0, obstacle_y, 158.0, 34.0))
	_add_hit("editor_side", Rect2(margin + 314.0, obstacle_y, 88.0, 34.0))
	_add_hit("editor_shape", Rect2(margin + 408.0, obstacle_y, 132.0, 34.0))
	var params_x := right - 224.0
	_add_hit("editor_obs_width_minus", Rect2(params_x, obstacle_y, 24.0, 34.0))
	_add_hit("editor_obs_width_plus", Rect2(params_x + 84.0, obstacle_y, 24.0, 34.0))
	_add_hit("editor_obs_depth_minus", Rect2(params_x + 116.0, obstacle_y, 24.0, 34.0))
	_add_hit("editor_obs_depth_plus", Rect2(params_x + 200.0, obstacle_y, 24.0, 34.0))


func _editor_sync_hits(size: Vector2, layout: Dictionary) -> void:
	var margin: float = layout.margin
	var left_width: float = layout.left_width
	var song_y: float = layout.song_y
	var song_h: float = layout.song_h
	var list_rect: Rect2 = layout.list_rect
	var actions_y: float = layout.actions_y
	var lyric_w := (left_width - 24.0) / 2.0
	_add_hit("editor_song_prev", Rect2(margin + 8.0, song_y, 30.0, song_h))
	_add_hit("editor_song_pick", Rect2(margin + 44.0, song_y, left_width - 88.0, song_h))
	_add_hit("editor_song_next", Rect2(margin + left_width - 38.0, song_y, 30.0, song_h))
	_add_hit("editor_line_minus", Rect2(list_rect.end.x - 170.0, list_rect.position.y + 4.0, 48.0, 22.0))
	_add_hit("editor_line_plus", Rect2(list_rect.end.x - 116.0, list_rect.position.y + 4.0, 48.0, 22.0))
	_add_hit("editor_line_clear", Rect2(list_rect.end.x - 62.0, list_rect.position.y + 4.0, 56.0, 22.0))
	var row_h := 26.0
	var list_top := list_rect.position.y + 31.0
	var visible := maxi(1, int((list_rect.size.y - 36.0) / row_h))
	editor_list_visible = visible
	if editor_lyric_line < 0:
		editor_lyric_line = 0
	if editor_lyric_line >= editor_lyrics.size():
		editor_lyric_line = maxi(0, editor_lyrics.size() - 1)
	if not editor_list_manual_scroll:
		if editor_lyric_line < editor_list_scroll:
			editor_list_scroll = editor_lyric_line
		elif editor_lyric_line >= editor_list_scroll + visible:
			editor_list_scroll = editor_lyric_line - visible + 1
	editor_list_scroll = clampi(editor_list_scroll, 0, maxi(0, editor_lyrics.size() - visible))
	for row_index in range(editor_list_scroll, mini(editor_lyrics.size(), editor_list_scroll + visible)):
		var row := Rect2(list_rect.position.x + 5.0, list_top + float(row_index - editor_list_scroll) * row_h, list_rect.size.x - 10.0, row_h - 2.0)
		_add_hit("editor_line_%d" % row_index, row)
	_add_hit("editor_add_lyric", Rect2(margin + 8.0, actions_y, lyric_w, 32.0))
	_add_hit("editor_save_lyrics", Rect2(margin + 16.0 + lyric_w, actions_y, lyric_w, 32.0))
	var timeline: Rect2 = layout.timeline
	for obstacle_index in range(editor_obstacles.size()):
		var obstacle: Dictionary = editor_obstacles[obstacle_index]
		var fraction := clampf(float(obstacle.time) / maxf(duration, 1.0), 0.0, 1.0)
		var marker_x := timeline.position.x + timeline.size.x * fraction
		_add_hit("editor_obstacle_marker_%d" % obstacle_index, Rect2(marker_x - 7.0, timeline.position.y - 5.0, 14.0, timeline.size.y + 10.0))
	_add_hit("editor_timeline", timeline.grow(8.0))


func _draw_editor_static(size: Vector2, layout: Dictionary) -> void:
	_header(size)
	var margin: float = layout.margin
	var right: float = layout.right
	var left_width: float = layout.left_width
	var main_top: float = layout.main_top
	var main_bottom: float = layout.main_bottom
	var main_height: float = layout.main_height
	var song_y: float = layout.song_y
	var song_h: float = layout.song_h
	var field_header: Rect2 = layout.field_header
	var field: Rect2 = layout.field
	var timeline: Rect2 = layout.timeline
	var controls_y: float = layout.controls_y
	var obstacle_y: float = layout.obstacle_y
	var trim_y: float = layout.trim_y
	var list_rect: Rect2 = layout.list_rect
	var actions_y: float = layout.actions_y
	var trim_bar: Rect2 = layout.trim_bar
	if not tracks.is_empty():
		_center_text(_ellipsize(str(tracks[selected_song].title), 60), Vector2(size.x * 0.5, 83.0), 12, MUTED)
	_center_text("РЕДАКТОР КАРТЫ", Vector2(size.x * 0.5, 105.0), 20, PAPER)
	var left_panel := Rect2(margin, main_top, left_width, main_height)
	_panel(left_panel, Color("101119"))
	_button("editor_song_prev", Rect2(margin + 8.0, song_y, 30.0, song_h), "‹")
	var song_name := str(tracks[selected_song].title) if not tracks.is_empty() else "Нет песен"
	_button("editor_song_pick", Rect2(margin + 44.0, song_y, left_width - 88.0, song_h), "♪ " + _ellipsize(song_name, 46))
	_button("editor_song_next", Rect2(margin + left_width - 38.0, song_y, 30.0, song_h), "›")
	_canvas.draw_string(font, Vector2(margin + 12.0, main_top + 70.0), "ТЕКСТ ПЕСНИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	_canvas.draw_string(font, Vector2(margin + 12.0, main_top + 88.0), "Вставь текст и отмечай строки под музыку", HORIZONTAL_ALIGNMENT_LEFT, left_width - 24.0, 10, MUTED)
	_panel(list_rect, Color("0e0f16"))
	var timed_count := 0
	for line in editor_lyrics:
		if float(line.time) >= 0.0:
			timed_count += 1
	_canvas.draw_string(font, list_rect.position + Vector2(10.0, 20.0), "%d / %d СТРОК" % [timed_count, editor_lyrics.size()], HORIZONTAL_ALIGNMENT_LEFT, 110.0, 10, MUTED)
	_button("editor_line_minus", Rect2(list_rect.end.x - 170.0, list_rect.position.y + 4.0, 48.0, 22.0), "−0.1")
	_button("editor_line_plus", Rect2(list_rect.end.x - 116.0, list_rect.position.y + 4.0, 48.0, 22.0), "+0.1")
	_button("editor_line_clear", Rect2(list_rect.end.x - 62.0, list_rect.position.y + 4.0, 56.0, 22.0), "СБРОС")
	var row_h := 26.0
	var list_top := list_rect.position.y + 31.0
	var visible := maxi(1, int((list_rect.size.y - 36.0) / row_h))
	if editor_lyrics.is_empty():
		_center_text("Вставь текст песни выше", Vector2(list_rect.get_center().x, list_top + 24.0), 11, MUTED)
	else:
		var mouse := get_local_mouse_position()
		for row_index in range(editor_list_scroll, mini(editor_lyrics.size(), editor_list_scroll + visible)):
			var line: Dictionary = editor_lyrics[row_index]
			var row := Rect2(list_rect.position.x + 5.0, list_top + float(row_index - editor_list_scroll) * row_h, list_rect.size.x - 10.0, row_h - 2.0)
			var selected := row_index == editor_lyric_line
			if selected:
				_canvas.draw_rect(row, Color("24291e"), true)
				_canvas.draw_rect(row, Color("778e43"), false, 1.0)
			elif row.has_point(mouse):
				_canvas.draw_rect(row, Color(1, 1, 1, 0.05), true)
			var stamp := _clock_ms(float(line.time)) if float(line.time) >= 0.0 else "без времени"
			_canvas.draw_string(font, row.position + Vector2(7.0, 16.0), stamp, HORIZONTAL_ALIGNMENT_LEFT, 82.0, 10, GOLD if float(line.time) >= 0.0 else MUTED)
			_canvas.draw_string(font, row.position + Vector2(91.0, 16.0), _ellipsize(str(line.text), 48), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 98.0, 11, PAPER if selected else Color("d7d5cf"))
	var lyric_w := (left_width - 24.0) / 2.0
	_button("editor_add_lyric", Rect2(margin + 8.0, actions_y, lyric_w, 32.0), "ОТМЕТИТЬ", true)
	_button("editor_save_lyrics", Rect2(margin + 16.0 + lyric_w, actions_y, lyric_w, 32.0), "СОХРАНИТЬ ТЕКСТ")
	_canvas.draw_rect(field_header, Color("0e0f16"), true, -1.0, 7.0)
	_canvas.draw_rect(field_header, BORDER, false, 1.0, 7.0)
	var toolbar_right := field_header.end.x - 6.0
	var toolbar_y := field_header.position.y - 2.0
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
	_canvas.draw_string(font, Vector2(field_header.position.x + 10.0, field_header.position.y + 18.0), obstacle_count, HORIZONTAL_ALIGNMENT_LEFT, maxf(70.0, toolbar_right - field_header.position.x - 18.0), 10, GOLD if not editor_obstacles.is_empty() else MUTED)
	var selected_obstacle := editor_selected_obstacle >= 0 and editor_selected_obstacle < editor_obstacles.size()
	_canvas.draw_rect(timeline, Color("30313b"), true, -1.0, 7.0)
	for obstacle_index in range(editor_obstacles.size()):
		var obstacle: Dictionary = editor_obstacles[obstacle_index]
		var fraction := clampf(float(obstacle.time) / maxf(duration, 1.0), 0.0, 1.0)
		var marker_x := timeline.position.x + timeline.size.x * fraction
		var obstacle_selected := obstacle_index == editor_selected_obstacle
		_canvas.draw_rect(Rect2(marker_x - 2.0, timeline.position.y - 3.0, 4.0, timeline.size.y + 6.0), CORAL if obstacle_selected else GOLD, true)
	for line in editor_lyrics:
		if float(line.time) < 0.0:
			continue
		var lyric_x := timeline.position.x + timeline.size.x * clampf(float(line.time) / maxf(duration, 1.0), 0.0, 1.0)
		_canvas.draw_circle(Vector2(lyric_x, timeline.get_center().y), 4.0, CORAL)
	var start_x := timeline.position.x + timeline.size.x * clampf(map_start_time / maxf(duration, 1.0), 0.0, 1.0)
	_canvas.draw_line(Vector2(start_x, timeline.position.y - 7.0), Vector2(start_x, timeline.end.y + 7.0), Color("6fd36f"), 3.0)
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(start_x, timeline.position.y - 7.0), Vector2(start_x + 12.0, timeline.position.y - 3.0), Vector2(start_x, timeline.position.y + 1.0)]), Color("6fd36f"))
	_center_text("ОТРЕЗОК %s — %s" % [_clock_ms(editor_trim_start), _clock_ms(editor_trim_end)], Vector2(size.x * 0.5, timeline.position.y - 16.0), 12, GOLD)
	_update_editor_time_label()
	_button("editor_back", Rect2(margin, controls_y, 76.0, 34.0), "НАЗАД")
	_button("editor_seek_back", Rect2(margin + 82.0, controls_y, 58.0, 34.0), "−5 СЕК")
	_button("editor_play", Rect2(margin + 146.0, controls_y, 100.0, 34.0), "СТОП" if editor_playing else "СЛУШАТЬ", true)
	_button("editor_seek_forward", Rect2(margin + 252.0, controls_y, 58.0, 34.0), "+5 СЕК")
	var start_clock := _clock_ms(map_start_time)
	var start_w := _text_width(start_clock, 12)
	var start_group_w := 26.0 + 6.0 + start_w + 6.0 + 26.0 + 6.0 + 116.0 + 6.0 + 60.0
	var start_group_x := maxf(margin + 316.0, right - start_group_w)
	_canvas.draw_string(font, Vector2(start_group_x, controls_y - 4.0), "СТАРТ ЗАЕЗДА", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
	_button("editor_start_minus", Rect2(start_group_x, controls_y + 3.0, 26.0, 28.0), "−1")
	_center_text(start_clock, Vector2(start_group_x + 32.0 + start_w * 0.5, controls_y + 17.0), 12, GOLD)
	_button("editor_start_plus", Rect2(start_group_x + 38.0 + start_w, controls_y + 3.0, 26.0, 28.0), "+1")
	var start_here_x := start_group_x + 70.0 + start_w
	_button("editor_start_here", Rect2(start_here_x, controls_y + 3.0, 116.0, 28.0), "С ТЕКУЩЕГО")
	_button("editor_start_clear", Rect2(start_here_x + 122.0, controls_y + 3.0, 60.0, 28.0), "С НУЛЯ")
	var trim_label := "ОБРЕЗКА ПЕСНИ · ПЛЮС · %s — %s" % [_clock_ms(editor_trim_start), _clock_ms(editor_trim_end)]
	_canvas.draw_string(font, Vector2(margin + 6.0, trim_y + 14.0), trim_label, HORIZONTAL_ALIGNMENT_LEFT, 500.0, 9, MUTED)
	_canvas.draw_rect(trim_bar, Color("30313b"), true, -1.0, 6.0)
	var trim_start_x := trim_bar.position.x + trim_bar.size.x * clampf(editor_trim_start / maxf(duration, 1.0), 0.0, 1.0)
	var trim_end_x := trim_bar.position.x + trim_bar.size.x * clampf(editor_trim_end / maxf(duration, 1.0), 0.0, 1.0)
	_canvas.draw_rect(Rect2(trim_start_x, trim_bar.position.y, maxf(2.0, trim_end_x - trim_start_x), trim_bar.size.y), Color("8b7130"), true)
	_canvas.draw_line(Vector2(trim_start_x, trim_bar.position.y - 4.0), Vector2(trim_start_x, trim_bar.end.y + 4.0), GOLD, 3.0)
	_canvas.draw_line(Vector2(trim_end_x, trim_bar.position.y - 4.0), Vector2(trim_end_x, trim_bar.end.y + 4.0), GOLD, 3.0)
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
	_canvas.draw_rect(obstacle_bar, Color("0e0f16"), true, -1.0, 9.0)
	_canvas.draw_rect(obstacle_bar, BORDER, false, 1.0, 9.0)
	_button("editor_add", Rect2(margin + 6.0, obstacle_y, 138.0, 34.0), "ДОБАВИТЬ ВЫСТУП", true)
	_button("editor_remove", Rect2(margin + 150.0, obstacle_y, 158.0, 34.0), "УДАЛИТЬ ВЫБРАННЫЙ" if selected_obstacle else "УДАЛИТЬ ПОСЛЕДНИЙ")
	_button("editor_side", Rect2(margin + 314.0, obstacle_y, 88.0, 34.0), "СВЕРХУ" if shown_side == "top" else "СНИЗУ")
	_button("editor_shape", Rect2(margin + 408.0, obstacle_y, 132.0, 34.0), _shape_label(shown_shape))
	var params_x := right - 224.0
	_canvas.draw_line(Vector2(params_x - 10.0, obstacle_y + 5.0), Vector2(params_x - 10.0, obstacle_y + 30.0), BORDER, 1.0)
	_button("editor_obs_width_minus", Rect2(params_x, obstacle_y, 24.0, 34.0), "−")
	_center_text("%.1f с" % shown_width, Vector2(params_x + 54.0, obstacle_y + 17.0), 11, GOLD)
	_button("editor_obs_width_plus", Rect2(params_x + 84.0, obstacle_y, 24.0, 34.0), "+")
	_button("editor_obs_depth_minus", Rect2(params_x + 116.0, obstacle_y, 24.0, 34.0), "−")
	_center_text("%d%%" % roundi(shown_depth * 100.0), Vector2(params_x + 170.0, obstacle_y + 17.0), 11, GOLD)
	_button("editor_obs_depth_plus", Rect2(params_x + 200.0, obstacle_y, 24.0, 34.0), "+")


func _draw_editor_overlay(size: Vector2) -> void:
	if not editor_import_picker:
		_update_editor_lyric_readout()
		editor_lyric_preview_label.visible = true
	else:
		editor_lyric_preview_label.visible = false
	if editor_song_picker:
		_draw_editor_song_picker(size)
	elif editor_import_picker:
		_draw_editor_import_picker(size)


func _draw_map_editor(size: Vector2) -> void:
	# Совместимость: полная отрисовка редактора одним проходом (используется только тестами).
	_canvas = self
	_draw_editor_chrome(size)
	_draw_editor_static(size, _editor_layout(size))
	draw_editor_layer_corridor(self)


func _update_editor_lyric_readout() -> void:
	if editor_lyric_preview_label == null:
		return
	var preview_line := _lyric_now()
	if preview_line.is_empty() and not editor_lyrics.is_empty() and editor_lyric_line >= 0 and editor_lyric_line < editor_lyrics.size():
		var selected_line: Dictionary = editor_lyrics[editor_lyric_line]
		var selected_stamp := _clock_ms(float(selected_line.time)) if float(selected_line.time) >= 0.0 else "без времени"
		preview_line = "ВЫБРАНО [%s] %s" % [selected_stamp, str(selected_line.text)]
	if preview_line.is_empty():
		preview_line = "Добавь текст песни в левую панель"
	var readout_key := "%s|%d|%d" % [preview_line, editor_lyrics.size(), int(get_viewport_rect().size.x)]
	if readout_key == _editor_lyric_readout_key:
		return
	_editor_lyric_readout_key = readout_key
	var preview_font_size := 19
	var preview_max_width := get_viewport_rect().size.x - EDITOR_MARGIN * 2.0
	while preview_font_size > 12 and _text_width(preview_line, preview_font_size) > preview_max_width:
		preview_font_size -= 1
	var preview_text := preview_line
	if preview_font_size <= 12:
		var char_w := _text_width("М", preview_font_size) + 0.5
		preview_text = _ellipsize(preview_line, maxi(10, int(preview_max_width / char_w)))
	var preview_color := GOLD if not editor_lyrics.is_empty() else MUTED
	if editor_lyric_preview_label.text != preview_text:
		editor_lyric_preview_label.text = preview_text
	if editor_lyric_preview_label.get_theme_color("font_color") != preview_color:
		editor_lyric_preview_label.add_theme_color_override("font_color", preview_color)
	if editor_lyric_preview_label.get_theme_font_size("font_size") != preview_font_size:
		editor_lyric_preview_label.add_theme_font_size_override("font_size", preview_font_size)


func _draw_editor_import_picker(size: Vector2) -> void:
	editor_import_hover_index = -1
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.72), true)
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
		_canvas.draw_rect(row, Color("24291e") if row.has_point(get_local_mouse_position()) else Color("20212b"), true)
		_canvas.draw_rect(row, Color("778e43") if row.has_point(get_local_mouse_position()) else BORDER, false, 1.0)
		var song_label := source_song + (" · КАРТА ЭТОЙ ПЕСНИ" if same_song else "")
		_canvas.draw_string(font, row.position + Vector2(12, 18), _ellipsize(song_label, 58), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24, 12, PAPER)
		var mismatch := absf(float(document.get("duration", 0.0)) - duration) > 0.5
		var subtitle := "%d выступов · %s" % [count, path.get_file()]
		if mismatch:
			subtitle += " · другая длительность"
		_canvas.draw_string(font, row.position + Vector2(12, 35), subtitle, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24, 10, CORAL if mismatch else MUTED)
		_add_hit("editor_import_map_%d" % i, row)
	if editor_import_paths.size() > visible:
		_button("editor_import_scroll_up", Rect2(panel.end.x - 44.0, panel.position.y + 52.0, 30.0, 30.0), "↑")
		_button("editor_import_scroll_down", Rect2(panel.end.x - 44.0, panel.end.y - 40.0, 30.0, 30.0), "↓")


func _draw_editor_song_picker(size: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.82), true)
	var panel_width := minf(1120.0, size.x - 48.0)
	var panel_height := minf(780.0, size.y - 48.0)
	var panel := Rect2((size.x - panel_width) * 0.5, (size.y - panel_height) * 0.5, panel_width, panel_height)
	_panel(panel, Color("15161e"))
	_center_text("ВЫБОР ПЕСНИ ДЛЯ КАРТЫ", Vector2(panel.get_center().x, panel.position.y + 26.0), 14, GOLD)
	_button("editor_song_picker_close", Rect2(panel.end.x - 120.0, panel.position.y + 10.0, 100.0, 32.0), "ЗАКРЫТЬ")
	var content_top := panel.position.y + 52.0
	var row_h := 52.0
	var list_left := panel.position.x + 14.0
	var list_width := minf(470.0, panel.size.x * 0.48)
	var preview_rect := Rect2(list_left + list_width + 16.0, content_top, panel.end.x - (list_left + list_width + 30.0), panel.end.y - content_top - 14.0)
	_panel(preview_rect, Color("0e0f16"))
	var visible := maxi(1, int((panel.size.y - 82.0) / row_h))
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
	editor_song_hover_index = selected_song
	var mouse := get_local_mouse_position()
	for row_index in range(editor_song_scroll, mini(song_indices.size(), editor_song_scroll + visible)):
		var hover_row := Rect2(list_left, content_top + float(row_index - editor_song_scroll) * row_h, list_width, row_h - 6.0)
		if hover_row.has_point(mouse):
			editor_song_hover_index = song_indices[row_index]
			break
	var preview_song_index := editor_song_hover_index if editor_song_hover_index in song_indices else selected_song
	if preview_song_index >= 0 and preview_song_index < tracks.size():
		var preview_map := _map_document_for_song(str(tracks[preview_song_index].id))
		var map_count := (preview_map.get("obstacles", []) as Array).size()
		_center_text("КАРТА · СЕРЕДИНА ТРЕКА", Vector2(preview_rect.get_center().x, preview_rect.position.y + 22.0), 11, GOLD)
		var map_rect := Rect2(preview_rect.position.x + 12.0, preview_rect.position.y + 38.0, preview_rect.size.x - 24.0, maxf(60.0, preview_rect.size.y - 82.0))
		if not _draw_saved_map_preview(map_rect, preview_song_index):
			_draw_preview_corridor(map_rect)
		_center_text("%s · %d ВЫСТУПОВ" % [_ellipsize(_map_group_key(str(tracks[preview_song_index].title)), 26), map_count], Vector2(preview_rect.get_center().x, preview_rect.end.y - 22.0), 11, PAPER)
	for row_index in range(editor_song_scroll, mini(song_indices.size(), editor_song_scroll + visible)):
		var i := song_indices[row_index]
		var row := Rect2(list_left, content_top + float(row_index - editor_song_scroll) * row_h, list_width, row_h - 6.0)
		var selected := i == selected_song
		var hovered := row.has_point(get_local_mouse_position())
		if hovered:
			editor_song_hover_index = i
		_canvas.draw_rect(row, Color("24291e") if selected else (PANEL_HOVER if hovered else Color("20212b")), true)
		_canvas.draw_rect(row, Color("778e43") if selected else (VIOLET if hovered else BORDER), false, 1.0)
		_canvas.draw_circle(row.position + Vector2(24, row.size.y * 0.5), 14.0, [GOLD, Color("a182ff"), CORAL][i % 3])
		_center_text("♫", row.position + Vector2(24, row.size.y * 0.5), 13, BACKGROUND)
		_canvas.draw_string(font, row.position + Vector2(48, 20), _ellipsize(str(tracks[i].title), 36), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 130, 13, PAPER)
		_canvas.draw_string(font, row.position + Vector2(48, 38), "%s  ·  %s" % [_clock(float(tracks[i].duration)), "LRC" if str(tracks[i].lyrics).get_extension().to_lower() == "lrc" else ("TXT" if not str(tracks[i].lyrics).is_empty() else "НЕТ ТЕКСТА")], HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 58, 10, MUTED)
		if selected:
			_center_text("ВЫБРАНА", Vector2(row.end.x - 54.0, row.get_center().y), 9, GOLD)
		_add_hit("editor_pick_song_%d" % i, row)
	if song_indices.size() > visible:
		_button("editor_song_scroll_up", Rect2(list_left + list_width - 34.0, content_top + 2.0, 28.0, 28.0), "↑")
		_button("editor_song_scroll_down", Rect2(list_left + list_width - 34.0, panel.end.y - 42.0, 28.0, 28.0), "↓")


func _draw_settings(size: Vector2) -> void:
	_header(size)
	_canvas.draw_string(font, Vector2(34, 111), "НАСТРОЙКИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	_canvas.draw_string(font, Vector2(31, 167), "Подстрой игру под себя", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, PAPER)
	var panel := Rect2(34, 190, minf(880.0, size.x - 68), size.y - 212)
	_draw_settings_panel(panel)
	var back_rect := Rect2(panel.position.x + 24.0, panel.end.y - 54.0, 150.0, 36.0)
	_button("settings_back", back_rect, "НАЗАД", true)
	_canvas.draw_string(font, Vector2(panel.position.x + 195.0, back_rect.position.y + 23.0), "Голос анализируется локально и не записывается.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)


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
	_canvas.draw_string(font, Vector2(meter_rect.position.x, mic_y - 6.0), "МИКРОФОН: %s" % mic_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD if mic_live else MUTED)
	_canvas.draw_rect(meter_rect, Color("30313b"), true)
	var mic_amount := clampf(maxf(mic_level, mic_raw_level) / 0.09, 0.0, 1.0)
	if mic_amount > 0.0 and mic_live:
		_canvas.draw_rect(Rect2(meter_rect.position, Vector2(meter_rect.size.x * mic_amount, meter_rect.size.y)), GOLD, true)
	if show_back:
		var back_rect := Rect2(panel.position.x + 24.0, panel.end.y - 54.0, 150.0, 36.0)
		_button("settings_back", back_rect, "НАЗАД", true)


func _setting(id: String, label: String, value: String, row: int, panel: Rect2, top: float, gap: float, left := "", right := "") -> void:
	var y := top + float(row) * gap
	_canvas.draw_string(font, Vector2(panel.position.x + 25.0, y + 23.0), label, HORIZONTAL_ALIGNMENT_LEFT, 350, 16, PAPER)
	_button("setting_%s_value" % id, Rect2(panel.end.x - 268.0, y, 190.0, 36.0), value)
	if not left.is_empty():
		_button("setting_%s_left" % id, Rect2(panel.end.x - 322.0, y, 38.0, 36.0), left)
	if not right.is_empty():
		_button("setting_%s_right" % id, Rect2(panel.end.x - 64.0, y, 38.0, 36.0), right)


func _draw_game(size: Vector2) -> void:
	_header(size)
	var status := "%s / %s" % [_clock(elapsed), _clock(duration)]
	var name := str(tracks[selected_song].title) if not tracks.is_empty() else "Трасса"
	if pause_from_editor:
		name = _map_group_key(str(tracks[selected_song].id)) + (" · ПЛЮС" if playback_version == "plus" else " · МИНУС")
	name = _ellipsize(name, maxi(12, int(size.x * 0.45 / 9.0)))
	_canvas.draw_string(font, Vector2(36, 105), "СЕЙЧАС В ЭФИРЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CYAN)
	_canvas.draw_string(font, Vector2(170, 106), name, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.42, 15, PAPER)
	var score_label := "%d  ·  УЧАСТКОВ ПРОЙДЕНО" % score
	var score_width := _text_width(score_label, 10)
	_canvas.draw_string(font, Vector2(size.x - score_width - 194.0, 104), score_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD)
	_canvas.draw_string(font, Vector2(size.x - 166.0, 105), status, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 12, MUTED)
	var field := Rect2(10, 123, size.x - 20, size.y - 274)
	_panel(field, Color("0c0f1d"))
	_draw_corridor(field.grow(-1), false)
	_draw_voice_meter(field)
	var progress := clampf(elapsed / maxf(duration, 1.0), 0.0, 1.0)
	var progress_rect := Rect2(24, size.y - 131, size.x - 48, 5)
	_canvas.draw_rect(progress_rect.grow(3.0), Color("111321"), true, -1.0, 5.0)
	_canvas.draw_rect(progress_rect, Color("30354d"), true, -1.0, 3.0)
	var filled := progress_rect.size.x * progress
	if filled > 0.0:
		_canvas.draw_rect(Rect2(progress_rect.position, Vector2(filled, progress_rect.size.y)), GOLD, true, -1.0, 3.0)
	# Бегунок и данные для клика по полосе: во время игры по ней можно перемотаться.
	var knob_x := progress_rect.position.x + filled
	_canvas.draw_circle(Vector2(knob_x, progress_rect.get_center().y), 9.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.16))
	_canvas.draw_circle(Vector2(knob_x, progress_rect.get_center().y), 5.0, PAPER)
	_canvas.draw_circle(Vector2(knob_x, progress_rect.get_center().y), 2.5, GOLD)
	_add_hit("game_progress", progress_rect.grow(8.0))
	var lyric_box := Rect2(size.x * 0.1, size.y - 108.0, size.x * 0.8, 56.0)
	_canvas.draw_rect(lyric_box.grow(4.0), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.08), true, -1.0, 14.0)
	_canvas.draw_rect(lyric_box, Color("111525"), true, -1.0, 12.0)
	_canvas.draw_rect(lyric_box, Color("343a58"), false, 1.0, 12.0)
	var current_lyric := _lyric_now()
	if current_lyric.is_empty():
		current_lyric = "♪" if not lyrics.is_empty() else "Добавь строки в редакторе карты или файл .lrc"
	var next_lyric := _lyric_next()
	var lyric_font_size := 27
	var max_lyric_width := lyric_box.size.x - 32.0
	while lyric_font_size > 12 and _text_width(current_lyric, lyric_font_size) > max_lyric_width:
		lyric_font_size -= 1
	if lyric_font_size <= 12:
		var max_chars := maxi(10, int(max_lyric_width / (_text_width("М", lyric_font_size) + 0.5)))
		current_lyric = _ellipsize(current_lyric, max_chars)
	_center_text(current_lyric, lyric_box.get_center(), lyric_font_size, GOLD if not lyrics.is_empty() else MUTED)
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
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.78), true)
	if pause_settings:
		var settings_panel := Rect2(size.x * 0.5 - 430.0, 90.0, 860.0, size.y - 180.0)
		_draw_settings_panel(settings_panel, false)
		_button("pause_settings_back", Rect2(settings_panel.position.x + 24.0, settings_panel.end.y - 54.0, 150.0, 36.0), "НАЗАД", true)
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
	var rects: Array[Rect2] = []
	_build_finish_rects(rect, ball_x, screen_speed, elapsed, rects, mode == "map_editor")
	_draw_finish_cached(rect, rects)


func _draw_corridor(rect: Rect2, preview: bool) -> void:
	if preview and mode != "map_editor":
		_draw_preview_corridor(rect)
		return
	if preview and mode == "map_editor":
		# Полная отрисовка редактора одним проходом (для тестов/совместимости).
		_draw_editor_field_track(rect)
		return
	# Игровой заезд: трасса пересчитывается в кэш и рисуется из готовых
	# геометрии и прямоугольников — без 2000+ draw_rect каждый кадр.
	var field := rect
	var ball_x := field.position.x + field.size.x * 0.5
	var screen_speed := field.size.x / MAP_SCREEN_SECONDS
	var sig := "%.2f|%.2f|%.2f|%.2f|%.6f|%d|%d" % [field.position.x, field.position.y, field.size.x, field.size.y, elapsed, corridor.size(), obstacles.size()]
	if sig != _corridor_cache_sig:
		_corridor_cache_sig = sig
		_corridor_cache_rect = field
		_corridor_cache_elapsed = elapsed
		_corridor_cache_ball_x = ball_x
		_build_track_cache(field, ball_x, screen_speed, elapsed, false, _corridor_cache_top, _corridor_cache_bottom, _corridor_cache_track, _corridor_cache_top_smooth, _corridor_cache_bottom_smooth, _corridor_cache_wall_rects_top, _corridor_cache_wall_rects_bottom, _corridor_cache_finish_rects, false)
	_draw_stage_backdrop(field)
	_track_fill_top = _corridor_cache_top_smooth
	_track_fill_bottom = _corridor_cache_bottom_smooth
	_draw_track_cached(field, _corridor_cache_track, _corridor_cache_top_smooth, _corridor_cache_bottom_smooth, _corridor_cache_wall_rects_top, _corridor_cache_wall_rects_bottom)
	_draw_finish_cached(field, _corridor_cache_finish_rects)
	# Шарик.
	var ball_radius := clampf(field.size.y * 0.043, 20.0, 32.0)
	var ball_center_y := clampf(field.position.y + ball_y * field.size.y, field.position.y + ball_radius, field.end.y - ball_radius)
	_draw_ball(Vector2(ball_x, ball_center_y), ball_radius)


func _build_track_cache(field: Rect2, ball_x: float, screen_speed: float, time_now: float, editor_mode: bool, out_top: PackedVector2Array, out_bottom: PackedVector2Array, out_track: PackedVector2Array, out_top_smooth: PackedVector2Array, out_bottom_smooth: PackedVector2Array, out_wall_top: Array[PackedVector2Array], out_wall_bottom: Array[PackedVector2Array], out_finish: Array[Rect2], is_editor: bool) -> void:
	# Считает геометрию трассы один раз: края, сглаженные линии, контуры выступов и финиша.
	out_top.clear()
	out_bottom.clear()
	out_track.clear()
	out_top_smooth.clear()
	out_bottom_smooth.clear()
	out_wall_top.clear()
	out_wall_bottom.clear()
	out_finish.clear()
	var samples := maxi(96, int(ceil(field.size.x / 8.0)))
	var sample_times: Array[float] = []
	for i in range(samples + 1):
		var x := field.position.x + field.size.x * float(i) / float(samples)
		sample_times.append(time_now + (x - ball_x) / screen_speed)
	var source_obstacles: Array[Dictionary] = editor_obstacles if is_editor else obstacles
	for obstacle in source_obstacles:
		_add_obstacle_corner_times(sample_times, obstacle)
	var visible_start := time_now + (field.position.x - ball_x) / screen_speed
	var visible_end := time_now + (field.end.x - ball_x) / screen_speed
	_add_obstacle_intersection_times(sample_times, source_obstacles, visible_start, visible_end)
	sample_times.sort()
	var previous_time := NAN
	for t in sample_times:
		if not is_nan(previous_time) and absf(t - previous_time) < 0.0000001:
			continue
		previous_time = t
		var x := ball_x + (t - time_now) * screen_speed
		if x < field.position.x - 0.01 or x > field.end.x + 0.01:
			continue
		if _is_rectangle_boundary(t, source_obstacles):
			var bounds_before := _editor_bounds(t, -1) if is_editor else _obstacle_bounds_exact(t, obstacles, -1)
			var bounds_after := _editor_bounds(t, 1) if is_editor else _obstacle_bounds_exact(t, obstacles, 1)
			out_top.append(Vector2(x, field.position.y + bounds_before.x * field.size.y))
			out_bottom.append(Vector2(x, field.position.y + bounds_before.y * field.size.y))
			out_top.append(Vector2(x, field.position.y + bounds_after.x * field.size.y))
			out_bottom.append(Vector2(x, field.position.y + bounds_after.y * field.size.y))
		else:
			var bounds := _editor_bounds(t) if is_editor else _corridor_bounds_exact(t)
			out_top.append(Vector2(x, field.position.y + bounds.x * field.size.y))
			out_bottom.append(Vector2(x, field.position.y + bounds.y * field.size.y))
	out_track.resize(out_top.size() + out_bottom.size())
	for i in range(out_top.size()):
		out_track[i] = out_top[i]
	for i in range(out_bottom.size()):
		out_track[out_top.size() + i] = out_bottom[out_bottom.size() - 1 - i]
	out_top_smooth.append_array(out_top)
	out_bottom_smooth.append_array(out_bottom)
	_build_wall_rects(field, out_top_smooth, true, out_wall_top)
	_build_wall_rects(field, out_bottom_smooth, false, out_wall_bottom)
	_build_finish_rects(field, ball_x, screen_speed, time_now, out_finish, is_editor)


func _build_wall_rects(field: Rect2, edge: PackedVector2Array, from_top: bool, out_rects: Array[PackedVector2Array]) -> void:
	# Строим выступ как один непрерывный контур, чтобы не было швов на сглаженных углах.
	var base_y := field.position.y if from_top else field.end.y
	var n := edge.size()
	var i := 0
	while i < n:
		var has_wall := (edge[i].y - base_y > 0.001) if from_top else (base_y - edge[i].y > 0.001)
		if not has_wall:
			i += 1
			continue
		var start := i
		while i < n:
			var depth := (edge[i].y - base_y) if from_top else (base_y - edge[i].y)
			if depth <= 0.001:
				break
			i += 1
		var finish := i - 1
		if finish <= start:
			continue
		var polygon := PackedVector2Array()
		var wall_start_x := edge[start].x
		if start > 0 and is_equal_approx(edge[start - 1].x, edge[start].x):
			# Прямоугольник задаёт ступень двумя вершинами с одинаковым X.
			# Начинаем заливку с нижней вершины, иначе основание соединится
			# наклонным сегментом с верхней вершиной стены.
			wall_start_x = edge[start - 1].x
		polygon.append(Vector2(wall_start_x, base_y))
		for k in range(start, finish + 1):
			polygon.append(edge[k])
		polygon.append(Vector2(edge[finish].x, base_y))
		out_rects.append(polygon)


func _build_finish_rects(field: Rect2, ball_x: float, screen_speed: float, time_now: float, out_rects: Array[Rect2], is_editor: bool) -> void:
	# Финишная линия: прямоугольники считаем один раз на кадр/изменение.
	var finish_time := editor_trim_end if is_editor else playback_end
	var finish_x := ball_x + (finish_time - time_now) * screen_speed
	if finish_x + 22.0 < field.position.x or finish_x - 22.0 > field.end.x:
		return
	var cell := 12.0
	var rows := maxi(1, int(ceil(field.size.y / cell)))
	out_rects.append(Rect2(finish_x - 4.0, field.position.y, 8.0, field.size.y))
	for row in range(rows):
		var left_y := field.position.y + float(row) * cell
		var left_h := minf(cell, field.end.y - left_y)
		out_rects.append(Rect2(finish_x - 22.0, left_y, 18.0, left_h))
		out_rects.append(Rect2(finish_x + 4.0, left_y, 18.0, left_h))
	out_rects.append(Rect2(finish_x - 22.0, field.position.y, 1.0, field.size.y))
	out_rects.append(Rect2(finish_x + 22.0, field.position.y, 1.0, field.size.y))


func _fill_track_ribbon(top_edge: PackedVector2Array, bottom_edge: PackedVector2Array, fill_color: Color) -> void:
	# Заливка «стекла» трассы полосой выпуклых четырёхугольников через triangle_array:
	# без триангуляции вогнутого полигона на каждом кадре (draw_colored_polygon дорогой).
	var n := mini(top_edge.size(), bottom_edge.size())
	if n < 2:
		return
	var points := PackedVector2Array()
	points.resize(n * 2)
	for i in range(n):
		points[i] = top_edge[i]
		points[n + i] = bottom_edge[i]
	var need_indices := _corridor_fill_indices.size() != (n - 1) * 6
	if need_indices:
		_corridor_fill_indices.resize((n - 1) * 6)
		var out := 0
		for i in range(n - 1):
			_corridor_fill_indices[out] = i
			_corridor_fill_indices[out + 1] = i + 1
			_corridor_fill_indices[out + 2] = n + i
			_corridor_fill_indices[out + 3] = i + 1
			_corridor_fill_indices[out + 4] = n + i + 1
			_corridor_fill_indices[out + 5] = n + i
			out += 6
	if _corridor_fill_colors.size() != n * 2:
		_corridor_fill_colors.resize(n * 2)
		_corridor_fill_colors.fill(fill_color)
	RenderingServer.canvas_item_add_triangle_array(_canvas.get_canvas_item(), _corridor_fill_indices, points, _corridor_fill_colors)


func _draw_track_cached(field: Rect2, track: PackedVector2Array, top_smooth: PackedVector2Array, bottom_smooth: PackedVector2Array, wall_top: Array[PackedVector2Array], wall_bottom: Array[PackedVector2Array]) -> void:
	# Заливка стекла и непрерывных полигонов препятствий.
	if _track_fill_top.size() >= 2 and _track_fill_bottom.size() >= 2:
		_fill_track_ribbon(_track_fill_top, _track_fill_bottom, TRACK_INTERIOR_COLOR)
	for wall_polygon in wall_top:
		_fill_wall_ribbon(wall_polygon, field.position.y, TRACK_WALL_COLOR)
	for wall_polygon in wall_bottom:
		_fill_wall_ribbon(wall_polygon, field.end.y, TRACK_WALL_COLOR)
	# Края трассы.
	for smooth_edge in [top_smooth, bottom_smooth]:
		if smooth_edge.size() < 2:
			continue
		_canvas.draw_polyline(smooth_edge, Color(0.015, 0.02, 0.05, 0.96), 16.0, false)
		_canvas.draw_polyline(smooth_edge, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.18), 10.0, false)
		_canvas.draw_polyline(smooth_edge, Color("7550b2"), 6.0, false)
		_canvas.draw_polyline(smooth_edge, GOLD, 3.0, false)
		_canvas.draw_polyline(smooth_edge, Color("fff0bd"), 1.0, false)


func _fill_wall_ribbon(wall_polygon: PackedVector2Array, base_y: float, fill_color: Color) -> void:
	# Не отдаём вогнутую стенку авто-триангуляции: каждая соседняя пара точек
	# строит свой четырёхугольник с общими вершинами, поэтому на стыках нет T-junctions.
	var n := wall_polygon.size() - 2
	if n < 2:
		return
	var points := PackedVector2Array()
	points.resize(n * 2)
	for i in range(n):
		var edge_point := wall_polygon[i + 1]
		points[i] = edge_point
		points[n + i] = Vector2(edge_point.x, base_y)
	var indices := PackedInt32Array()
	indices.resize((n - 1) * 6)
	var out := 0
	for i in range(n - 1):
		indices[out] = i
		indices[out + 1] = i + 1
		indices[out + 2] = n + i
		indices[out + 3] = i + 1
		indices[out + 4] = n + i + 1
		indices[out + 5] = n + i
		out += 6
	var colors := PackedColorArray()
	colors.resize(n * 2)
	colors.fill(fill_color)
	RenderingServer.canvas_item_add_triangle_array(_canvas.get_canvas_item(), indices, points, colors)


func _draw_finish_cached(field: Rect2, rects: Array[Rect2]) -> void:
	if rects.is_empty():
		return
	var finish_x := rects[0].position.x + 4.0
	_canvas.draw_rect(rects[0], Color("f4c84e"), true)
	var row_height := 12.0
	var rows := maxi(1, int(ceil(field.size.y / row_height)))
	for row in range(rows):
		var y := field.position.y + float(row) * row_height
		var height := minf(row_height, field.end.y - y)
		var left_color := Color("f5f3ec") if row % 2 == 0 else Color("1a1b22")
		var right_color := Color("1a1b22") if row % 2 == 0 else Color("f5f3ec")
		_canvas.draw_rect(Rect2(finish_x - 22.0, y, 18.0, height), left_color, true)
		_canvas.draw_rect(Rect2(finish_x + 4.0, y, 18.0, height), right_color, true)
	_canvas.draw_line(Vector2(finish_x - 22.0, field.position.y), Vector2(finish_x - 22.0, field.end.y), Color("f4c84e"), 2.0)
	_canvas.draw_line(Vector2(finish_x + 22.0, field.position.y), Vector2(finish_x + 22.0, field.end.y), Color("f4c84e"), 2.0)


func _draw_stage_backdrop(rect: Rect2) -> void:
	# Фон сцены: прожекторы и звёзды кэшируются по размеру прямоугольника.
	var cache_key := "%.2f|%.2f|%.2f|%.2f" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	if _stage_beams_rect.size != rect.size or _stage_beams_rect.position != rect.position:
		_stage_beams_rect = rect
		_stage_beams.clear()
		for i in range(4):
			var u := float(i) / 3.0
			var x := rect.position.x + rect.size.x * (0.12 + u * 0.76)
			var beam_end := rect.position.y + rect.size.y * (0.42 + 0.14 * sin(u * PI))
			_stage_beams.append(PackedVector2Array([
				Vector2(x - 18.0, rect.position.y),
				Vector2(x + 18.0, rect.position.y),
				Vector2(x + 84.0, beam_end),
				Vector2(x - 84.0, beam_end),
			]))
		_stage_stars.clear()
		for i in range(30):
			var seed := float(i + 1)
			var u := fposmod(sin(seed * 127.1) * 43758.5453, 1.0)
			var v := fposmod(sin(seed * 311.7) * 24634.6345, 1.0)
			var radius := 0.8 + fposmod(seed * 0.73, 1.0) * 1.6
			_stage_stars.append(Vector3(rect.position.x + u * rect.size.x, rect.position.y + v * rect.size.y, radius))
	_canvas.draw_rect(rect, TRACK_WALL_COLOR, true)
	var beam_color := Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.055)
	for beam in _stage_beams:
		_canvas.draw_colored_polygon(beam, beam_color)
	_draw_starfield_cached()
	var center := rect.get_center()
	_canvas.draw_circle(Vector2(center.x, rect.position.y + rect.size.y * 0.5), rect.size.y * 0.34, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.025))


func _draw_starfield(rect: Rect2) -> void:
	# Совместимость: если кэш не совпадает с rect — перестраиваем.
	if _stage_stars_rect.size != rect.size or _stage_stars_rect.position != rect.position:
		_stage_stars_rect = rect
		_stage_stars.clear()
		for i in range(30):
			var seed := float(i + 1)
			var u := fposmod(sin(seed * 127.1) * 43758.5453, 1.0)
			var v := fposmod(sin(seed * 311.7) * 24634.6345, 1.0)
			var radius := 0.8 + fposmod(seed * 0.73, 1.0) * 1.6
			_stage_stars.append(Vector3(rect.position.x + u * rect.size.x, rect.position.y + v * rect.size.y, radius))
	_draw_starfield_cached()


func _draw_starfield_cached() -> void:
	var glow := Color(CYAN.r, CYAN.g, CYAN.b, 0.16)
	var star := Color("d8f7ff", 0.72)
	var star_halo := Color(star.r, star.g, star.b, 0.5)
	for i in range(_stage_stars.size()):
		var s := _stage_stars[i]
		var point := Vector2(s.x, s.y)
		var radius := s.z
		_canvas.draw_circle(point, radius * 3.2, glow)
		_canvas.draw_circle(point, radius, star)
		if i % 7 == 0:
			_canvas.draw_line(point - Vector2(radius * 2.5, 0.0), point + Vector2(radius * 2.5, 0.0), star_halo, 1.0, true)
			_canvas.draw_line(point - Vector2(0.0, radius * 2.5), point + Vector2(0.0, radius * 2.5), star_halo, 1.0, true)


func _smooth_track_edge(points: PackedVector2Array) -> PackedVector2Array:
	# Оставляем исходные вершины без дополнительной разбивки, чтобы углы препятствий были чёткими.
	return points


func _fill_wall(rect: Rect2, depths: PackedVector2Array, from_top: bool) -> void:
	# Заливка стен (используется при полной отрисовке, для тестов/совместимости).
	var rects: Array[Rect2] = []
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
		var base_y := rect.position.y if from_top else rect.end.y
		var profile := PackedVector2Array([Vector2(depths[start].x, base_y)])
		for k in range(start, finish + 1):
			var px := depths[k].x
			var py := base_y + depths[k].y if from_top else base_y - depths[k].y
			profile.append(Vector2(px, py))
		profile.append(Vector2(depths[finish].x, base_y))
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
					rects.append(Rect2(sx0, base_y, sx1 - sx0 + 0.6, top - base_y))
				else:
					rects.append(Rect2(sx0, bottom, sx1 - sx0 + 0.6, base_y - bottom))
	for r in rects:
		_canvas.draw_rect(r, Color("20201f"), true)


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
			_canvas.draw_polyline(segment, Color(0.04, 0.04, 0.04, 0.9), 13.0, true)
			_canvas.draw_polyline(segment, Color("e9bd30"), 6.0, true)
			_canvas.draw_polyline(segment, Color("ffe064"), 2.0, true)


func _editor_bounds(t: float, edge_side := 0) -> Vector2:
	var top := 0.0
	var bottom := 0.0
	for obstacle in editor_obstacles:
		var local: float = t - float(obstacle.time)
		var width: float = float(obstacle.width)
		if local < 0.0 or local > width:
			continue
		if (absf(local) <= 0.0000001 and edge_side < 0) or (absf(local - width) <= 0.0000001 and edge_side > 0):
			if str(obstacle.get("shape", "triangle")) == "rectangle":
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


func _draw_saved_map_preview(rect: Rect2, song_index: int) -> bool:
	if song_index < 0 or song_index >= tracks.size() or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var document := _map_document_for_song(str(tracks[song_index].id))
	var map_obstacles: Array = document.get("obstacles", [])
	if map_obstacles.is_empty():
		return false
	var song_duration := maxf(float(tracks[song_index].duration), 1.0)
	var window_duration := minf(MAP_SCREEN_SECONDS, song_duration)
	var center_time := song_duration * 0.5
	var best_center := center_time
	var best_count := -1
	for obstacle in map_obstacles:
		var candidate_center := float(obstacle.time) + float(obstacle.width) * 0.5
		var window_start := candidate_center - window_duration * 0.5
		var window_end := candidate_center + window_duration * 0.5
		var count := 0
		for candidate in map_obstacles:
			var candidate_start := float(candidate.time)
			var candidate_end := candidate_start + float(candidate.width)
			if candidate_end >= window_start and candidate_start <= window_end:
				count += 1
		if count > best_count or (count == best_count and absf(candidate_center - center_time) < absf(best_center - center_time)):
			best_count = count
			best_center = candidate_center
	var half_window := window_duration * 0.5
	center_time = clampf(best_center, half_window, maxf(half_window, song_duration - half_window))
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var samples := 128
	var sample_times: Array[float] = []
	for i in range(samples + 1):
		var fraction := float(i) / float(samples)
		sample_times.append(center_time + (fraction - 0.5) * window_duration)
	for obstacle in map_obstacles:
		_add_obstacle_corner_times(sample_times, obstacle)
	_add_obstacle_intersection_times(sample_times, map_obstacles, center_time - window_duration * 0.5, center_time + window_duration * 0.5)
	sample_times.sort()
	var previous_time := NAN
	for sample_time in sample_times:
		var x := rect.position.x + ((sample_time - center_time) / window_duration + 0.5) * rect.size.x
		if x < rect.position.x - 0.01 or x > rect.end.x + 0.01:
			continue
		if not is_nan(previous_time) and absf(sample_time - previous_time) < 0.0000001:
			continue
		previous_time = sample_time
		if _is_rectangle_boundary(sample_time, map_obstacles):
			var bounds_before := _obstacle_bounds_exact(sample_time, map_obstacles, -1)
			var bounds_after := _obstacle_bounds_exact(sample_time, map_obstacles, 1)
			top.append(Vector2(x, rect.position.y + bounds_before.x * rect.size.y))
			bottom.append(Vector2(x, rect.end.y - (1.0 - bounds_before.y) * rect.size.y))
			top.append(Vector2(x, rect.position.y + bounds_after.x * rect.size.y))
			bottom.append(Vector2(x, rect.end.y - (1.0 - bounds_after.y) * rect.size.y))
		else:
			var bounds := _obstacle_bounds_exact(sample_time, map_obstacles)
			top.append(Vector2(x, rect.position.y + bounds.x * rect.size.y))
			bottom.append(Vector2(x, rect.end.y - (1.0 - bounds.y) * rect.size.y))
	var wall_top: Array[PackedVector2Array] = []
	var wall_bottom: Array[PackedVector2Array] = []
	var top_smooth := top
	var bottom_smooth := bottom
	_build_wall_rects(rect, top_smooth, true, wall_top)
	_build_wall_rects(rect, bottom_smooth, false, wall_bottom)
	_draw_stage_backdrop(rect)
	_canvas.draw_rect(rect, TRACK_WALL_COLOR, true)
	_track_fill_top = top_smooth
	_track_fill_bottom = bottom_smooth
	_fill_track_ribbon(top_smooth, bottom_smooth, TRACK_INTERIOR_COLOR)
	for wall in wall_top:
		_fill_wall_ribbon(wall, rect.position.y, TRACK_WALL_COLOR)
	for wall in wall_bottom:
		_fill_wall_ribbon(wall, rect.end.y, TRACK_WALL_COLOR)
	for edge in [top_smooth, bottom_smooth]:
		_canvas.draw_polyline(edge, Color(0.015, 0.02, 0.05, 0.96), 18.0, false)
		_canvas.draw_polyline(edge, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.24), 13.0, false)
		_canvas.draw_polyline(edge, Color("7550b2"), 8.0, false)
		_canvas.draw_polyline(edge, Color("fff0bd"), 1.5, false)
	var ball_center := Vector2(rect.position.x + rect.size.x * 0.26, rect.get_center().y)
	_draw_ball(ball_center, clampf(rect.size.y * 0.043, 8.0, 22.0))
	return true


func _draw_preview_corridor(rect: Rect2) -> void:
	# Превью в меню выбора песни: полностью статично — кэшируем на размер.
	var sig := "%.2f|%.2f|%.2f|%.2f" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	if sig != _preview_sig:
		_preview_sig = sig
		_preview_top.clear()
		_preview_bottom.clear()
		_preview_top_smooth.clear()
		_preview_bottom_smooth.clear()
		_preview_wall_rects_top.clear()
		_preview_wall_rects_bottom.clear()
		var samples := 64
		_preview_top.resize(samples + 1)
		_preview_bottom.resize(samples + 1)
		for i in range(samples + 1):
			var u := float(i) / float(samples)
			var x := rect.position.x + rect.size.x * u
			var bounds := _preview_bounds(u * 18.0)
			_preview_top[i] = Vector2(x, rect.position.y + bounds.x * rect.size.y)
			_preview_bottom[i] = Vector2(x, rect.position.y + bounds.y * rect.size.y)
		_preview_top_smooth.append_array(_preview_top)
		_preview_bottom_smooth.append_array(_preview_bottom)
		_build_wall_rects(rect, _preview_top_smooth, true, _preview_wall_rects_top)
		_build_wall_rects(rect, _preview_bottom_smooth, false, _preview_wall_rects_bottom)
	_draw_stage_backdrop(rect)
	var wall_color := TRACK_WALL_COLOR
	_canvas.draw_rect(rect, TRACK_WALL_COLOR, true)
	_fill_track_ribbon(_preview_top_smooth, _preview_bottom_smooth, TRACK_INTERIOR_COLOR)
	for wall_polygon in _preview_wall_rects_top:
		_fill_wall_ribbon(wall_polygon, rect.position.y, wall_color)
	for wall_polygon in _preview_wall_rects_bottom:
		_fill_wall_ribbon(wall_polygon, rect.end.y, wall_color)
	for edge in [_preview_top_smooth, _preview_bottom_smooth]:
		_canvas.draw_polyline(edge, Color(0.015, 0.02, 0.05, 0.96), 18.0, false)
		_canvas.draw_polyline(edge, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.24), 13.0, false)
		_canvas.draw_polyline(edge, Color("7550b2"), 8.0, false)
		_canvas.draw_polyline(edge, Color("fff0bd"), 1.5, false)


func _draw_ball(center: Vector2, radius: float) -> void:
	# Свечение и блики — только визуальные слои; игровой радиус и столкновения не меняются.
	var aura := 0.06 + _voice_strength() * 0.09
	var pulse := 1.0 + sin(ambient_time * 2.4) * 0.025 + _voice_strength() * 0.045
	var visual_radius := radius * pulse
	_canvas.draw_circle(center, visual_radius * 1.9, Color(GOLD.r, GOLD.g, GOLD.b, aura * 0.42), true, -1.0, true)
	_canvas.draw_circle(center, visual_radius * 1.45, Color(CYAN.r, CYAN.g, CYAN.b, aura * 0.52), true, -1.0, true)
	_canvas.draw_circle(center + Vector2(3.0, 5.0), visual_radius + 3.0, Color(0.04, 0.05, 0.13, 0.98), true, -1.0, true)
	_canvas.draw_circle(center, visual_radius, Color("b78019"), true, -1.0, true)
	_canvas.draw_circle(center + Vector2(-visual_radius * 0.06, -visual_radius * 0.08), visual_radius * 0.86, Color("ffd65c"), true, -1.0, true)
	_canvas.draw_circle(center + Vector2(visual_radius * 0.04, visual_radius * 0.18), visual_radius * 0.66, Color(0.98, 0.66, 0.12, 0.22), true, -1.0, true)
	_canvas.draw_circle(center + Vector2(-visual_radius * 0.2, -visual_radius * 0.24), visual_radius * 0.52, Color("ffe998"), true, -1.0, true)
	_canvas.draw_arc(center, visual_radius - 1.5, 0.0, TAU, 64, Color("8f6a14"), 2.0, true)
	_canvas.draw_arc(center, visual_radius - 3.5, -2.7, 1.4, 48, Color("fff7d4"), 3.0, true)
	_canvas.draw_circle(center + Vector2(-visual_radius * 0.34, -visual_radius * 0.38), visual_radius * 0.2, Color("fffbe6"), true, -1.0, true)
	_canvas.draw_circle(center + Vector2(-visual_radius * 0.46, -visual_radius * 0.52), visual_radius * 0.08, Color.WHITE, true, -1.0, true)


func _draw_voice_meter(field: Rect2) -> void:
	var box := Rect2(field.position + Vector2(20, 18), Vector2(286, 62))
	var value := _voice_strength()
	var signal_color := CYAN if mic_live else (CORAL if mic_attempted else GOLD)
	_canvas.draw_rect(box.grow(4.0), Color(signal_color.r, signal_color.g, signal_color.b, 0.06), true, -1.0, 16.0)
	_canvas.draw_rect(box, Color("0b1020"), true, -1.0, 12.0)
	_canvas.draw_rect(box, Color("35415e"), false, 1.0, 12.0)
	_canvas.draw_circle(box.position + Vector2(20, 20), 5.0, signal_color)
	_canvas.draw_string(font, box.position + Vector2(34, 24), "МИКРОФОН" if settings.voice_enabled else "КЛАВИАТУРА", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	var state := "СИГНАЛ ЕСТЬ" if mic_live else ("НЕТ СИГНАЛА" if mic_attempted else "ГОТОВ")
	_canvas.draw_string(font, box.position + Vector2(34, 43), state, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, signal_color)
	var meter := Rect2(box.position + Vector2(157, 21), Vector2(108, 12))
	_canvas.draw_rect(meter, Color("252a3c"), true, -1.0, 6.0)
	if value > 0.0:
		var filled := Rect2(meter.position, Vector2(meter.size.x * value, meter.size.y))
		_canvas.draw_rect(filled.grow(2.0), Color(signal_color.r, signal_color.g, signal_color.b, 0.12), true, -1.0, 7.0)
		_canvas.draw_rect(filled, signal_color, true, -1.0, 5.0)
	for i in range(1, 5):
		var mark_x := meter.position.x + meter.size.x * float(i) / 5.0
		_canvas.draw_line(Vector2(mark_x, meter.position.y + 2.0), Vector2(mark_x, meter.end.y - 2.0), Color("101321"), 1.0)


func _overlay(title: String, kicker: String, subtitle: String) -> void:
	var size := get_viewport_rect().size
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.78))
	_center_text(kicker, Vector2(size.x * 0.5, size.y * 0.5 - 66), 12, GOLD)
	_center_text(title, Vector2(size.x * 0.5, size.y * 0.5), 50, PAPER)
	_center_text(subtitle, Vector2(size.x * 0.5, size.y * 0.5 + 56), 14, MUTED)


func _draw_result(size: Vector2) -> void:
	_header(size)
	var won := mode == "win"
	var center := Vector2(size.x * 0.5, size.y * 0.5)
	var enter := clampf(result_intro_progress, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - enter, 3.0)
	var panel_size := Vector2(minf(720.0, size.x - 64.0), minf(390.0, size.y - 180.0))
	panel_size.y *= lerpf(0.92, 1.0, eased)
	var panel := Rect2(center - panel_size * 0.5, panel_size)
	if result_intro_progress < 1.0:
		panel.position.y += (1.0 - eased) * 24.0
	var accent := GOLD if won else CORAL
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.01, 0.028, 0.16 + (1.0 - eased) * 0.26))
	_draw_glass_card(panel, accent)
	_canvas.draw_circle(Vector2(center.x - panel_size.x * 0.34, center.y - 24.0), 116.0, Color(accent.r, accent.g, accent.b, 0.045 * eased))
	_canvas.draw_circle(Vector2(center.x + panel_size.x * 0.34, center.y + 36.0), 98.0, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.045 * eased))
	var icon_center := Vector2(center.x, panel.position.y + 54.0)
	_canvas.draw_circle(icon_center, 19.0, Color(accent.r, accent.g, accent.b, 0.12))
	_canvas.draw_circle(icon_center, 11.0, Color("14182b"))
	_canvas.draw_arc(icon_center, 13.0, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.9), 2.0, true)
	if won:
		_canvas.draw_line(icon_center + Vector2(-6, 0), icon_center + Vector2(-1, 6), accent, 2.5, true)
		_canvas.draw_line(icon_center + Vector2(-1, 6), icon_center + Vector2(7, -6), accent, 2.5, true)
	else:
		_canvas.draw_line(icon_center + Vector2(-5, -5), icon_center + Vector2(5, 5), accent, 2.5, true)
		_canvas.draw_line(icon_center + Vector2(5, -5), icon_center + Vector2(-5, 5), accent, 2.5, true)
	_center_text("УРОВЕНЬ ПРОЙДЕН" if won else "ЗАЕЗД ОКОНЧЕН", Vector2(center.x, panel.position.y + 92.0), 12, accent)
	_center_text("КРАСИВО!" if won else "ПРЕПЯТСТВИЕ!", Vector2(center.x, panel.position.y + 150.0), 42, PAPER)
	var result_detail := "Ты покорил трассу!" if won else "Пройдено участков: %d" % score
	_center_text(result_detail, Vector2(center.x, panel.position.y + 202.0), 17, MUTED)
	var progress_width := minf(360.0, panel_size.x * 0.60)
	var progress_rect := Rect2(center.x - progress_width * 0.5, panel.position.y + 238.0, progress_width, 5.0)
	_canvas.draw_rect(progress_rect, Color("30354d"), true, -1.0, 3.0)
	var progress_fraction := 1.0 if won else clampf(float(score) / maxf(float(obstacles.size()), 1.0), 0.0, 1.0)
	_canvas.draw_rect(Rect2(progress_rect.position, Vector2(progress_width * progress_fraction, progress_rect.size.y)), accent, true, -1.0, 3.0)
	var buttons_y := panel.end.y - 86.0
	_button("retry", Rect2(center.x - 154.0, buttons_y, 145.0, 48.0), "ЕЩЁ РАЗ", true)
	_button("result_menu", Rect2(center.x + 9.0, buttons_y, 145.0, 48.0), "В РЕДАКТОР" if pause_from_editor else "В МЕНЮ")


func _draw_glass_card(rect: Rect2, accent: Color) -> void:
	_canvas.draw_rect(rect, Color("11172a"))
	_canvas.draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, rect.size.x - 4.0, rect.size.y * 0.48), Color("1a2138"))
	result_glass_stylebox.border_color = Color(accent.r, accent.g, accent.b, 0.60)
	_canvas.draw_style_box(result_glass_stylebox, rect)
	_canvas.draw_line(rect.position + Vector2(20, 2), Vector2(rect.end.x - 20, rect.position.y + 2), Color(0.88, 0.93, 1.0, 0.26), 1.0, true)


func _panel(rect: Rect2, color := PANEL) -> void:
	var style := panel_stylebox if panel_stylebox != null else StyleBoxFlat.new()
	style.bg_color = color
	_canvas.draw_style_box(style, rect)
	if rect.has_point(get_local_mouse_position()):
		_canvas.draw_rect(rect, Color(1, 1, 1, 0.035), true, -1.0, 12.0)


func _button(id: String, rect: Rect2, label: String, accent := false) -> void:
	var hovered := rect.has_point(get_local_mouse_position())
	var pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and hovered
	var fill := GOLD if accent else (button_hover_stylebox.bg_color if hovered else button_stylebox.bg_color)
	var border := Color("fff0bd") if accent else (VIOLET if hovered else button_stylebox.border_color)
	if pressed:
		fill = Color("e9b946") if accent else Color("20243a")
	var style := accent_stylebox if accent else (button_hover_stylebox if hovered or pressed else button_stylebox)
	style.bg_color = fill
	style.border_color = border
	_canvas.draw_style_box(style, rect)
	_center_text(label, rect.get_center(), 13, BACKGROUND if accent else PAPER)
	_add_hit(id, rect)


func _add_hit(id: String, rect: Rect2) -> void:
	if _in_editor_layer == "corridor":
		_editor_layer_hits[id] = rect
		return
	elif _in_editor_layer == "static":
		_editor_static_hits[id] = rect
		return
	elif _in_editor_layer == "overlay":
		_editor_overlay_hits[id] = rect
		return
	hitboxes[id] = rect


func _text_width(value: String, size: int) -> float:
	# Размер строки — дорогой вызов, поэтому кэшируем по (текст, кегль).
	var key := "%d|%s" % [size, value]
	var cached: Variant = _text_width_cache.get(key)
	if cached != null:
		return cached
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if _text_width_cache.size() > 512:
		_text_width_cache.clear()
	_text_width_cache[key] = width
	return width


func _center_text(value: String, center: Vector2, size: int, color: Color) -> void:
	var width := _text_width(value, size)
	_canvas.draw_string(font, Vector2(center.x - width * 0.5, center.y + size * 0.34), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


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
	# Кэш по hash(editor_lyrics) (считается в C++): вызывается каждый кадр из отрисовки.
	var sig := editor_lyrics.hash()
	if sig == _lyric_timed_hash:
		return _lyric_timed_cache
	_lyric_timed_hash = sig
	var timed: Array[Dictionary] = []
	for line in editor_lyrics:
		if float(line.time) >= 0.0:
			timed.append({"time": float(line.time), "text": str(line.text)})
	timed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.time) < float(b.time))
	_lyric_timed_cache = timed
	return timed


var _lyric_timed_hash := -1
var _lyric_now_sig := ""
var _lyric_now_text := ""
var _lyric_next_sig := ""
var _lyric_next_text := ""


func _lyrics_state_sig() -> int:
	# Сигнатура состояния текста: hash(lyrics) + режим + сдвиг.
	return lyrics.hash() ^ (mode.hash() << 1) ^ int(float(settings.lyric_offset) * 1000.0)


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
	editor_list_manual_scroll = false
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
		if not _track_has_version(plus_index, "plus"):
			_show_notice("Не найдена плюсовая версия песни для создания карты")
			return
		selected_song = plus_index
	playback_version = "plus"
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
	_editor_view_time_cache = elapsed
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
		"dome":
			if p < 0.25:
				return p / 0.25 * 0.72
			if p < 0.75:
				return 0.72
			return (1.0 - p) / 0.25 * 0.72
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
		editor_song_hover_index = selected_song
		return
	if id == "editor_song_picker_close":
		editor_song_picker = false
		editor_song_hover_index = -1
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
		editor_song_hover_index = int(id.trim_prefix("editor_pick_song_"))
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
				_editor_view_time_cache = elapsed
			else:
				_start_editor_audio()
		"editor_start_minus", "editor_start_plus":
			_editor_set_start_time(map_start_time + (-1.0 if id == "editor_start_minus" else 1.0))
		"editor_start_here":
			_editor_set_start_time(elapsed)
		"editor_start_clear":
			_editor_set_start_time(0.0)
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
		"editor_test":
			_start_map_test()


func _start_map_test() -> void:
	if tracks.is_empty():
		return
	var play_index := _paired_song_index(selected_song, playback_version)
	if not _track_has_version(play_index, playback_version):
		var fallback_version := "plus" if playback_version == "minus" else "minus"
		var fallback_index := _paired_song_index(selected_song, fallback_version)
		if _track_has_version(fallback_index, fallback_version):
			playback_version = fallback_version
			play_index = fallback_index
		else:
			play_index = selected_song
			playback_version = "minus" if _song_version(str(tracks[selected_song].title)) == "minus" else "plus"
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
	_editor_layer_corridor.visible = false
	_editor_layer_static.visible = false
	_editor_layer_overlay.visible = false
	editor_playhead_line.visible = false
	mode = "game"
	is_paused = false
	_resume_music_clock()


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
		_show_notice("Отметь хотя бы одну строку по очереди под песню")
		return
	lyrics = _built_timed_lyrics()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_SONGS_DIR))
	var basename := str(tracks[selected_song].id).get_basename()
	var path := USER_SONGS_DIR.path_join(_song_pair_key(basename) + ".lrc")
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
		for related_index in range(tracks.size()):
			if _song_pair_key(str(tracks[related_index].title)) == _song_pair_key(str(item.title)):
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
	_map_doc_cache_key = ""
	_map_doc_cache = {}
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


func _track_has_version(index: int, version: String) -> bool:
	if index < 0 or index >= tracks.size():
		return false
	var actual_version := _song_version(str(tracks[index].title))
	return actual_version == version or actual_version.is_empty()


func _song_group_indices() -> Array[int]:
	var result: Array[int] = []
	var seen: Array[String] = []
	for i in range(tracks.size()):
		var key := _song_pair_key(str(tracks[i].title))
		if not seen.has(key):
			seen.append(key)
			result.append(i)
	return result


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
	var cache_key := song_id
	if cache_key == _map_doc_cache_key:
		return _map_doc_cache
	var path := _map_path(song_id)
	if not FileAccess.file_exists(path):
		path = _legacy_map_path(song_id)
	if not FileAccess.file_exists(path):
		_map_doc_cache_key = cache_key
		_map_doc_cache = {}
		return _map_doc_cache
	var document := _parse_map_document(FileAccess.get_file_as_string(path))
	if document.has("duration"):
		for track in tracks:
			if str(track.id) != song_id:
				continue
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
	_map_doc_cache_key = cache_key
	_map_doc_cache = document
	return _map_doc_cache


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
	var requested_version := playback_version
	var play_index := _paired_song_index(selected_song, requested_version)
	if not _track_has_version(play_index, requested_version):
		var fallback_version := "plus" if requested_version == "minus" else "minus"
		var fallback_index := _paired_song_index(selected_song, fallback_version)
		if _track_has_version(fallback_index, fallback_version):
			playback_version = fallback_version
			play_index = fallback_index
		else:
			play_index = selected_song
			playback_version = "minus" if _song_version(str(tracks[selected_song].title)) == "minus" else "plus"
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
	result_intro_progress = 0.0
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


func _add_obstacle_corner_times(sample_times: Array[float], obstacle: Dictionary) -> void:
	for point in _obstacle_profile(obstacle):
		sample_times.append(point.x)


func _is_rectangle_boundary(t: float, source_obstacles: Array) -> bool:
	for obstacle in source_obstacles:
		if str(obstacle.get("shape", "triangle")) != "rectangle":
			continue
		var start_time := float(obstacle.get("time", 0.0))
		var end_time := start_time + maxf(float(obstacle.get("width", 0.0)), 0.001)
		if absf(t - start_time) <= 0.0000001 or absf(t - end_time) <= 0.0000001:
			return true
	return false


func _obstacle_profile(obstacle: Dictionary) -> Array[Vector2]:
	# Кусочно-линейный профиль выступа в координатах (время, глубина).
	# Одинаковые опорные точки используются и для отрисовки, и для поиска стыков.
	var start_time := float(obstacle.get("time", 0.0))
	var width := maxf(float(obstacle.get("width", 0.0)), 0.001)
	var depth := float(obstacle.get("depth", 0.0))
	var shape := str(obstacle.get("shape", "triangle"))
	var knots: Array[Vector2] = []
	match shape:
		"rectangle":
			knots = [Vector2(0.0, 1.0), Vector2(1.0, 1.0)]
		"trapezoid":
			knots = [Vector2(0.0, 0.0), Vector2(0.22, 1.0), Vector2(0.78, 1.0), Vector2(1.0, 0.0)]
		"dome":
			knots = [Vector2(0.0, 0.0), Vector2(0.25, 0.72), Vector2(0.75, 0.72), Vector2(1.0, 0.0)]
		_:
			knots = [Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector2(1.0, 0.0)]
	var profile: Array[Vector2] = []
	for knot in knots:
		profile.append(Vector2(start_time + knot.x * width, knot.y * depth))
	return profile


func _add_obstacle_intersection_times(sample_times: Array[float], source_obstacles: Array, visible_start: float, visible_end: float) -> void:
	# Огибающая max() меняет линейный сегмент ровно в пересечении двух профилей.
	# Добавляем эти вершины явно, иначе экранная сетка приближает их разными точками
	# на соседних кадрах и наклонные стыки начинают «ползти»/зигзагать.
	for i in range(source_obstacles.size()):
		var obstacle_a: Dictionary = source_obstacles[i]
		var side_a := str(obstacle_a.get("side", "top"))
		var start_a := float(obstacle_a.get("time", 0.0))
		var end_a := start_a + maxf(float(obstacle_a.get("width", 0.0)), 0.001)
		if end_a < visible_start or start_a > visible_end:
			continue
		var profile_a := _obstacle_profile(obstacle_a)
		for j in range(i + 1, source_obstacles.size()):
			var obstacle_b: Dictionary = source_obstacles[j]
			if str(obstacle_b.get("side", "top")) != side_a:
				continue
			var start_b := float(obstacle_b.get("time", 0.0))
			var end_b := start_b + maxf(float(obstacle_b.get("width", 0.0)), 0.001)
			var pair_start := maxf(start_a, start_b)
			var pair_end := minf(end_a, end_b)
			if pair_end - pair_start <= 0.0000001 or pair_end < visible_start or pair_start > visible_end:
				continue
			var profile_b := _obstacle_profile(obstacle_b)
			for segment_a in range(profile_a.size() - 1):
				var a0 := profile_a[segment_a]
				var a1 := profile_a[segment_a + 1]
				var slope_a := (a1.y - a0.y) / (a1.x - a0.x)
				for segment_b in range(profile_b.size() - 1):
					var b0 := profile_b[segment_b]
					var b1 := profile_b[segment_b + 1]
					var overlap_start := maxf(a0.x, b0.x)
					var overlap_end := minf(a1.x, b1.x)
					if overlap_end - overlap_start <= 0.0000001:
						continue
					var slope_b := (b1.y - b0.y) / (b1.x - b0.x)
					var slope_delta := slope_a - slope_b
					if absf(slope_delta) <= 0.0000001:
						continue
					var intercept_a := a0.y - slope_a * a0.x
					var intercept_b := b0.y - slope_b * b0.x
					var intersection_time := (intercept_b - intercept_a) / slope_delta
					if intersection_time <= overlap_start + 0.0000001 or intersection_time >= overlap_end - 0.0000001:
						continue
					var intersection_depth := slope_a * intersection_time + intercept_a
					if intersection_depth > 0.000001:
						sample_times.append(intersection_time)


func _obstacle_bounds_exact(t: float, source_obstacles: Array, edge_side := 0) -> Vector2:
	var top_depth := 0.0
	var bottom_depth := 0.0
	for obstacle in source_obstacles:
		var start_time := float(obstacle.get("time", 0.0))
		var width := maxf(float(obstacle.get("width", 0.0)), 0.001)
		var local := t - start_time
		if local < 0.0 or local > width:
			continue
		if (absf(local) <= 0.0000001 and edge_side < 0) or (absf(local - width) <= 0.0000001 and edge_side > 0):
			if str(obstacle.get("shape", "triangle")) == "rectangle":
				continue
		var depth := float(obstacle.get("depth", 0.0)) * clampf(_obstacle_envelope(str(obstacle.get("shape", "triangle")), local / width), 0.0, 1.0)
		if str(obstacle.get("side", "top")) == "top":
			top_depth = maxf(top_depth, depth)
		else:
			bottom_depth = maxf(bottom_depth, depth)
	return Vector2(top_depth, 1.0 - bottom_depth)


func _corridor_bounds_exact(t: float) -> Vector2:
	return _obstacle_bounds_exact(t, obstacles)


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
			var text_path := _find_song_lyrics(basename)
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


func _find_song_lyrics(basename: String) -> String:
	var candidates := [
		USER_SONGS_DIR.path_join(basename + ".lrc"),
		USER_SONGS_DIR.path_join(basename + ".txt"),
		SONGS_DIR.path_join(basename + ".lrc"),
		SONGS_DIR.path_join(basename + ".txt"),
	]
	for candidate in candidates:
		if FileAccess.file_exists(candidate):
			return candidate
	var pair_key := _song_pair_key(basename)
	var directory := DirAccess.open(USER_SONGS_DIR)
	if directory != null:
		directory.list_dir_begin()
		var name := directory.get_next()
		while not name.is_empty():
			if not directory.current_is_dir() and name.get_extension().to_lower() in ["lrc", "txt"]:
				var lyric_key := _song_pair_key(name.get_basename())
				if lyric_key == pair_key or pair_key.ends_with(" - " + lyric_key):
					directory.list_dir_end()
					return USER_SONGS_DIR.path_join(name)
			name = directory.get_next()
		directory.list_dir_end()
	return ""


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


func _lyric_next() -> String:
	# Ищем следующую строку; результат кэшируется по состоянию текста и кадру времени.
	var sig := "%d|%d" % [_lyrics_state_sig(), int(elapsed * 20.0)]
	if sig == _lyric_next_sig:
		return _lyric_next_text
	_lyric_next_sig = sig
	var now_limit := elapsed + float(settings.lyric_offset)
	var result := ""
	for line in lyrics:
		if float(line.time) > now_limit:
			result = str(line.text)
			break
	_lyric_next_text = result
	return result


func _lyric_now() -> String:
	# В редакторе текущая строка берётся из размеченных строк (только с временем).
	if mode == "map_editor" and not editor_lyrics.is_empty():
		var timed_lines := _built_timed_lyrics()
		var editor_current := ""
		for line in timed_lines:
			if float(line.time) <= elapsed: editor_current = str(line.text)
			else: break
		return editor_current
	var sig := "%d|%d" % [_lyrics_state_sig(), int(elapsed * 20.0)]
	if sig == _lyric_now_sig:
		return _lyric_now_text
	_lyric_now_sig = sig
	var now_limit := elapsed + float(settings.lyric_offset)
	var current := ""
	for line in lyrics:
		var line_time := float(line.time)
		if line_time <= now_limit: current = str(line.text)
		else: break
	_lyric_now_text = current
	return current


func _open_song_directory() -> void:
	var path := ProjectSettings.globalize_path(SONGS_DIR)
	DirAccess.make_dir_recursive_absolute(path)
	OS.shell_open(path)
	_show_notice("Версии: Название ПЛЮС.mp3 и Название МИНУС.mp3; карта и текст общие")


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
		mic_read_accumulator = 0.0
		mic_level = move_toward(mic_level, 0.0, delta * 8.0)
		mic_raw_level = 0.0
		voice_level_smooth = move_toward(voice_level_smooth, 0.0, delta * 8.0)
		return
	mic_read_accumulator += delta
	if mic_read_accumulator < 1.0 / 60.0:
		return
	var sample_delta := mic_read_accumulator
	mic_read_accumulator = 0.0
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
		mic_level = lerpf(mic_level, rms, 1.0 - exp(-sample_delta * 22.0))
		voice_level_smooth = lerpf(voice_level_smooth, mic_level, 1.0 - exp(-sample_delta * 16.0))
		# Автоматический шумовой порог: тянется к тишине и быстро замирает,
		# когда в микрофон поют.
		var target_floor := clampf(rms * 1.2, 0.001, 0.04)
		var k := 1.0 - exp(-sample_delta * (0.6 if rms < noise_floor * 2.0 else 0.05))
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
	playback_version = str(config.get_value("game", "playback_version", "minus"))
	if playback_version not in ["minus", "plus"]:
		playback_version = "minus"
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
	config.set_value("game", "playback_version", playback_version)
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
	if mode == "map_editor" and (editor_song_picker or editor_import_picker):
		for key in _editor_overlay_hits.keys():
			if not (_editor_overlay_hits[key] as Rect2).has_point(point):
				continue
			var overlay_id := str(key)
			if editor_import_picker and overlay_id.begins_with("editor_import_map_"):
				var hovered_index := int(overlay_id.trim_prefix("editor_import_map_"))
				if hovered_index != editor_import_hover_index:
					continue
			_editor_clicked(overlay_id)
			queue_redraw()
			return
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
				elif id == "play_minus" or id == "play_plus":
					var requested_version := "minus" if id == "play_minus" else "plus"
					var version_index := _paired_song_index(selected_song, requested_version)
					if _track_has_version(version_index, requested_version):
						playback_version = requested_version
						_save_settings()
					else:
						_show_notice("Для этой песни нет %s-версии" % ("минусовой" if requested_version == "minus" else "плюсовой"))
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


func _screen_uses_hover() -> bool:
	match mode:
		"menu", "songs", "settings", "win", "crash":
			return true
		"map_editor":
			return true
		"game", "countdown":
			return pause_menu
	return false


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
	if event is InputEventMouseMotion:
		# Перерисовка по движению мыши нужна только там, где есть hover-подсветка.
		# В игровом заезде (без паузы) и при скрытых панелях не тратим кадры впустую.
		if _screen_uses_hover() and event.position != _mouse_last_pos:
			_mouse_last_pos = event.position
			if mode == "map_editor":
				_editor_layer_static.queue_redraw()
				if editor_song_picker or editor_import_picker:
					_editor_layer_overlay.queue_redraw()
			queue_redraw()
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
		elif mode == "map_editor" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and editor_list_rect.has_point(event.position):
			var scroll_direction := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			editor_list_scroll = clampi(editor_list_scroll + scroll_direction * 3, 0, maxi(0, editor_lyrics.size() - editor_list_visible))
			editor_list_manual_scroll = true
			queue_redraw()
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
