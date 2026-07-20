# ============================================
# HUD DEL JUEGO (GameHUD)
# Componente de interfaz que muestra el estado
# de la partida: cronómetro, turno activo, botón
# de dado y retroalimentación visual. Se suscribe
# al bus de eventos global (GameEvents) para
# reaccionar a cambios en el ciclo de juego.
# ============================================
extends Node
class_name GameHUD

const HUD_ACCENT_FONT: FontFile = preload("res://Assets/Fonts/ticketing/TICKETING/Ticketing.ttf")
const HUD_DISPLAY_FONT: FontFile = preload("res://Assets/Fonts/adventure-request/Adventure ReQuest.otf")

const PLAYER_COLORS: Array[Color] = [
	Color(0.55, 0.28, 0.82),
	Color(0.85, 0.28, 0.28),
	Color(0.22, 0.68, 0.42),
	Color(0.24, 0.48, 0.88)
]

# --- Panel & layout colors ---
const PANEL_BG := Color(0.10, 0.12, 0.18, 0.85)
const PANEL_BORDER := Color(0.40, 0.55, 0.75, 0.20)
const TEXT_PRIMARY := Color(0.92, 0.95, 0.98)
const TEXT_CAPTION := Color(0.55, 0.65, 0.75)
const TEXT_STATUS := Color(0.75, 0.82, 0.90)
const DICE_BTN_BG := Color(0.18, 0.50, 0.40)
const DICE_BTN_HOVER := Color(0.22, 0.58, 0.47)
const DICE_BTN_PRESSED := Color(0.14, 0.40, 0.32)
const DICE_BTN_DISABLED_BG := Color(0.20, 0.23, 0.28)
const SEPARATOR_COLOR := Color(0.45, 0.58, 0.75, 0.15)

var hud_host: Node
var legacy_timer_label: Label
var legacy_turn_label: Label
var legacy_result_label: Label
var dice_button: Button
var game_manager: GameManager

var hud_panel: PanelContainer
var feedback_panel: PanelContainer
var timer_display: Label
var turn_display: Label
var dice_result_label: Label
var feedback_label: Label
var pause_button: Button
var dice_base_text: String = ""
var dice_text_before_pause: String = ""
var player_chip_label: Label
var turn_chip_label: Label
var player_chip_panel: PanelContainer
var turn_chip_panel: PanelContainer
var _border_tween: Tween
var _current_border_color: Color = PANEL_BORDER

signal dice_requested()
signal pause_requested()

func setup(host: Node, button: Button, timer_label: Label, turn_label: Label, result_label: Label, manager: GameManager) -> void:
	hud_host = host
	dice_button = button
	if dice_button:
		dice_base_text = dice_button.text
	legacy_timer_label = timer_label
	legacy_turn_label = turn_label
	legacy_result_label = result_label
	game_manager = manager

	_hide_legacy_labels()
	_build_hud()
	_connect_button()
	_bind_manager()
	set_dice_enabled(true)
	update_timer(0.0)

func _hide_legacy_labels() -> void:
	if legacy_timer_label:
		legacy_timer_label.visible = false
	if legacy_turn_label:
		legacy_turn_label.visible = false
	if legacy_result_label:
		legacy_result_label.visible = false

