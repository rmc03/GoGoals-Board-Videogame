# ============================================
# PANEL DE QUIZ (QuizPanelUI)
# Componente de interfaz que presenta las preguntas
# sobre los Objetivos de Desarrollo Sostenible (ODS).
# Muestra opciones de respuesta, retroalimentación
# visual y emite el resultado al bus de eventos.
# ============================================
extends Node
class_name QuizPanelUI

const DEFAULT_ODS_COLOR := Color(0.35, 0.6, 1.0, 1.0)
const OPTION_LETTERS := ["A", "B", "C"]

var panel: Panel
var question_label: Label
var option_buttons: Array[Button] = []
var current_question_data: Dictionary = {}
var current_player: int = 0
var current_ods_id: int = 0

var ods_chip_panel: PanelContainer
var ods_chip_number_panel: PanelContainer
var ods_chip_number_label: Label
var ods_chip_label: Label
var player_chip_label: Label
var status_chip_panel: PanelContainer
var status_chip_label: Label
var context_label: Label
var divider: ColorRect
var question_card: PanelContainer
var question_accent_bar: ColorRect
var question_kicker_label: Label
var feedback_card: PanelContainer
var answer_label: Label
var feedback_continue_button: Button

var option_badge_panels: Array[PanelContainer] = []
var option_badge_labels: Array[Label] = []
var option_text_labels: Array[Label] = []
var option_result_panels: Array[PanelContainer] = []
var option_result_labels: Array[Label] = []

signal answer_selected(answer_result: Dictionary)

func setup(target_panel: Panel, target_label: Label, buttons: Array[Button]) -> void:
	panel = target_panel
	question_label = target_label
	option_buttons = buttons

	_configure_panel_bounds()
	_ensure_layout()
	_style_panel()
	_connect_buttons()
	_reset_panel()

func _configure_panel_bounds() -> void:
	if panel == null:
		return

	var viewport_w: int = ProjectSettings.get_setting("display/window/size/viewport_width", 1366)
	var viewport_h: int = ProjectSettings.get_setting("display/window/size/viewport_height", 766)
	panel.offset_left = 92.0
	panel.offset_top = 74.0
	panel.offset_right = float(viewport_w) - 92.0
	panel.offset_bottom = float(viewport_h) - 78.0

