# TODO detallado: Adaptación de GoGoals a Android
### Para entregar a un agente de IA de código (Claude Code, Cursor, etc.)

Cada punto trae: el problema exacto (archivo + línea), el código actual, el código de reemplazo listo para aplicar, y por qué. Todo fue verificado contra el código real del repo `rmc03/GoGoals-Board-Videogame` (rama por defecto) y contra la documentación/foros oficiales de Godot 4.6. Ningún punto de este documento se probó en un dispositivo real ni en el editor de Godot (no está disponible en el entorno donde se generó este análisis) — el agente debe compilar y probar cada cambio en un emulador/dispositivo Android antes de darlo por cerrado.

Orden de implementación recomendado: **1 → 2 → 3 → 4 → 5 → 6 → 7 → 8**.

---

## 1. [CRÍTICO] Exportar a Android: preset, firma, orientación

No existe ningún preset Android en `export_presets.cfg` (solo `Windows Desktop` y `Linux`). Pasos exactos en el editor de Godot 4.6:

1. **Project → Install Android Build Template…** (instala la plantilla Gradle en `/android`, ya está en `.gitignore`).
2. **Project → Export… → Add… → Android**.
3. En el preset nuevo:
   - **Gradle Build → Use Gradle Build**: activar (necesario para firmar release y controlar permisos).
   - **Architectures**: marcar `arm64-v8a` (obligatorio para Google Play) y opcionalmente `armeabi-v7a`.
   - **Package → Unique Name**: `com.<tu_dominio>.gogoals` (formato de package Android estándar, todo en minúsculas, sin guiones).
   - **Version → Code**: `1`, **Version → Name**: `1.0.0` (subir `Code` en cada release, `Name` es el que ve el usuario).
   - **Screen → Orientation**: `Landscape` (el tablero es panorámico, ver punto 1.1 abajo).
   - **Permissions**: no marcar ninguna (el juego es 100% local, sin red ni almacenamiento externo).
4. **Keystore de depuración**: Godot ya trae uno por defecto (`~/.android/debug.keystore`), no requiere acción.
5. **Keystore de release** (obligatorio para publicar en Play Store): generarlo con `keytool` (viene con el JDK):
   ```bash
   keytool -genkeypair -v -keystore release.keystore -alias gogoals_release -keyalg RSA -keysize 2048 -validity 10000
   ```
   Guarda `release.keystore` **fuera del repo** (no se debe commitear; contiene la firma de publicación). En el preset, en **Keystore → Release**, apunta al archivo y completa `Release User`/`Release Password` con el alias y la contraseña que usaste en el comando anterior.
   ⚠️ `export_presets.cfg` guarda esas credenciales en texto plano — no lo subas a un repo público tal cual quede configurado.

### 1.1 Orientación landscape también en `project.godot`
Godot requiere que la orientación coincida en el **preset de exportación** (paso 3 de arriba) y en **Project Settings**, o se ignora en el APK final. Añadir la línea marcada en `project.godot`:

```ini
[display]

window/size/viewport_width=1366
window/size/viewport_height=766
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
window/handheld/orientation="sensor_landscape"   # <-- añadir esta línea
```

`sensor_landscape` permite landscape normal e invertido según cómo el usuario sostenga el teléfono, sin permitir portrait. Alternativa más estricta: `"landscape"` (fija una sola orientación, no rota nunca).

---

## 2. [CRÍTICO] Botón "Atrás" del sistema Android

**Problema verificado:** toda la navegación por teclado escucha únicamente `KEY_ESCAPE`:
- `scripts/MainBoard.gd:149`
- `scripts/UI/Menu/MenuPrincipal.gd:84`
- `scripts/UI/Menu/ComoJugar.gd:32`

Android **no** envía `KEY_ESCAPE` al presionar "Atrás". Envía la notificación de motor `NOTIFICATION_WM_GO_BACK_REQUEST` al árbol de nodos. Por defecto (`quit_on_go_back = true`), si nadie la maneja, **cierra la app de inmediato**, sin importar en qué pantalla esté el jugador.

### 2.1 Desactivar el cierre automático
En `autoloads/GameEvents.gd` (o cualquier autoload que corra siempre), añadir en `_ready()`:

```gdscript
func _ready() -> void:
    get_tree().set_quit_on_go_back(false)
```

### 2.2 `scripts/MainBoard.gd` — manejar pausa/reanudar con Atrás
Reemplazar el bloque actual (líneas 148-151):

```gdscript
# ANTES
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _on_pause_requested()
        get_viewport().set_input_as_handled()
```

por:

```gdscript
# DESPUÉS
var _victory_shown: bool = false  # añadir esta variable junto a las demás vars del archivo

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _handle_back_request()
        get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _handle_back_request()

func _handle_back_request() -> void:
    # No togglear pausa si ya se está mostrando la pantalla de victoria
    if _victory_shown:
        return
    _on_pause_requested()
```

Y marcar `_victory_shown = true` al principio de `_on_victory()` (línea 183):

```gdscript
func _on_victory(_player_index: int, time: float, turns: int) -> void:
    _victory_shown = true
    _on_pause_state_changed(false)
    await get_tree().create_timer(1.5).timeout
    ...
```

*(Sin este guard, presionar "Atrás" en la pantalla de victoria reabriría el menú de pausa por debajo de `EndGameMenu`, algo confuso — este bug de UX ya existe hoy con ESCAPE en desktop; de paso se corrige.)*

### 2.3 `scripts/UI/Menu/MenuPrincipal.gd` — manejar modales con Atrás
Reemplazar el bloque actual (líneas 83-96):

```gdscript
# ANTES
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        if options_menu and options_menu.is_open():
            options_menu.hide_menu()
            get_viewport().set_input_as_handled()
        elif ventana_ranking.visible:
            ventana_ranking.visible = false
            get_viewport().set_input_as_handled()
        elif ventana_acerca_de.visible:
            ventana_acerca_de.visible = false
            get_viewport().set_input_as_handled()
        elif panel_seleccion.visible:
            _set_selection_visible(false)
            get_viewport().set_input_as_handled()
```

por:

```gdscript
# DESPUÉS
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _handle_back_request()
        get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _handle_back_request()

func _handle_back_request() -> void:
    if options_menu and options_menu.is_open():
        options_menu.hide_menu()
    elif ventana_ranking.visible:
        ventana_ranking.visible = false
    elif ventana_acerca_de.visible:
        ventana_acerca_de.visible = false
    elif panel_seleccion.visible:
        _set_selection_visible(false)
    # Si no hay ningún modal abierto: en el menú principal, "Atrás" no debe
    # hacer nada (no hay pantalla anterior a la que volver ni se debe cerrar
    # la app sola; Android ya permite salir con el launcher/gesto del sistema).
```

### 2.4 `scripts/UI/Menu/ComoJugar.gd` — volver al menú con Atrás
Este archivo **ya tiene** un `_notification()` (para `NOTIFICATION_RESIZED`), así que hay que añadir el caso nuevo con `match`/`if` adicional en vez de crear una segunda función `_notification` (GDScript no permite dos funciones con el mismo nombre). Reemplazar (líneas 27-34):

```gdscript
# ANTES
func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        call_deferred("_refresh_layout")

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _on_volver_pressed()
        get_viewport().set_input_as_handled()
```

por:

```gdscript
# DESPUÉS
func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        call_deferred("_refresh_layout")
    elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _on_volver_pressed()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        _on_volver_pressed()
        get_viewport().set_input_as_handled()
```

**Nota arquitectónica para el agente:** `NOTIFICATION_WM_GO_BACK_REQUEST` se propaga a *todos* los nodos del árbol que sobreescriben `_notification`, no solo al nodo "activo". Como `MainBoard`, `MenuPrincipal` y `ComoJugar` son escenas raíz mutuamente excluyentes (se reemplazan entre sí con `change_scene_to_file`, nunca coexisten), no hay colisión entre ellas. Solo hay que tener cuidado de **no** añadir además un `_notification` con este mismo caso dentro de `PauseMenu.gd`, `OptionsMenu.gd` o `QuizPanel.gd`, porque esos nodos sí coexisten como hijos de `MainBoard`/`MenuPrincipal` y duplicarían el manejo del evento.

---

## 3. [ALTO] `PauseMenu.gd` y `OptionsMenu.gd` no son responsive