func _build_hud() -> void:
	var safe_margins := _get_safe_edge_margins()
	var edge_margin_x := safe_margins.x
	var edge_margin_y := safe_margins.y
	var panel_width := 310.0

	# --- Unified panel ---
	hud_panel = PanelContainer.new()
	hud_panel.anchor_left = 1.0
	hud_panel.anchor_right = 1.0
	hud_panel.anchor_top = 0.0
	hud_panel.anchor_bottom = 0.0
	hud_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud_panel.offset_left = -(panel_width + edge_margin_x)
	hud_panel.offset_top = edge_margin_y
	hud_panel.offset_right = -edge_margin_x
	_apply_panel_style(hud_panel, PANEL_BG, _current_border_color)
	hud_host.add_child(hud_panel)

	# --- Root margin ---
	var root_margin := MarginContainer.new()
	root_margin.anchor_right = 1.0
	root_margin.anchor_bottom = 1.0
	root_margin.add_theme_constant_override("margin_left", 16)
	root_margin.add_theme_constant_override("margin_top", 14)
	root_margin.add_theme_constant_override("margin_right", 16)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	hud_panel.add_child(root_margin)

	var root_box := VBoxContainer.new()
	root_box.anchor_right = 1.0
	root_box.anchor_bottom = 1.0
	root_box.add_theme_constant_override("separation", 0)
	root_margin.add_child(root_box)

	# ========== SECTION 1: Timer + Pause ==========
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	root_box.add_child(header_row)

	var timer_box := VBoxContainer.new()
	timer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_box.add_theme_constant_override("separation", 0)
	header_row.add_child(timer_box)

	var timer_caption := Label.new()
	timer_caption.text = "Tiempo"
	timer_caption.add_theme_font_override("font", HUD_ACCENT_FONT)
	timer_caption.add_theme_font_size_override("font_size", 13)
	timer_caption.add_theme_color_override("font_color", TEXT_CAPTION)
	timer_box.add_child(timer_caption)

	timer_display = Label.new()
	timer_display.text = "00:00.00"
	timer_display.add_theme_font_override("font", HUD_ACCENT_FONT)
	timer_display.add_theme_font_size_override("font_size", 36)
	timer_display.add_theme_color_override("font_color", TEXT_PRIMARY)
	timer_box.add_child(timer_display)

	pause_button = Button.new()
	pause_button.text = "Pausa"
	pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pause_button()
	header_row.add_child(pause_button)

	# ========== SEPARATOR 1 ==========
	root_box.add_child(_create_separator())

	# ========== SECTION 2: Player chips + Status ==========
	var info_row := HBoxContainer.new()
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_row.add_theme_constant_override("separation", 8)
	root_box.add_child(info_row)

	var player_chip_data := _create_info_chip("Jugador 1", PLAYER_COLORS[0].darkened(0.3), PLAYER_COLORS[0].lightened(0.2), Color(0.97, 0.97, 1.0), 16)
	player_chip_panel = player_chip_data["panel"]
	player_chip_label = player_chip_data["label"]
	info_row.add_child(player_chip_panel)

	var turn_chip_data := _create_info_chip("Tirada #0", Color(0.16, 0.20, 0.28, 0.90), Color(0.40, 0.52, 0.68, 0.40), Color(0.82, 0.90, 0.98), 15)
	turn_chip_panel = turn_chip_data["panel"]
	turn_chip_label = turn_chip_data["label"]
	info_row.add_child(turn_chip_panel)



	turn_display = Label.new()
	turn_display.text = _default_status_text()
	turn_display.custom_minimum_size = Vector2(0, 28)
	turn_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_display.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	turn_display.add_theme_font_size_override("font_size", 14)
	turn_display.add_theme_color_override("font_color", TEXT_STATUS)
	turn_display.visible = false # Oculto temporalmente para probar
	root_box.add_child(turn_display)

	# ========== SEPARATOR 2 ==========
	root_box.add_child(_create_separator())

	# ========== SECTION 3: Feedback + Dice button ==========
	feedback_panel = PanelContainer.new()
	feedback_panel.visible = false
	root_box.add_child(feedback_panel)

	var feedback_padding := MarginContainer.new()
	feedback_padding.add_theme_constant_override("margin_left", 10)
	feedback_padding.add_theme_constant_override("margin_right", 10)
	feedback_padding.add_theme_constant_override("margin_top", 7)
	feedback_padding.add_theme_constant_override("margin_bottom", 7)
	feedback_panel.add_child(feedback_padding)

	feedback_label = Label.new()
	feedback_label.text = ""
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_font_size_override("font_size", 13)
	feedback_padding.add_child(feedback_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	root_box.add_child(spacer)

	var button_inset := MarginContainer.new()
	button_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_inset.add_theme_constant_override("margin_left", 0)
	button_inset.add_theme_constant_override("margin_top", 0)
	button_inset.add_theme_constant_override("margin_right", 0)
	button_inset.add_theme_constant_override("margin_bottom", 0)
	root_box.add_child(button_inset)

	dice_button.reparent(button_inset)
	dice_button.custom_minimum_size = Vector2(0, 56)
	dice_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dice_button.focus_mode = Control.FOCUS_NONE
	dice_button.add_theme_constant_override("icon_max_width", 24)
	dice_button.add_theme_constant_override("h_separation", 12)
	_style_dice_button()

func _create_separator() -> Control:
	var sep_container := Control.new()
	sep_container.custom_minimum_size = Vector2(0, 16)
	var sep_line := ColorRect.new()
	sep_line.color = SEPARATOR_COLOR
	sep_line.anchor_left = 0.1
	sep_line.anchor_right = 0.9
	sep_line.anchor_top = 0.5
	sep_line.anchor_bottom = 0.5
	sep_line.offset_top = -0.5
	sep_line.offset_bottom = 0.5
	sep_container.add_child(sep_line)
	return sep_container

func _apply_panel_style(panel: PanelContainer, bg: Color, border: Color) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.corner_radius_bottom_left = 24
	style.corner_radius_bottom_right = 24
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border
	panel.add_theme_stylebox_override("panel", style)

func _create_info_chip(text: String, bg: Color, border: Color, font_color: Color, font_size: int) -> Dictionary:
	var panel_chip := PanelContainer.new()
	panel_chip.custom_minimum_size = Vector2(0, 30)

	var chip_style := StyleBoxFlat.new()
	chip_style.bg_color = bg
	chip_style.corner_radius_top_left = 14
	chip_style.corner_radius_top_right = 14
	chip_style.corner_radius_bottom_left = 14
	chip_style.corner_radius_bottom_right = 14
	chip_style.border_width_left = 1
	chip_style.border_width_right = 1
	chip_style.border_width_top = 1
	chip_style.border_width_bottom = 1
	chip_style.border_color = border
	chip_style.content_margin_left = 12
	chip_style.content_margin_right = 12
	chip_style.content_margin_top = 5
	chip_style.content_margin_bottom = 5
	panel_chip.add_theme_stylebox_override("panel", chip_style)

	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_font_override("font", HUD_ACCENT_FONT)
	panel_chip.add_child(label)
	return {"panel": panel_chip, "label": label}

func _style_dice_button() -> void:
	var btn_normal: StyleBoxFlat = StyleBoxFlat.new()
	btn_normal.bg_color = DICE_BTN_BG
	btn_normal.corner_radius_top_left = 16
	btn_normal.corner_radius_top_right = 16
	btn_normal.corner_radius_bottom_left = 16
	btn_normal.corner_radius_bottom_right = 16
	btn_normal.border_width_left = 1
	btn_normal.border_width_right = 1
	btn_normal.border_width_top = 1
	btn_normal.border_width_bottom = 1
	btn_normal.border_color = Color(0.60, 0.92, 0.75, 0.28)
	btn_normal.shadow_color = Color(0.08, 0.32, 0.22, 0.45)
	btn_normal.shadow_size = 8
	btn_normal.shadow_offset = Vector2(0, 3)
	btn_normal.content_margin_left = 18
	btn_normal.content_margin_right = 18
	btn_normal.content_margin_top = 12
	btn_normal.content_margin_bottom = 12

	var btn_hover: StyleBoxFlat = btn_normal.duplicate()
	btn_hover.bg_color = DICE_BTN_HOVER
	btn_hover.border_color = Color(0.70, 1.0, 0.85, 0.38)
	btn_hover.shadow_size = 12

	var btn_pressed: StyleBoxFlat = btn_normal.duplicate()
	btn_pressed.bg_color = DICE_BTN_PRESSED
	btn_pressed.shadow_size = 4
	btn_pressed.shadow_offset = Vector2(0, 1)

	var btn_disabled: StyleBoxFlat = btn_normal.duplicate()
	btn_disabled.bg_color = DICE_BTN_DISABLED_BG
	btn_disabled.border_color = Color(1, 1, 1, 0.06)
	btn_disabled.shadow_size = 2

	dice_button.add_theme_stylebox_override("normal", btn_normal)
	dice_button.add_theme_stylebox_override("hover", btn_hover)
	dice_button.add_theme_stylebox_override("pressed", btn_pressed)
	dice_button.add_theme_stylebox_override("disabled", btn_disabled)
	dice_button.add_theme_stylebox_override("focus", btn_normal)
	dice_button.add_theme_font_override("font", HUD_DISPLAY_FONT)
	dice_button.add_theme_font_size_override("font_size", 22)
	dice_button.add_theme_color_override("font_color", Color.WHITE)
	dice_button.add_theme_color_override("font_hover_color", Color(0.95, 1.0, 0.97))
	dice_button.add_theme_color_override("font_disabled_color", Color(0.45, 0.48, 0.52))

func _style_pause_button() -> void:
	var pause_normal: StyleBoxFlat = StyleBoxFlat.new()
	pause_normal.bg_color = Color(1, 1, 1, 0.06)
	pause_normal.corner_radius_top_left = 8
	pause_normal.corner_radius_top_right = 8
	pause_normal.corner_radius_bottom_left = 8
	pause_normal.corner_radius_bottom_right = 8
	pause_normal.border_width_left = 1
	pause_normal.border_width_right = 1
	pause_normal.border_width_top = 1
	pause_normal.border_width_bottom = 1
	pause_normal.border_color = Color(1, 1, 1, 0.12)
	pause_normal.content_margin_left = 12
	pause_normal.content_margin_right = 12
	pause_normal.content_margin_top = 6
	pause_normal.content_margin_bottom = 6

	var pause_hover: StyleBoxFlat = pause_normal.duplicate()
	pause_hover.bg_color = Color(1, 1, 1, 0.12)
	pause_hover.border_color = Color(1, 1, 1, 0.22)

	var pause_pressed: StyleBoxFlat = pause_normal.duplicate()
	pause_pressed.bg_color = Color(1, 1, 1, 0.03)

	pause_button.add_theme_stylebox_override("normal", pause_normal)
	pause_button.add_theme_stylebox_override("hover", pause_hover)
	pause_button.add_theme_stylebox_override("pressed", pause_pressed)
	pause_button.add_theme_stylebox_override("focus", pause_hover)
	pause_button.add_theme_font_override("font", HUD_ACCENT_FONT)
	pause_button.add_theme_font_size_override("font_size", 16)
	pause_button.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))