func _ensure_layout() -> void:
	if panel == null or question_label == null:
		return

	if panel.get_node_or_null("QuizLayout") != null:
		return

	var layout := MarginContainer.new()
	layout.name = "QuizLayout"
	layout.anchor_right = 1.0
	layout.anchor_bottom = 1.0
	layout.offset_left = 28.0
	layout.offset_top = 24.0
	layout.offset_right = -28.0
	layout.offset_bottom = -24.0
	panel.add_child(layout)

	var vbox := VBoxContainer.new()
	vbox.name = "QuizVBox"
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	layout.add_child(vbox)

	var header := HBoxContainer.new()
	header.name = "QuizHeader"
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var ods_chip_data := _create_ods_chip()
	header.add_child(ods_chip_data["panel"])
	ods_chip_panel = ods_chip_data["panel"]
	ods_chip_number_panel = ods_chip_data["number_panel"]
	ods_chip_number_label = ods_chip_data["number_label"]
	ods_chip_label = ods_chip_data["label"]
	ods_chip_panel.custom_minimum_size = Vector2(0.0, 48.0)

	var player_chip_data := _create_chip("Jugador 1", Color(0.16, 0.24, 0.18), Color(0.4, 0.9, 0.6), Color(0.9, 1.0, 0.92), 15)
	header.add_child(player_chip_data["panel"])
	player_chip_label = player_chip_data["label"]

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	feedback_continue_button = Button.new()
	feedback_continue_button.text = "Continuar"
	feedback_continue_button.visible = false
	feedback_continue_button.focus_mode = Control.FOCUS_ALL
	feedback_continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	feedback_continue_button.custom_minimum_size = Vector2(148.0, 40.0)
	header.add_child(feedback_continue_button)

	var status_chip_data := _create_chip("Respuesta", Color(0.2, 0.2, 0.2), Color(0.4, 0.4, 0.4), Color(1.0, 1.0, 1.0), 14)
	status_chip_panel = status_chip_data["panel"]
	status_chip_label = status_chip_data["label"]
	status_chip_panel.visible = false
	header.add_child(status_chip_panel)

	context_label = Label.new()
	context_label.text = "Responde bien para volver a tirar y mantener el impulso del turno."
	context_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	context_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_label.add_theme_font_size_override("font_size", 15)
	context_label.visible = false
	vbox.add_child(context_label)

	divider = ColorRect.new()
	divider.color = Color(1.0, 1.0, 1.0, 0.08)
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	vbox.add_child(divider)

	question_card = PanelContainer.new()
	question_card.custom_minimum_size = Vector2(0.0, 150.0)
	vbox.add_child(question_card)

	var question_margin := MarginContainer.new()
	question_margin.add_theme_constant_override("margin_left", 22)
	question_margin.add_theme_constant_override("margin_right", 22)
	question_margin.add_theme_constant_override("margin_top", 18)
	question_margin.add_theme_constant_override("margin_bottom", 18)
	question_card.add_child(question_margin)

	var question_box := VBoxContainer.new()
	question_box.add_theme_constant_override("separation", 12)
	question_margin.add_child(question_box)

	question_accent_bar = ColorRect.new()
	question_accent_bar.custom_minimum_size = Vector2(0.0, 4.0)
	question_box.add_child(question_accent_bar)

	question_kicker_label = Label.new()
	question_kicker_label.text = "DESAFIO DEL TABLERO"
	question_kicker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	question_kicker_label.add_theme_font_size_override("font_size", 13)
	question_box.add_child(question_kicker_label)

	question_label.reparent(question_box)
	question_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	question_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	question_label.clip_text = false

	feedback_card = PanelContainer.new()
	feedback_card.visible = false
	vbox.add_child(feedback_card)

	var feedback_margin := MarginContainer.new()
	feedback_margin.add_theme_constant_override("margin_left", 18)
	feedback_margin.add_theme_constant_override("margin_right", 18)
	feedback_margin.add_theme_constant_override("margin_top", 14)
	feedback_margin.add_theme_constant_override("margin_bottom", 14)
	feedback_card.add_child(feedback_margin)

	var feedback_box := VBoxContainer.new()
	feedback_box.add_theme_constant_override("separation", 10)
	feedback_margin.add_child(feedback_box)

	answer_label = Label.new()
	answer_label.text = ""
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.clip_text = false
	answer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_box.add_child(answer_label)

	var options_box := VBoxContainer.new()
	options_box.name = "OptionsBox"
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_box.add_theme_constant_override("separation", 12)
	vbox.add_child(options_box)

	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue
		button.reparent(options_box)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, 78.0)
		button.clip_contents = true
		button.text = ""
		_ensure_button_content(button, i)

func _ensure_button_content(button: Button, index: int) -> void:
	var content := MarginContainer.new()
	content.name = "OptionContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.offset_left = 18.0
	content.offset_top = 10.0
	content.offset_right = -18.0
	content.offset_bottom = -10.0
	button.add_child(content)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	content.add_child(row)

	var badge_panel := PanelContainer.new()
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(44.0, 44.0)
	row.add_child(badge_panel)

	var badge_label := Label.new()
	badge_label.text = OPTION_LETTERS[index] if index < OPTION_LETTERS.size() else str(index + 1)
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	badge_label.add_theme_font_size_override("font_size", 19)
	badge_panel.add_child(badge_label)

	var option_text := Label.new()
	option_text.text = ""
	option_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	option_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	option_text.add_theme_font_size_override("font_size", 16)
	row.add_child(option_text)

	var result_panel := PanelContainer.new()
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_panel.visible = false
	row.add_child(result_panel)

	var result_label := Label.new()
	result_label.text = ""
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_label.add_theme_font_size_override("font_size", 13)
	result_panel.add_child(result_label)

	option_badge_panels.append(badge_panel)
	option_badge_labels.append(badge_label)
	option_text_labels.append(option_text)
	option_result_panels.append(result_panel)
	option_result_labels.append(result_label)

