# ============================================
# MENÚ DE PAUSA (PauseMenuUI)
# Componente de interfaz que permite pausar la
# partida, ajustar volumen de música y efectos,
# cambiar el modo de pantalla, y navegar a
# reiniciar o al menú principal.
# ============================================
extends Node
class_name PauseMenuUI

signal resume_requested()
signal restart_requested()
signal menu_requested()

var host: CanvasLayer
var root: Control
var overlay: ColorRect
var panel: PanelContainer
var music_slider: HSlider
var sfx_slider: HSlider
var music_value_label: Label
var sfx_value_label: Label
var resume_button: Button
var restart_button: Button
var menu_button: Button
var display_mode_option: OptionButton
var use_keyboard_navigation: bool = false
var interactive_controls: Array[Control] = []

const PANEL_MIN_SIZE := Vector2(320, 340)
const PANEL_MAX_SIZE := Vector2(460, 420)
const PANEL_VIEWPORT_RATIO := Vector2(0.86, 0.86)
const MOBILE_PLATFORMS := ["Android", "iOS"]

func setup(target_host: CanvasLayer) -> void:
	host = target_host
	_build_menu()
	hide_menu()

func _is_mobile_platform() -> bool:
	return OS.get_name() in MOBILE_PLATFORMS

func _build_menu() -> void:
	root = Control.new()
	root.name = "PauseMenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)

	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.01, 0.02, 0.05, 0.62)
	root.add_child(overlay)

	var center := CenterContainer.new()
	center.name = "PauseMenuCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = PANEL_MIN_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var panel_style: StyleBoxFlat = UIHelpers.make_panel_style(
		Color(0.07, 0.1, 0.16, 0.96),
		Color(0.35, 0.6, 1.0, 0.55),
		22, 2, 12, Color(0, 0, 0, 0.45)
	)
	panel.add_theme_stylebox_override("panel", panel_style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title_label := Label.new()
	title_label.text = "Juego en pausa"
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	vbox.add_child(title_label)

	var subtitle_label := Label.new()
	subtitle_label.text = "Ajusta el audio o continúa la partida."
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.add_theme_font_size_override("font_size", 16)
	subtitle_label.add_theme_color_override("font_color", Color(0.7, 0.78, 0.9))
	vbox.add_child(subtitle_label)

	var music_row := _add_slider_row(vbox, "Música")
	music_slider = music_row["slider"]
	music_value_label = music_row["value_label"]
	music_slider.value_changed.connect(_on_music_slider_changed)

	var sfx_row := _add_slider_row(vbox, "Efectos")
	sfx_slider = sfx_row["slider"]
	sfx_value_label = sfx_row["value_label"]
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)

	# El selector de modo de pantalla (Completa/Ventana/Sin bordes) no
	# tiene sentido en móvil: Android/iOS no tienen gestión de ventanas.
	if not _is_mobile_platform():
		_add_display_mode_row(vbox)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 12)
	vbox.add_child(button_row)

	resume_button = _make_button("Continuar", Color(0.16, 0.45, 0.84))
	resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(resume_button)

	restart_button = _make_button("Reiniciar", Color(0.18, 0.32, 0.58))
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(restart_button)

	menu_button = _make_button("Menú principal", Color(0.32, 0.18, 0.24))
	vbox.add_child(menu_button)

	resume_button.pressed.connect(func(): resume_requested.emit())
	restart_button.pressed.connect(func(): restart_requested.emit())
	menu_button.pressed.connect(func(): menu_requested.emit())

	root.resized.connect(_update_panel_size)
	_update_panel_size()
	_sync_slider_values()
	_register_interactive_controls()
	_apply_navigation_mode()

func _add_slider_row(parent: VBoxContainer, label_text: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var row_label := Label.new()
	row_label.text = label_text
	row_label.custom_minimum_size = Vector2(78, 0)
	row_label.add_theme_font_size_override("font_size", 18)
	row_label.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0))
	row.add_child(row_label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 48)  # alto táctil mínimo (~48dp)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 16)
	value_label.add_theme_color_override("font_color", Color(0.7, 0.86, 1.0))
	row.add_child(value_label)

	return {"slider": slider, "value_label": value_label}

func _add_display_mode_row(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var row_label := Label.new()
	row_label.text = "Pantalla"
	row_label.custom_minimum_size = Vector2(78, 0)
	row_label.add_theme_font_size_override("font_size", 18)
	row_label.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0))
	row.add_child(row_label)

	display_mode_option = OptionButton.new()
	display_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_mode_option.custom_minimum_size = Vector2(0, 44)
	display_mode_option.add_item("Pantalla completa", 0)
	display_mode_option.add_item("Ventana", 1)
	display_mode_option.add_item("Sin bordes", 2)
	_sync_display_mode()
	display_mode_option.item_selected.connect(_on_display_mode_selected)
	row.add_child(display_mode_option)