func _connect_button() -> void:
	if dice_button and not dice_button.pressed.is_connected(_on_dice_pressed):
		dice_button.pressed.connect(_on_dice_pressed)
	if pause_button and not pause_button.pressed.is_connected(_on_pause_pressed):
		pause_button.pressed.connect(_on_pause_pressed)

# --- Conexión al bus de eventos global ---
# Suscribe los handlers del HUD a las señales del
# ciclo de juego emitidas por GameEvents (Observer).
func _bind_manager() -> void:
	GameEvents.turn_started.connect(_on_turn_started)
	GameEvents.dice_rolled.connect(_on_dice_rolled)
	GameEvents.feedback_requested.connect(show_feedback)
	GameEvents.game_time_updated.connect(update_timer)
	GameEvents.input_state_changed.connect(set_dice_enabled)
	GameEvents.victory.connect(_on_victory)
	GameEvents.pause_state_changed.connect(_on_pause_state_changed)

func _on_dice_pressed() -> void:
	dice_requested.emit()

func _on_pause_pressed() -> void:
	pause_requested.emit()

func _on_turn_started(player_index: int, turn_count: int) -> void:
	var color: Color = PLAYER_COLORS[player_index % PLAYER_COLORS.size()]

	# Animate panel border to player color
	_animate_border_color(color.lightened(0.1))

	if player_chip_label:
		player_chip_label.text = "Jugador %d" % [player_index + 1]
		player_chip_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	if player_chip_panel:
		var player_style := StyleBoxFlat.new()
		player_style.bg_color = color.darkened(0.35)
		player_style.corner_radius_top_left = 14
		player_style.corner_radius_top_right = 14
		player_style.corner_radius_bottom_left = 14
		player_style.corner_radius_bottom_right = 14
		player_style.border_width_left = 1
		player_style.border_width_right = 1
		player_style.border_width_top = 1
		player_style.border_width_bottom = 1
		player_style.border_color = color.lightened(0.18)
		player_style.content_margin_left = 12
		player_style.content_margin_right = 12
		player_style.content_margin_top = 5
		player_style.content_margin_bottom = 5
		player_chip_panel.add_theme_stylebox_override("panel", player_style)
	if turn_chip_label:
		turn_chip_label.text = "Tirada #%d" % [turn_count]
	turn_display.text = _default_status_text()
	turn_display.add_theme_color_override("font_color", TEXT_STATUS)