func _create_chip(text: String, bg: Color, border: Color, font_color: Color, font_size: int) -> Dictionary:
	var panel_chip := PanelContainer.new()
	panel_chip.custom_minimum_size = Vector2(0.0, 0.0)
	panel_chip.add_theme_stylebox_override("panel", _make_style_box(bg, border, 14, 1, 0.2, 8, 12, 12, 6, 6))

	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	panel_chip.add_child(label)

	return {"panel": panel_chip, "label": label}

func _create_ods_chip() -> Dictionary:
	var panel_chip := PanelContainer.new()
	panel_chip.custom_minimum_size = Vector2(0.0, 0.0)
	panel_chip.add_theme_stylebox_override("panel", _make_style_box(Color(0.12, 0.2, 0.35), DEFAULT_ODS_COLOR, 16, 1, 0.24, 10, 14, 14, 8, 8))

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	panel_chip.add_child(row)

	var number_panel := PanelContainer.new()
	number_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number_panel.custom_minimum_size = Vector2(34.0, 34.0)
	number_panel.add_theme_stylebox_override("panel", _make_style_box(DEFAULT_ODS_COLOR.darkened(0.16), DEFAULT_ODS_COLOR.lightened(0.08), 12, 1, 0.12, 6, 0, 0, 0, 0))
	row.add_child(number_panel)

	var number_label := Label.new()
	number_label.text = "02"
	number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	number_label.add_theme_font_size_override("font_size", 16)
	number_panel.add_child(number_label)

	var title_label := Label.new()
	title_label.text = "ODS"
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 18)
	row.add_child(title_label)

	return {
		"panel": panel_chip,
		"number_panel": number_panel,
		"number_label": number_label,
		"label": title_label
	}