**Problema verificado:** ambos construyen su UI con `Control.position`/`.size` absolutos en píxeles en vez de anchors o containers (`PauseMenu.gd:48,67,69,74,76,...`, `OptionsMenu.gd:46,65,67,72,...`). Solo el panel se recentra en resize; el contenido interno no se reacomoda. En un aspect ratio de teléfono muy distinto a 1366×766, el texto puede quedar apretado o el panel desproporcionado.

De paso, ambos archivos **duplican manualmente** la construcción de estilos de botón (`_build_button`) que ya existe centralizada en `scripts/Core/UIHelpers.gd` (`apply_button_styles`, `make_panel_style`) — se aprovecha este refactor para eliminar esa duplicación.

### 3.1 Reemplazo completo de `scripts/UI/Game/PauseMenu.gd`
Sustituir **todo el contenido** del archivo por este (conserva el 100% de la lógica de audio, teclado/gamepad y modo de pantalla; solo cambia cómo se construye y posiciona el panel):

```gdscript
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
```

📌 Nota: `_make_button()` ya **no** añade el botón como hijo de nada — cada llamador (`button_row.add_child(resume_button)`, `vbox.add_child(menu_button)`, etc. en `_build_menu()`) lo hace explícitamente. Eso es intencional: mantiene la función reutilizable sin acoplarla a un contenedor fijo.

### 3.2 Aplicar el mismo patrón a `scripts/UI/Menu/OptionsMenu.gd`
`OptionsMenu.gd` tiene una estructura casi idéntica a la de `PauseMenu.gd` (mismo problema de posiciones absolutas). Aplica exactamente el mismo patrón (`CenterContainer` → `PanelContainer` con `custom_minimum_size` dinámico → `MarginContainer` → `VBoxContainer` con filas `HBoxContainer`), con estas diferencias respecto al punto 3.1:

- Título: `"Opciones"`. Subtítulo: `"Ajusta el audio, la pantalla y los datos locales."`
- Usa `_add_slider_row(vbox, "Música")` y `_add_slider_row(vbox, "Efectos")` igual que en `PauseMenu`.
- La fila de modo de pantalla (`_add_display_mode_row`) también debe quedar detrás de `if not _is_mobile_platform():` (ver punto 6).
- Tiene **una fila de botones extra** que `PauseMenu` no tiene: `reset_audio_button` ("Restablecer audio") y `reset_records_button` ("Restablecer ranking", con su lógica de doble-confirmación en `_on_reset_records_pressed`/`_on_reset_records_timeout` — **esa lógica de estados no cambia, solo cómo se construyen/posicionan los botones**). Debe ir en su propio `HBoxContainer` (igual patrón que `button_row` de `PauseMenu`), y `close_button` ("Cerrar") debajo, ocupando todo el ancho — mismo patrón que `menu_button` en `PauseMenu`.
- Toda la lógica de negocio (`_on_reset_audio_pressed`, `_on_reset_records_pressed`, `_on_reset_records_timeout`, `_sync_slider_values`, `_on_display_mode_selected`, `_apply_window_mode`, `show_menu`, `hide_menu`, `is_open`, `reset_records_timer`) se mantiene **sin cambios**; solo se reemplaza `_build_menu`, `_add_slider_row`, `_add_display_mode_row`, `_build_button` y `_reposition_panel` (→ `_update_panel_size`) siguiendo el mismo patrón de 3.1.
- Recuerda quitar el `panel.size = Vector2(500, 460)` fijo original y usar las mismas constantes `PANEL_MIN_SIZE`/`PANEL_MAX_SIZE`/`PANEL_VIEWPORT_RATIO` (puedes copiar los mismos valores o ajustarlos un poco más anchos ya que Opciones tiene más filas).

---

## 4. [ALTO] Cámara del tablero y panel de quiz usan la resolución de diseño, no la real

**Problema verificado en dos sitios distintos:** ambos calculan límites/tamaños a partir de `ProjectSettings.get_setting("display/window/size/viewport_width"/"viewport_height")` (la resolución de **diseño**, 1366×766) en vez del tamaño real del viewport en tiempo de ejecución. Con `window/stretch/aspect="expand"` (ya configurado en `project.godot:34`), el viewport lógico real **sí cambia** de tamaño según el aspect ratio del dispositivo — por lo que estos cálculos ya son ligeramente incorrectos incluso en desktop al redimensionar la ventana, y serán visiblemente incorrectos en los múltiples aspect ratios de Android.