func _animate_border_color(target_color: Color) -> void:
	if _border_tween and _border_tween.is_valid():
		_border_tween.kill()
	var start_color := _current_border_color
	_border_tween = create_tween()
	_border_tween.set_ease(Tween.EASE_OUT)
	_border_tween.set_trans(Tween.TRANS_CUBIC)
	_border_tween.tween_method(func(t: float):
		var c: Color = start_color.lerp(target_color, t)
		_current_border_color = c
		_apply_panel_style(hud_panel, PANEL_BG, Color(c.r, c.g, c.b, 0.30))
	, 0.0, 1.0, 0.35)

func _on_dice_rolled(_player_index: int, value: int) -> void:
	_animate_dice_roll(value)

func _on_victory(_player_index: int, _time: float, _turns: int) -> void:
	if dice_button:
		dice_button.text = "🏆 ¡Victoria!"
	set_dice_enabled(false)
	if pause_button:
		pause_button.disabled = true

func _on_pause_state_changed(paused: bool) -> void:
	if pause_button:
		pause_button.text = "Reanudar" if paused else "Pausa"
	if dice_button:
		if paused:
			dice_text_before_pause = dice_button.text
			dice_button.text = "⏸ Pausado"
		elif not dice_text_before_pause.is_empty():
			dice_button.text = dice_text_before_pause
			dice_text_before_pause = ""