func _make_style_box(
	bg: Color,
	border: Color,
	radius: int,
	border_width: int,
	shadow_alpha: float,
	shadow_size: int,
	margin_x: int,
	margin_y: int,
	margin_top: int,
	margin_bottom: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.border_color = border
	style.shadow_color = Color(0.0, 0.0, 0.0, shadow_alpha)
	style.shadow_size = shadow_size
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_top
	style.content_margin_bottom = margin_bottom
	return style

func _apply_chip_style(panel_chip: PanelContainer, bg: Color, border: Color) -> void:
	if panel_chip == null:
		return
	panel_chip.add_theme_stylebox_override("panel", _make_style_box(bg, border, 14, 1, 0.2, 8, 12, 12, 6, 6))

func _get_chip_font_color(base_color: Color) -> Color:
	var brightness: float = (base_color.r * 0.299) + (base_color.g * 0.587) + (base_color.b * 0.114)
	return Color(0.08, 0.1, 0.14) if brightness > 0.62 else Color(0.96, 0.98, 1.0)

func _get_current_ods_color() -> Color:
	var color_code: String = str(current_question_data.get("ods_color", "")).strip_edges()
	if color_code.is_empty():
		return DEFAULT_ODS_COLOR
	return Color.from_string(color_code, DEFAULT_ODS_COLOR)

func _apply_ods_chip_visuals() -> void:
	if ods_chip_panel == null or ods_chip_label == null:
		return

	var ods_color := _get_current_ods_color()
	ods_chip_panel.add_theme_stylebox_override(
		"panel",
		_make_style_box(ods_color.darkened(0.04), ods_color.lightened(0.08), 16, 1, 0.24, 10, 14, 14, 8, 8)
	)
	if ods_chip_number_panel:
		ods_chip_number_panel.add_theme_stylebox_override(
			"panel",
			_make_style_box(ods_color.darkened(0.18), ods_color.lightened(0.1), 12, 1, 0.12, 6, 0, 0, 0, 0)
		)
	if ods_chip_number_label:
		ods_chip_number_label.add_theme_color_override("font_color", _get_chip_font_color(ods_color))
	ods_chip_label.add_theme_color_override("font_color", _get_chip_font_color(ods_color))
	ods_chip_label.add_theme_font_size_override("font_size", 18)

func _apply_panel_accent(accent: Color) -> void:
	if panel:
		panel.add_theme_stylebox_override(
			"panel",
			_make_style_box(
				Color(0.035, 0.06, 0.12, 0.985),
				accent.lightened(0.1),
				28,
				2,
				0.42,
				24,
				0,
				0,
				0,
				0
			)
		)

	if divider:
		divider.color = accent.lightened(0.05)
		divider.modulate = Color(1.0, 1.0, 1.0, 0.24)

	if context_label:
		context_label.add_theme_color_override("font_color", accent.lightened(0.3))

	if question_card:
		question_card.add_theme_stylebox_override(
			"panel",
			_make_style_box(
				Color(0.08, 0.13, 0.23, 0.92),
				accent.lightened(0.08),
				22,
				2,
				0.18,
				12,
				0,
				0,
				0,
				0
			)
		)

	if question_accent_bar:
		question_accent_bar.color = accent

	if question_kicker_label:
		question_kicker_label.add_theme_color_override("font_color", accent.lightened(0.2))

	if feedback_card:
		feedback_card.add_theme_stylebox_override(
			"panel",
			_make_style_box(
				Color(0.08, 0.12, 0.2, 0.9),
				accent.darkened(0.12),
				18,
				1,
				0.15,
				10,
				0,
				0,
				0,
				0
			)
		)

	_refresh_button_styles(accent)
	_apply_ods_chip_visuals()

func _refresh_button_styles(accent: Color) -> void:
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue
		_style_button(button, accent)
		_style_option_content(i, accent)

func _style_option_content(index: int, accent: Color) -> void:
	if index < 0 or index >= option_badge_panels.size():
		return

	var badge_panel: PanelContainer = option_badge_panels[index]
	var badge_label: Label = option_badge_labels[index]
	var option_text: Label = option_text_labels[index]
	var result_panel: PanelContainer = option_result_panels[index]
	var result_label: Label = option_result_labels[index]
	var badge_bg := accent.darkened(0.24)
	var badge_border := accent.lightened(0.08)

	if badge_panel:
		badge_panel.add_theme_stylebox_override(
			"panel",
			_make_style_box(badge_bg, badge_border, 14, 1, 0.14, 8, 0, 0, 0, 0)
		)
	if badge_label:
		badge_label.add_theme_color_override("font_color", _get_chip_font_color(accent))
	if option_text:
		option_text.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	if result_panel:
		result_panel.add_theme_stylebox_override(
			"panel",
			_make_style_box(Color(1.0, 1.0, 1.0, 0.08), Color(1.0, 1.0, 1.0, 0.14), 12, 1, 0.08, 4, 10, 10, 5, 5)
		)
	if result_label:
		result_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))

func _connect_buttons() -> void:
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue

		var callback: Callable = Callable(self, "_on_option_selected").bind(i)
		if not button.pressed.is_connected(callback):
			button.pressed.connect(callback)

func _style_panel() -> void:
	if question_label:
		question_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		question_label.add_theme_font_size_override("font_size", 30)
		question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if answer_label:
		answer_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
		answer_label.add_theme_font_size_override("font_size", 16)
	if feedback_continue_button:
		_style_continue_button(Color(0.28, 0.56, 0.92))

	_apply_panel_accent(DEFAULT_ODS_COLOR)

func _style_continue_button(base_color: Color) -> void:
	if feedback_continue_button == null:
		return

	var normal := _make_style_box(base_color.darkened(0.08), base_color.lightened(0.06), 14, 1, 0.14, 8, 16, 16, 8, 8)
	var hover := _make_style_box(base_color, base_color.lightened(0.12), 14, 1, 0.18, 10, 16, 16, 8, 8)
	var pressed := _make_style_box(base_color.darkened(0.16), base_color.darkened(0.02), 14, 1, 0.12, 6, 16, 16, 8, 8)

	feedback_continue_button.add_theme_stylebox_override("normal", normal)
	feedback_continue_button.add_theme_stylebox_override("hover", hover)
	feedback_continue_button.add_theme_stylebox_override("pressed", pressed)
	feedback_continue_button.add_theme_stylebox_override("focus", hover)
	feedback_continue_button.add_theme_stylebox_override("disabled", normal)
	feedback_continue_button.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	feedback_continue_button.add_theme_font_size_override("font_size", 15)