### 4.1 `scripts/MainBoard.gd` — límites de cámara (líneas 99-117)

```gdscript
# ANTES
func _create_camera() -> void:
    camera = Camera2D.new()
    camera.name = "JugadorCamera"
    camera.zoom = camera_zoom

    var viewport_w: int = ProjectSettings.get_setting("display/window/size/viewport_width", 1366)
    var viewport_h: int = ProjectSettings.get_setting("display/window/size/viewport_height", 766)
    camera.limit_left = 0
    camera.limit_top = 0
    camera.limit_right = viewport_w
    camera.limit_bottom = viewport_h

    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = camera_speed

    add_child(camera)
    camera.make_current()
```

```gdscript
# DESPUÉS
func _create_camera() -> void:
    camera = Camera2D.new()
    camera.name = "JugadorCamera"
    camera.zoom = camera_zoom

    _update_camera_limits()
    get_viewport().size_changed.connect(_update_camera_limits)

    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = camera_speed

    add_child(camera)
    camera.make_current()

func _update_camera_limits() -> void:
    if camera == null:
        return
    var visible_rect: Rect2 = get_viewport().get_visible_rect()
    camera.limit_left = 0
    camera.limit_top = 0
    camera.limit_right = int(visible_rect.size.x)
    camera.limit_bottom = int(visible_rect.size.y)
```

*(`_update_camera_limits` se separa en su propia función porque, aunque Android normalmente no redimensiona la ventana en pleno juego, sí puede pasar en modo multi-ventana/split-screen de algunos fabricantes, y en desktop el usuario puede redimensionar la ventana libremente.)*

### 4.2 `scripts/UI/Game/QuizPanel.gd` — límites del panel (líneas 56-65)

```gdscript
# ANTES
func _configure_panel_bounds() -> void:
    if panel == null:
        return
    var viewport_w: int = ProjectSettings.get_setting("display/window/size/viewport_width", 1366)
    var viewport_h: int = ProjectSettings.get_setting("display/window/size/viewport_height", 766)
    panel.offset_left = 92.0
    panel.offset_top = 74.0
    panel.offset_right = float(viewport_w) - 92.0
    panel.offset_bottom = float(viewport_h) - 78.0
```

```gdscript
# DESPUÉS
func _configure_panel_bounds() -> void:
    if panel == null:
        return
    # Se ancla a los 4 bordes (PRESET_FULL_RECT) y se usan offsets negativos
    # en right/bottom: así Godot recalcula el tamaño automáticamente en cada
    # resize/rotación sin necesidad de leer la resolución de diseño.
    panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = 92.0
    panel.offset_top = 74.0
    panel.offset_right = -92.0
    panel.offset_bottom = -78.0
```

Verificado contra la escena: el nodo `PanelQuiz` (`scenes/PantallaDeJuego.tscn:582`) no define anchors propios (quedan en 0 por defecto), por lo que hoy `offset_right`/`offset_bottom` actúan como coordenadas absolutas — de ahí el bug. Con `PRESET_FULL_RECT` los mismos offsets pasan a ser márgenes relativos a cada borde, que es lo que realmente se quería.

📌 Nota de pulido opcional: en un teléfono angosto, 92px de margen fijo pueden ser demasiado. Si al probar en dispositivo se ve muy apretado, cambiar `92.0` por algo como `clampf(panel.get_viewport_rect().size.x * 0.06, 24.0, 92.0)`.

---

## 5. [ALTO] HUD tapado por notch / cámara perforada / barra de gestos

**Problema verificado:** `scripts/UI/Game/GameHUD.gd:86-98` ancla el panel a `edge_margin = 18.0` píxeles fijos del borde superior derecho. En un teléfono con recorte de pantalla (notch, cámara perforada) o con la barra de gestos de Android, el HUD puede quedar parcialmente tapado o pegado al borde.

Reemplazar (líneas 85-100):