func update_timer(time: float) -> void:
	var minutes: int = floor(time / 60.0)
	var seconds: float = fmod(time, 60.0)
	timer_display.text = "%02d:%05.2f" % [minutes, seconds]
	# Subtle red tint when over 5 minutes
	if time > 300.0:
		timer_display.add_theme_color_override("font_color", Color(1.0, 0.65, 0.55))
	else:
		timer_display.add_theme_color_override("font_color", TEXT_PRIMARY)

func show_feedback(text: String, color: Color) -> void:
	return # Eliminado a petición del usuario
	
	if feedback_panel == null or feedback_label == null:
		return

	feedback_panel.visible = true
	feedback_label.text = text
	feedback_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))

	var feedback_style := StyleBoxFlat.new()
	feedback_style.bg_color = color.darkened(0.38)
	feedback_style.corner_radius_top_left = 12
	feedback_style.corner_radius_top_right = 12
	feedback_style.corner_radius_bottom_left = 12
	feedback_style.corner_radius_bottom_right = 12
	feedback_style.border_width_left = 1
	feedback_style.border_width_right = 1
	feedback_style.border_width_top = 1
	feedback_style.border_width_bottom = 1
	feedback_style.border_color = color.lightened(0.10)
	feedback_style.content_margin_left = 0
	feedback_style.content_margin_right = 0
	feedback_style.content_margin_top = 0
	feedback_style.content_margin_bottom = 0
	feedback_panel.add_theme_stylebox_override("panel", feedback_style)

	# Slide-in from top animation
	feedback_panel.modulate = Color(1, 1, 1, 0)
	feedback_panel.position.y -= 8

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_parallel(true)
	tween.tween_property(feedback_panel, "modulate", Color(1, 1, 1, 1), 0.25)
	tween.tween_property(feedback_panel, "position:y", feedback_panel.position.y + 8, 0.25)
	tween.set_parallel(false)
	tween.tween_interval(1.8)
	tween.set_parallel(true)
	tween.tween_property(feedback_panel, "modulate", Color(1, 1, 1, 0), 0.35)
	tween.tween_property(feedback_panel, "position:y", feedback_panel.position.y - 4, 0.35)
	tween.set_parallel(false)
	tween.tween_callback(func():
		feedback_panel.visible = false
		feedback_panel.modulate = Color.WHITE
		feedback_label.text = ""
	)

