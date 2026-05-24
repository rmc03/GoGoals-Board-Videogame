# ============================================
# PANEL DE QUIZ (QuizPanelUI)
# Componente de interfaz que presenta las preguntas
# sobre los Objetivos de Desarrollo Sostenible (ODS).
# Muestra opciones de respuesta, retroalimentación
# visual y emite el resultado al bus de eventos.
# ============================================
extends Node
class_name QuizPanelUI

var panel: Panel
var question_label: Label
var option_buttons: Array[Button] = []
var current_question_data: Dictionary = {}
var current_player: int = 0
var current_ods_id: int = 0
var ods_chip_label: Label
var player_chip_label: Label
var status_chip_panel: PanelContainer
var status_chip_label: Label
var answer_label: Label

signal answer_selected(answer_result: Dictionary)

func setup(target_panel: Panel, target_label: Label, buttons: Array[Button]) -> void:
	panel = target_panel
	question_label = target_label
	option_buttons = buttons

	_ensure_layout()
	_style_panel()
	_connect_buttons()
	_reset_panel()

func _ensure_layout() -> void:
	if panel == null or question_label == null:
		return

	if panel.get_node_or_null("QuizLayout") != null:
		return

	var layout := MarginContainer.new()
	layout.name = "QuizLayout"
	layout.anchor_right = 1.0
	layout.anchor_bottom = 1.0
	layout.offset_left = 40.0
	layout.offset_top = 30.0
	layout.offset_right = -40.0
	layout.offset_bottom = -30.0
	panel.add_child(layout)

	var vbox := VBoxContainer.new()
	vbox.name = "QuizVBox"
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	vbox.offset_left = 0.0
	vbox.offset_top = 0.0
	vbox.offset_right = 0.0
	vbox.offset_bottom = 0.0
	vbox.add_theme_constant_override("separation", 18)
	layout.add_child(vbox)

	var header := HBoxContainer.new()
	header.name = "QuizHeader"
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var ods_chip_data := _create_chip("ODS 00", Color(0.12, 0.2, 0.35), Color(0.35, 0.6, 1.0), Color(0.9, 0.95, 1.0))
	header.add_child(ods_chip_data["panel"])
	ods_chip_label = ods_chip_data["label"]

	var player_chip_data := _create_chip("Jugador 1", Color(0.16, 0.24, 0.18), Color(0.4, 0.9, 0.6), Color(0.9, 1.0, 0.92))
	header.add_child(player_chip_data["panel"])
	player_chip_label = player_chip_data["label"]

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var status_chip_data := _create_chip("Respuesta", Color(0.2, 0.2, 0.2), Color(0.4, 0.4, 0.4), Color(1.0, 1.0, 1.0))
	status_chip_panel = status_chip_data["panel"]
	status_chip_label = status_chip_data["label"]
	status_chip_panel.visible = false
	header.add_child(status_chip_panel)

	var divider := ColorRect.new()
	divider.color = Color(1, 1, 1, 0.08)
	divider.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(divider)

	question_label.reparent(vbox)
	question_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	question_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	question_label.clip_text = true

	answer_label = Label.new()
	answer_label.text = ""
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.clip_text = true
	answer_label.visible = false
	vbox.add_child(answer_label)

	for button in option_buttons:
		if button == null:
			continue
		button.reparent(vbox)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _create_chip(text: String, bg: Color, border: Color, font_color: Color) -> Dictionary:
	var panel_chip := PanelContainer.new()
	panel_chip.custom_minimum_size = Vector2(0, 0)

	var chip_style: StyleBoxFlat = StyleBoxFlat.new()
	chip_style.bg_color = bg
	chip_style.corner_radius_top_left = 10
	chip_style.corner_radius_top_right = 10
	chip_style.corner_radius_bottom_left = 10
	chip_style.corner_radius_bottom_right = 10
	chip_style.border_width_left = 1
	chip_style.border_width_right = 1
	chip_style.border_width_top = 1
	chip_style.border_width_bottom = 1
	chip_style.border_color = border
	chip_style.content_margin_left = 10
	chip_style.content_margin_right = 10
	chip_style.content_margin_top = 4
	chip_style.content_margin_bottom = 4
	panel_chip.add_theme_stylebox_override("panel", chip_style)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", font_color)
	panel_chip.add_child(label)

	return {"panel": panel_chip, "label": label}

func _apply_chip_style(panel_chip: PanelContainer, bg: Color, border: Color) -> void:
	if panel_chip == null:
		return
	var chip_style: StyleBoxFlat = StyleBoxFlat.new()
	chip_style.bg_color = bg
	chip_style.corner_radius_top_left = 10
	chip_style.corner_radius_top_right = 10
	chip_style.corner_radius_bottom_left = 10
	chip_style.corner_radius_bottom_right = 10
	chip_style.border_width_left = 1
	chip_style.border_width_right = 1
	chip_style.border_width_top = 1
	chip_style.border_width_bottom = 1
	chip_style.border_color = border
	chip_style.content_margin_left = 10
	chip_style.content_margin_right = 10
	chip_style.content_margin_top = 4
	chip_style.content_margin_bottom = 4
	panel_chip.add_theme_stylebox_override("panel", chip_style)

func _connect_buttons() -> void:
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue

		var callback: Callable = Callable(self, "_on_option_selected").bind(i)
		if not button.pressed.is_connected(callback):
			button.pressed.connect(callback)