```gdscript
# ANTES
func _build_hud() -> void:
    var edge_margin := 18.0
    var panel_width := 310.0

    hud_panel = PanelContainer.new()
    hud_panel.anchor_left = 1.0
    hud_panel.anchor_right = 1.0
    hud_panel.anchor_top = 0.0
    hud_panel.anchor_bottom = 0.0
    hud_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    hud_panel.offset_left = -(panel_width + edge_margin)
    hud_panel.offset_top = edge_margin
    hud_panel.offset_right = -edge_margin
    _apply_panel_style(hud_panel, PANEL_BG, _current_border_color)
    hud_host.add_child(hud_panel)
```

```gdscript
# DESPUÉS
func _build_hud() -> void:
    var safe_margins := _get_safe_edge_margins()
    var edge_margin_x := safe_margins.x
    var edge_margin_y := safe_margins.y
    var panel_width := 310.0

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
```

*(Patrón de conversión `screen → viewport` verificado contra un ejemplo publicado en el foro oficial de Godot para manejar notch/safe-area con `get_final_transform()`/`affine_inverse()`; aquí se adapta a solo los bordes superior y derecho, que son los que usa este HUD.)*

---

## 6. [ALTO] Ocultar "Salir" y el selector "Pantalla" en Android

Ya cubierto parcialmente en el punto 3 (el selector de pantalla). Falta el botón "Salir" del menú principal.

En `scripts/UI/Menu/MenuPrincipal.gd`, dentro de `_ready()` (después de la línea 66, `_style_menu()`), añadir:

```gdscript
func _ready() -> void:
    btn_jugar.pressed.connect(_on_jugar_pressed)
    btn_ranking.pressed.connect(_on_ranking_pressed)
    btn_salir.pressed.connect(_on_salir_pressed)
    btn_como_jugar.pressed.connect(_on_como_jugar_pressed)
    btn_options.pressed.connect(_on_options_pressed)
    # ... (resto de conexiones sin cambios) ...

    _style_menu()
    _apply_platform_visibility()   # <-- añadir esta línea
    _create_options_menu()
    # ... resto sin cambios ...

func _apply_platform_visibility() -> void:
    if OS.get_name() == "Android" or OS.get_name() == "iOS":
        btn_salir.visible = false
```

*(Google desaconseja explícitamente un botón de "salir" manual en apps Android — el sistema ya gestiona el cierre de apps. `_style_menu()` sigue aplicando el estilo del botón antes de ocultarlo, lo cual no tiene costo real y evita reordenar ese método.)*

---

## 7. [MEDIO] Checklist de tamaños táctiles

Ya resuelto para los sliders/botones de Pausa y Opciones en el punto 3 (`custom_minimum_size.y = 48` en sliders/botones, `44` en el `OptionButton`). Verificar además, al probar en dispositivo:

- [ ] Botones de respuesta del quiz (`btn_op_1/2/3` en `MainBoard.gd`, estilizados dentro de `QuizPanel.gd`) — confirmar que su alto renderizado en pantalla no baje de ~48px lógicos equivalentes.
- [ ] Botón "Cerrar" de `VentanaRanking` / `VentanaAcercaDe` en `MenuPrincipal.gd` (`_style_close_button`) — mismo criterio.
- [ ] Botones de selección de jugadores (`btn_1p`..`btn_4p`) ya miden `custom_minimum_size = Vector2(0, 118)` (`MenuPrincipal.gd:670`) — de sobra, no requieren cambio.

Regla general: cualquier `Control` pulsable debe tener `custom_minimum_size.y >= 48` (equivalente aproximado al mínimo de 48dp recomendado por Android/Material Design), o estar dentro de un contenedor que le garantice ese alto.

---

## 8. [MEDIO] Sombra del jugador generada por pixel en runtime

**Problema verificado:** `scripts/Entities/Player.gd:57-78` (`_create_shadow()`) crea una `Image` de 64×64 y escribe cada uno de los 4096 píxeles a mano con `img.set_pixel()`, calculando distancia al centro — una vez por cada jugador instanciado (hasta 4), en cada `_ready()`, incluido cada `reload_current_scene()` al reiniciar. Es barato pero innecesario, y suma trabajo de CPU en gama baja.

Reemplazar (líneas 57-78) usando `GradientTexture2D` (no requiere generar ni empaquetar ningún archivo `.png` nuevo — se define en código una sola vez y Godot cachea el resultado):