func set_dice_enabled(enabled: bool) -> void:
	if dice_button:
		dice_button.disabled = not enabled
		if enabled:
			dice_button.text = dice_base_text

func set_quiz_active(active: bool) -> void:
	var visible_state := not active
	if hud_panel:
		hud_panel.visible = visible_state

func _animate_dice_roll(final_value: int) -> void:
	var dice_faces: Array[String] = ["⚀", "⚁", "⚂", "⚃", "⚄", "⚅"]
	var tween: Tween = create_tween()

	# Bounce scale on dice button
	if dice_button:
		var btn_scale_tween: Tween = create_tween()
		btn_scale_tween.set_ease(Tween.EASE_OUT)
		btn_scale_tween.set_trans(Tween.TRANS_ELASTIC)
		btn_scale_tween.tween_property(dice_button, "scale", Vector2(0.95, 0.95), 0.05)
		btn_scale_tween.tween_property(dice_button, "scale", Vector2(1.0, 1.0), 0.3)

	for _i in range(8):
		var random_face: String = dice_faces[randi() % dice_faces.size()]
		tween.tween_callback(func(): dice_button.text = random_face + " ...")
		tween.tween_interval(0.06)

	tween.tween_callback(func():
		dice_button.text = dice_faces[final_value - 1] + "  ¡" + str(final_value) + "!"
		dice_button.add_theme_font_size_override("font_size", 24)
	)
	tween.tween_interval(0.15)
	tween.tween_callback(func():
		dice_button.add_theme_font_size_override("font_size", 22)
	)

func _default_status_text() -> String:
	return "Tira para avanzar."

# Devuelve (margen_derecho, margen_superior) sumando el "safe area" real del
# dispositivo (notch/cámara perforada/gestos) a un margen base de 18px.
# DisplayServer.get_display_safe_area() solo está implementado en Android/iOS;
# en el resto de plataformas se usa solo el margen base.
func _get_safe_edge_margins() -> Vector2:
	var base_margin := 18.0
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return Vector2(base_margin, base_margin)

	var viewport: Viewport = hud_host.get_viewport() if hud_host else null
	if viewport == null:
		return Vector2(base_margin, base_margin)

	var screen_safe_rect := Rect2(DisplayServer.get_display_safe_area())
	var viewport_transform: Transform2D = viewport.get_final_transform()
	var viewport_safe_rect: Rect2 = screen_safe_rect * viewport_transform.affine_inverse()
	var viewport_full_rect: Rect2 = viewport.get_visible_rect()

	var extra_right: float = viewport_full_rect.end.x - viewport_safe_rect.end.x
	var extra_top: float = viewport_safe_rect.position.y - viewport_full_rect.position.y

	return Vector2(base_margin + maxf(extra_right, 0.0), base_margin + maxf(extra_top, 0.0))
