# ============================================
# BUS DE EVENTOS GLOBAL (GameEvents)
# Implementa el patrón Observer (GOF) mediante
# un bus de eventos centralizado. Define señales
# globales del ciclo de juego que cualquier
# componente puede emitir o escuchar de forma
# independiente, eliminando el acoplamiento
# directo entre el controlador y la UI.
# ============================================
extends Node

func _ready() -> void:
	get_tree().set_quit_on_go_back(false)

# --- Señales del ciclo de juego ---

## Emitida cuando el juego se inicializa con la cantidad de jugadores.
signal game_initialized(player_count: int)

## Emitida al inicio de cada turno con el índice del jugador activo y su conteo de turnos.
signal turn_started(player_index: int, turn_count: int)

## Emitida cuando un jugador comienza a moverse por el tablero.
signal movement_started(player_index: int)

## Emitida cuando un jugador termina su movimiento en una casilla específica.
signal movement_finished(player_index: int, tile_index: int)

## Emitida cuando un jugador lanza el dado, con el valor obtenido.
signal dice_rolled(player_index: int, value: int)

## Emitida para habilitar o deshabilitar la interacción del jugador.
signal input_state_changed(enabled: bool)

## Emitida para solicitar la visualización de un mensaje de retroalimentación en la UI.
signal feedback_requested(text: String, color: Color)

## Emitida cuando un jugador cae en una casilla de quiz, con los datos de la pregunta.
signal quiz_requested(player_index: int, ods_id: int, question_data: Dictionary)

## Emitida cuando un jugador alcanza la casilla final y gana la partida.
signal victory(player_index: int, time: float, turns: int)

## Emitida cada frame para actualizar el cronómetro de la partida.
signal game_time_updated(time: float)

## Emitida cuando cambia el estado de pausa del juego.
signal pause_state_changed(paused: bool)