func _style_panel() -> void:
	var quiz_style: StyleBoxFlat = StyleBoxFlat.new()
	quiz_style.bg_color = Color(0.06, 0.1, 0.2, 0.96)
	quiz_style.corner_radius_top_left = 20
	quiz_style.corner_radius_top_right = 20
	quiz_style.corner_radius_bottom_left = 20
	quiz_style.corner_radius_bottom_right = 20
	quiz_style.border_width_left = 3
	quiz_style.border_width_right = 3
	quiz_style.border_width_top = 3
	quiz_style.border_width_bottom = 3
	quiz_style.border_color = Color(0.3, 0.7, 1.0, 0.7)
	quiz_style.shadow_color = Color(0, 0, 0, 0.7)
	quiz_style.shadow_size = 15
	panel.add_theme_stylebox_override("panel", quiz_style)

	question_label.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	question_label.add_theme_font_size_override("font_size", 24)
	question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if answer_label:
		answer_label.add_theme_color_override("font_color", Color(0.82, 0.9, 1.0))
		answer_label.add_theme_font_size_override("font_size", 16)

	for button in option_buttons:
		if button:
			_style_button(button)

func _style_button(button: Button) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.25, 0.45)
	normal.corner_radius_top_left = 10
	normal.corner_radius_top_right = 10
	normal.corner_radius_bottom_left = 10
	normal.corner_radius_bottom_right = 10
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.border_color = Color(0.3, 0.5, 0.8, 0.5)
	normal.content_margin_left = 15
	normal.content_margin_right = 15
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.18, 0.4, 0.7)
	hover.border_color = Color(0.4, 0.7, 1.0, 0.9)

	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color(0.08, 0.2, 0.4)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 0.85))

func _set_button_feedback(button: Button, base_color: Color) -> void:
	if button == null:
		return

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = base_color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = base_color.lightened(0.18)
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("disabled", style)
	button.add_theme_color_override("font_disabled_color", Color(0.98, 0.98, 1.0))

func _reset_button_visuals() -> void:
	for button in option_buttons:
		if button:
			button.modulate = Color.WHITE
			_style_button(button)

func show_question(question_data: Dictionary, player_index: int, ods_id: int) -> void:
	current_question_data = question_data.duplicate(true)
	current_player = player_index
	current_ods_id = ods_id
	_reset_button_visuals()

	if ods_chip_label:
		var ods_title: String = str(current_question_data.get("ods_title", "")).strip_edges()
		if ods_title.is_empty():
			ods_chip_label.text = "ODS %02d" % ods_id
		else:
			ods_chip_label.text = "ODS %02d: %s" % [ods_id, ods_title]
	if player_chip_label:
		player_chip_label.text = "Jugador %d" % (player_index + 1)
	if status_chip_panel:
		status_chip_panel.visible = false
	if answer_label:
		answer_label.text = ""
		answer_label.visible = false

	question_label.text = str(current_question_data.get("q", ""))

	var options: Array = current_question_data.get("options", [])
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if button == null:
			continue

		if i < options.size():
			button.text = "%s)  %s" % [["A", "B", "C"][i], options[i]]
			button.visible = true
			button.disabled = false
		else:
			button.visible = false

	panel.modulate = Color(1, 1, 1, 0)
	panel.scale = Vector2(0.9, 0.9)
	panel.pivot_offset = panel.size / 2.0
	panel.show()

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate", Color(1, 1, 1, 1), 0.3)
	tween.tween_property(panel, "scale", Vector2(1, 1), 0.3).set_trans(Tween.TRANS_BACK)

	for button in option_buttons:
		if button and button.visible:
			button.grab_focus()
			break

func _on_option_selected(option_index: int) -> void:
	if current_question_data.is_empty():
		return

	set_enabled(false)
	var correct_index: int = int(current_question_data.get("correct", -1))
	var is_correct: bool = option_index == correct_index
	var result_data: Dictionary = {
		"is_correct": is_correct,
		"selected_index": option_index,
		"correct_index": correct_index,
		"selected_text": option_buttons[option_index].text if option_index < option_buttons.size() else "",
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
				_set_button_feedback(button, Color(0.18, 0.48, 0.26))
			else:
				_set_button_feedback(button, Color(0.55, 0.18, 0.2))
		elif i == selected_index:
			_set_button_feedback(button, Color(0.55, 0.18, 0.2))

	var is_correct: bool = result_data.get("is_correct", false)
	var status_title: String = "Correcta" if is_correct else "Incorrecta"
	var correct_text: String = str(result_data.get("correct_text", ""))
	var explanation: String = str(result_data.get("explanation", "")).strip_edges()

	if status_chip_panel and status_chip_label:
		status_chip_panel.visible = true
		status_chip_label.text = "Respuesta " + status_title
		var status_color: Color = Color(0.18, 0.48, 0.26) if is_correct else Color(0.55, 0.18, 0.2)
		_apply_chip_style(status_chip_panel, status_color.darkened(0.2), status_color)

	if answer_label:
		var lines: Array[String] = []
		if not correct_text.is_empty():
			lines.append("Correcta: %s" % correct_text)
		if not explanation.is_empty():
			lines.append(explanation)
		answer_label.text = "\n".join(lines)
		answer_label.visible = not answer_label.text.is_empty()

	await get_tree().create_timer(1.8).timeout

func hide_panel() -> void:
	if panel == null or not panel.visible:
		_reset_panel()
		return

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate", Color(1, 1, 1, 0), 0.2)
	tween.tween_property(panel, "scale", Vector2(0.95, 0.95), 0.2)
	await tween.finished
	_reset_panel()

func _reset_panel() -> void:
	current_question_data.clear()
	current_player = 0
	current_ods_id = 0
	_reset_button_visuals()
	if panel:
		panel.hide()
		panel.scale = Vector2.ONE
		panel.modulate = Color.WHITE
	if status_chip_panel:
		status_chip_panel.visible = false
	if answer_label:
		answer_label.text = ""
		answer_label.visible = false

func set_enabled(enabled: bool) -> void:
	for button in option_buttons:
		if button:
			button.disabled = not enabled