func _style_button(button: Button, accent: Color) -> void:
	var normal := _make_style_box(
		Color(0.11, 0.2, 0.34, 0.98),
		accent.lightened(0.02),
		18,
		2,
		0.18,
		10,
		20,
		20,
		10,
		10
	)
	normal.border_color.a = 0.48

	var hover := _make_style_box(
		Color(
			lerp(0.11, accent.r, 0.18),
			lerp(0.2, accent.g, 0.18),
			lerp(0.34, accent.b, 0.18),
			1.0
		),
		accent.lightened(0.18),
		18,
		2,
		0.22,
		12,
		20,
		20,
		10,
		10
	)

	var pressed := _make_style_box(
		Color(
			lerp(0.08, accent.r, 0.14),
			lerp(0.15, accent.g, 0.14),
			lerp(0.28, accent.b, 0.14),
			1.0
		),
		accent.darkened(0.08),
		18,
		2,
		0.18,
		8,
		20,
		20,
		10,
		10
	)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_stylebox_override("disabled", normal)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.text = ""

func _apply_feedback_card_style(base_color: Color) -> void:
	if feedback_card == null:
		return

	feedback_card.add_theme_stylebox_override(
		"panel",
		_make_style_box(
			base_color.darkened(0.42),
			base_color.lightened(0.08),
			18,
			1,
			0.16,
			10,
			0,
			0,
			0,
			0
		)
	)
	_style_continue_button(base_color)

func _normalize_feedback_text(value: String) -> String:
	return value.strip_edges().to_lower().replace("  ", " ")

func _strip_feedback_suffix_punctuation(value: String) -> String:
	var cleaned: String = value.strip_edges()
	while not cleaned.is_empty() and [".", ",", ";", ":", "!", "?"].has(cleaned.right(1)):
		cleaned = cleaned.left(cleaned.length() - 1).strip_edges()
	return cleaned

func _is_generated_answer_explanation(explanation: String, correct_text: String) -> bool:
	var clean_explanation: String = _normalize_feedback_text(explanation)
	var clean_correct_text: String = _strip_feedback_suffix_punctuation(_normalize_feedback_text(correct_text))
	if clean_explanation.is_empty() or clean_correct_text.is_empty():
		return false

	var generated_prefixes: Array[String] = [
		"la respuesta correcta es:",
		"respuesta correcta:"
	]
	for prefix in generated_prefixes:
		if clean_explanation.begins_with(prefix):
			var suffix: String = clean_explanation.trim_prefix(prefix).strip_edges()
			suffix = _strip_feedback_suffix_punctuation(suffix)
			if suffix == clean_correct_text:
				return true
	return false

func _build_feedback_lines(is_correct: bool, correct_text: String, explanation: String) -> Array[String]:
	var lines: Array[String] = []
	var trimmed_correct_text: String = correct_text.strip_edges()
	var trimmed_explanation: String = explanation.strip_edges()

	if is_correct:
		if not trimmed_explanation.is_empty() and not _is_generated_answer_explanation(trimmed_explanation, trimmed_correct_text):
			lines.append(trimmed_explanation)
		return lines

	if not trimmed_correct_text.is_empty():
		lines.append("Respuesta correcta: %s" % trimmed_correct_text)

	if not trimmed_explanation.is_empty() and not _is_generated_answer_explanation(trimmed_explanation, trimmed_correct_text):
		lines.append(trimmed_explanation)

	return lines

func _set_option_result_badge(index: int, text: String, base_color: Color) -> void:
	if index < 0 or index >= option_result_panels.size():
		return

	var result_panel: PanelContainer = option_result_panels[index]
	var result_label: Label = option_result_labels[index]
	if result_panel == null or result_label == null:
		return

	result_panel.visible = not text.is_empty()
	result_label.text = text
	if text.is_empty():
		return

	result_panel.add_theme_stylebox_override(
		"panel",
		_make_style_box(base_color.darkened(0.12), base_color.lightened(0.12), 12, 1, 0.08, 4, 10, 10, 5, 5)
	)
	result_label.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))