func _make_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)  # alto táctil mínimo (~48dp)
	UIHelpers.apply_button_styles(button, color, 12, 18, Color.WHITE)
	return button

func _sync_display_mode() -> void:
	if display_mode_option == null:
		return
	var window: Window = get_window()
	if window == null:
		window = get_tree().get_root()
	display_mode_option.selected = UIHelpers.get_current_display_mode_index(window)

func _on_display_mode_selected(index: int) -> void:
	var config: Dictionary = UIHelpers.resolve_display_mode_selection(index)
	call_deferred("_apply_window_mode", config["target_mode"], config["borderless"], config["maximize"])

func _apply_window_mode(target_mode: int, borderless: bool, maximize: bool) -> void:
	var window: Window = get_window()
	if window == null:
		window = get_tree().get_root()
	UIHelpers.apply_window_mode(window, target_mode, borderless, maximize)

func _register_interactive_controls() -> void:
	interactive_controls = [
		music_slider,
		sfx_slider,
		display_mode_option,
		resume_button,
		restart_button,
		menu_button
	]

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_keyboard_navigation(false)
	elif event is InputEventMouseButton and event.pressed:
		_set_keyboard_navigation(false)
	elif event is InputEventKey and event.pressed and not event.echo:
		_set_keyboard_navigation(true)
	elif event is InputEventJoypadButton and event.pressed:
		_set_keyboard_navigation(true)

func _set_keyboard_navigation(enabled: bool) -> void:
	if use_keyboard_navigation == enabled:
		return
	use_keyboard_navigation = enabled
	_apply_navigation_mode()
	if not root or not root.visible:
		return
	if use_keyboard_navigation:
		if not _menu_has_focus() and resume_button:
			resume_button.grab_focus()
	else:
		get_viewport().gui_release_focus()

func _apply_navigation_mode() -> void:
	var focus_mode := Control.FOCUS_ALL if use_keyboard_navigation else Control.FOCUS_NONE
	for control in interactive_controls:
		if control:
			control.focus_mode = focus_mode

func _menu_has_focus() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return focus_owner != null and root != null and root.is_ancestor_of(focus_owner)

func _update_panel_size() -> void:
	if panel == null or root == null:
		return
	var viewport_size: Vector2 = root.get_viewport_rect().size
	panel.custom_minimum_size = Vector2(
		clampf(viewport_size.x * PANEL_VIEWPORT_RATIO.x, PANEL_MIN_SIZE.x, PANEL_MAX_SIZE.x),
		clampf(viewport_size.y * PANEL_VIEWPORT_RATIO.y, PANEL_MIN_SIZE.y, PANEL_MAX_SIZE.y)
	)

func _sync_slider_values() -> void:
	if music_slider:
		music_slider.value = UIHelpers.db_to_percent(AudioManager.get_music_volume(), Constants.MUSIC_VOLUME_MIN, Constants.MUSIC_VOLUME_MAX)
		_update_value_label(music_value_label, music_slider.value)
	if sfx_slider:
		sfx_slider.value = UIHelpers.db_to_percent(AudioManager.get_sfx_volume(), Constants.SFX_VOLUME_MIN, Constants.SFX_VOLUME_MAX)
		_update_value_label(sfx_value_label, sfx_slider.value)

func _update_value_label(label: Label, value_percent: float) -> void:
	if label:
		label.text = "%d%%" % int(round(value_percent))

func _on_music_slider_changed(value: float) -> void:
	_update_value_label(music_value_label, value)
	AudioManager.set_music_volume(UIHelpers.percent_to_db(value, Constants.MUSIC_VOLUME_MIN, Constants.MUSIC_VOLUME_MAX))

func _on_sfx_slider_changed(value: float) -> void:
	_update_value_label(sfx_value_label, value)
	AudioManager.set_sfx_volume(UIHelpers.percent_to_db(value, Constants.SFX_VOLUME_MIN, Constants.SFX_VOLUME_MAX))

func show_menu() -> void:
	if root == null:
		return
	_sync_slider_values()
	_sync_display_mode()
	root.show()
	_apply_navigation_mode()
	if use_keyboard_navigation and resume_button:
		resume_button.grab_focus()
	else:
		get_viewport().gui_release_focus()

func hide_menu() -> void:
	if root:
		get_viewport().gui_release_focus()
		root.hide()

func is_open() -> bool:
	return root != null and root.visible