```gdscript
# ANTES
func _create_shadow() -> void:
    var shadow := Sprite2D.new()
    shadow.name = "Shadow"
    shadow.z_index = -1
    shadow.position = Vector2(0, 14)
    shadow.scale = Vector2(0.8, 0.35)
    shadow.modulate = Color(0, 0, 0, 0.5)

    var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    var center := Vector2(32, 32)
    var radius := 30.0
    for x in range(64):
        for y in range(64):
            var dist := Vector2(x, y).distance_to(center)
            var alpha := clampf(1.0 - (dist / radius), 0.0, 1.0)
            alpha = alpha * alpha
            img.set_pixel(x, y, Color(1, 1, 1, alpha))
    var tex := ImageTexture.create_from_image(img)
    shadow.texture = tex
    add_child(shadow)
    move_child(shadow, 0)
```

```gdscript
# DESPUÉS
static var _shadow_texture: GradientTexture2D

static func _get_shadow_texture() -> GradientTexture2D:
    if _shadow_texture == null:
        var gradient := Gradient.new()
        gradient.set_color(0, Color(1, 1, 1, 1))
        gradient.set_color(1, Color(1, 1, 1, 0))
        var tex := GradientTexture2D.new()
        tex.gradient = gradient
        tex.width = 64
        tex.height = 64
        tex.fill = GradientTexture2D.FILL_RADIAL
        tex.fill_from = Vector2(0.5, 0.5)
        tex.fill_to = Vector2(1.0, 0.5)
        _shadow_texture = tex
    return _shadow_texture

func _create_shadow() -> void:
    var shadow := Sprite2D.new()
    shadow.name = "Shadow"
    shadow.z_index = -1
    shadow.position = Vector2(0, 14)
    shadow.scale = Vector2(0.8, 0.35)
    shadow.modulate = Color(0, 0, 0, 0.5)
    shadow.texture = PlayerEntity._get_shadow_texture()
    add_child(shadow)
    move_child(shadow, 0)
```

⚠️ **Verificación visual pendiente del agente:** el degradado radial de `GradientTexture2D` (lineal de alpha 1→0) no es matemáticamente idéntico al del código original (que aplica `alpha = alpha * alpha`, un falloff cuadrático más suave en el centro y más abrupto en el borde). Al implementar, comparar visualmente ambas sombras en el editor; si se nota diferencia, ajustar añadiendo más paradas al `Gradient` (por ejemplo `gradient.add_point(0.7, Color(1,1,1,0.45))`) hasta aproximar la curva original.

---

## 9. [BAJO] Legibilidad de fuentes pequeñas

Revisar en dispositivo (no es un cambio de código a ciegas, sino algo a evaluar con la app corriendo): el chip `"Tirada #0"` y otros textos pequeños del HUD (`GameHUD.gd`, tamaños de fuente 13-16px en `_create_info_chip`, `timer_caption`, etc.) en una pantalla de gama baja de densidad alta. Si se ven demasiado pequeños, subir esos `add_theme_font_size_override` en 2-3px como primer ajuste — no hay una fórmula fija aquí, depende de cómo se vea en el dispositivo de prueba real.

---

## Checklist final antes de dar por cerrada la adaptación

- [ ] Compila y corre en al menos un emulador/dispositivo Android real (no solo en el editor de escritorio).
- [ ] Probar el botón "Atrás" del sistema en: menú principal (sin modal abierto → no debe pasar nada / no debe cerrar la app sola), con Opciones/Ranking/Acerca de/selección de jugadores abiertos (debe cerrar el modal), durante la partida (debe abrir/cerrar pausa), y en la pantalla de victoria (no debe abrir pausa).
- [ ] Probar en al menos 2 relaciones de aspecto de teléfono distintas (ej. 19.5:9 y 20:9) y, si hay tablets disponibles, una tableta en landscape.
- [ ] Confirmar que el HUD y el panel de quiz no quedan cortados ni tapados por notch/cámara perforada/barra de gestos en un dispositivo que las tenga.
- [ ] Confirmar que "Salir" y el selector de "Pantalla" no aparecen en la build Android.
- [ ] Firmar y generar un AAB/APK de release con el keystore de release (punto 1) antes de subir a Google Play.