func _set_button_feedback(button: Button, base_color: Color) -> void:
	if button == null:
		return

	var style := _make_style_box(
		base_color.darkened(0.08),
		base_color.lightened(0.18),
		18,
		2,
		0.2,
		10,
		20,
		20,
		10,
		10
	)

	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)
	button.add_theme_stylebox_override("disabled", style)

	var index: int = option_buttons.find(button)
	if index >= 0 and index < option_badge_panels.size():
		option_badge_panels[index].add_theme_stylebox_override(
			"panel",
			_make_style_box(base_color.darkened(0.16), base_color.lightened(0.14), 14, 1, 0.1, 6, 0, 0, 0, 0)
		)
		option_badge_labels[index].add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		option_text_labels[index].add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))

func _reset_button_visuals() -> void:
	var accent := _get_current_ods_color()
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue
		button.modulate = Color(1.0, 1.0, 1.0, 1.0)
		button.scale = Vector2.ONE
		_style_button(button, accent)
		_style_option_content(i, accent)
		_set_option_result_badge(i, "", accent)

func show_question(question_data: Dictionary, player_index: int, ods_id: int) -> void:
	current_question_data = question_data.duplicate(true)
	current_player = player_index
	current_ods_id = ods_id

	var accent := _get_current_ods_color()
	_apply_panel_accent(accent)
	_reset_button_visuals()

	if ods_chip_label:
		var ods_title: String = str(current_question_data.get("ods_title", "")).strip_edges()
		if ods_title.is_empty():
			ods_chip_label.text = "Objetivo %02d" % ods_id
		else:
			ods_chip_label.text = ods_title
	if ods_chip_number_label:
		ods_chip_number_label.text = "%02d" % ods_id

	if player_chip_label:
		player_chip_label.text = "Jugador %d" % (player_index + 1)

	if question_kicker_label:
		question_kicker_label.text = "DESAFIO ODS %02d" % ods_id

	if status_chip_panel:
		status_chip_panel.visible = false

	if feedback_card:
		feedback_card.visible = false

	if answer_label:
		answer_label.text = ""
	if feedback_continue_button:
		feedback_continue_button.visible = false
		feedback_continue_button.disabled = false
	if feedback_continue_button:
		feedback_continue_button.visible = false
		feedback_continue_button.disabled = false

	question_label.text = str(current_question_data.get("q", ""))

	var options: Array = current_question_data.get("options", [])
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue

		if i < options.size():
			button.visible = true
			button.disabled = false
			option_text_labels[i].text = str(options[i])
			option_badge_labels[i].text = OPTION_LETTERS[i] if i < OPTION_LETTERS.size() else str(i + 1)
			button.tooltip_text = str(options[i])
		else:
			button.visible = false

	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	panel.scale = Vector2(0.97, 0.97)
	panel.pivot_offset = panel.size / 2.0
	panel.show()

	if question_card:
		question_card.modulate = Color(1.0, 1.0, 1.0, 0.0)

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.24)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if question_card:
		tween.tween_property(question_card, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.24).set_delay(0.04)

	for i in range(option_buttons.size()):
		var option_button: Button = option_buttons[i]
		if option_button == null or not option_button.visible:
			continue
		option_button.modulate = Color(1.0, 1.0, 1.0, 0.0)
		option_button.scale = Vector2(0.985, 0.985)
		var delay: float = 0.1 + (float(i) * 0.05)
		tween.tween_property(option_button, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.2).set_delay(delay)
		tween.tween_property(option_button, "scale", Vector2.ONE, 0.24).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_option_selected(option_index: int) -> void:
	if current_question_data.is_empty():
		return

	set_enabled(false)
	var correct_index: int = int(current_question_data.get("correct", -1))
	var is_correct: bool = option_index == correct_index
	var selected_text: String = ""
	if option_index >= 0 and option_index < option_text_labels.size():
		selected_text = option_text_labels[option_index].text

	var result_data: Dictionary = {
		"is_correct": is_correct,
		"selected_index": option_index,
		"correct_index": correct_index,
		"selected_text": selected_text,
		"correct_text": str(current_question_data.get("correct_text", "")),
		"explanation": str(current_question_data.get("explanation", "")),
		"ods_id": current_ods_id,
		"question": str(current_question_data.get("q", ""))
	}
	await _show_answer_feedback(option_index, correct_index, result_data)
	await hide_panel()
	answer_selected.emit(result_data)

func _show_answer_feedback(selected_index: int, correct_index: int, result_data: Dictionary) -> void:
	var has_correct: bool = correct_index >= 0 and correct_index < option_buttons.size()

	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null or not button.visible:
			continue

		if has_correct:
			if i == correct_index:
				_set_button_feedback(button, Color(0.18, 0.52, 0.3))
				if i == selected_index:
					_set_option_result_badge(i, "Correcta", Color(0.18, 0.52, 0.3))
			elif i == selected_index:
				_set_button_feedback(button, Color(0.62, 0.2, 0.22))
				_set_option_result_badge(i, "Incorrecta", Color(0.62, 0.2, 0.22))
			else:
				button.modulate = Color(1.0, 1.0, 1.0, 0.72)
		elif i == selected_index:
			_set_button_feedback(button, Color(0.62, 0.2, 0.22))
			_set_option_result_badge(i, "Incorrecta", Color(0.62, 0.2, 0.22))

	var is_correct: bool = result_data.get("is_correct", false)
	var status_title: String = "Correcta" if is_correct else "Incorrecta"
	var correct_text: String = str(result_data.get("correct_text", "")).strip_edges()
	var explanation: String = str(result_data.get("explanation", "")).strip_edges()
	var status_color: Color = Color(0.18, 0.52, 0.3) if is_correct else Color(0.62, 0.2, 0.22)

	if status_chip_panel and status_chip_label:
		status_chip_panel.visible = false

	if answer_label and feedback_card:
		var lines: Array[String] = _build_feedback_lines(is_correct, correct_text, explanation)
		answer_label.text = "\n".join(lines)
		if feedback_continue_button:
			feedback_continue_button.visible = not is_correct
			feedback_continue_button.disabled = false
		feedback_card.visible = not answer_label.text.is_empty() or (feedback_continue_button != null and feedback_continue_button.visible)
		if feedback_card.visible:
			_apply_feedback_card_style(status_color)

	if is_correct:
		await get_tree().create_timer(1.9).timeout
	elif feedback_continue_button and feedback_continue_button.visible:
		feedback_continue_button.grab_focus()
		await feedback_continue_button.pressed

func hide_panel() -> void:
	if panel == null or not panel.visible:
		_reset_panel()
		return

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.18)
	tween.tween_property(panel, "scale", Vector2(0.98, 0.98), 0.18)
	await tween.finished
	_reset_panel()

func _reset_panel() -> void:
	current_question_data.clear()
	current_player = 0
	current_ods_id = 0

	_apply_panel_accent(DEFAULT_ODS_COLOR)
	_reset_button_visuals()

	if panel:
		panel.hide()
		panel.scale = Vector2.ONE
		panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if question_card:
		question_card.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if status_chip_panel:
		status_chip_panel.visible = false

	if feedback_card:
		feedback_card.visible = false

	if answer_label:
		answer_label.text = ""

	if ods_chip_label:
		ods_chip_label.text = "ODS"
	if ods_chip_number_label:
		ods_chip_number_label.text = "00"

	if player_chip_label:
		player_chip_label.text = "Jugador 1"

	if question_kicker_label:
		question_kicker_label.text = "DESAFIO DEL TABLERO"

	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue
		button.tooltip_text = ""
		button.visible = true
		button.disabled = false
		if i < option_text_labels.size():
			option_text_labels[i].text = ""
		if i < option_badge_labels.size():
			option_badge_labels[i].text = OPTION_LETTERS[i] if i < OPTION_LETTERS.size() else str(i + 1)

func set_enabled(enabled: bool) -> void:
	for button in option_buttons:
		if button:
			button.disabled = not enabled
