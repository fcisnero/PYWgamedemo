extends Node2D
## La Dama Tapada - Demo PyWeekend
## Juego RPG de prueba (Godot 4.3+, GDScript) para simular el proceso del
## PyWeekend 19: exportación web, GitHub Pages, release y votación en Instagram.
##
## Todo se dibuja con código (sin sprites) para que el proyecto sea liviano.
## Controles: flechas o WASD para moverse, E / Espacio / Enter para interactuar.

enum State { TITLE, PLAYING, DIALOG, CHOICE, ENDING, CREDITS }

const SCREEN := Vector2(960, 540)
const SPEED := 190.0
const STREET_TOP := 285.0
const STREET_BOTTOM := 515.0
const DARK_LIMIT_X := 720.0      # sin los 3 faroles encendidos no se puede avanzar más
const TALK_DISTANCE := 70.0

const C_SKY := Color("#2B1055")
const C_VIOLET := Color("#7138B6")
const C_YELLOW := Color("#FFD32A")
const C_BLUE := Color("#169DF2")
const C_ORANGE := Color("#FF9633")
const C_CREAM := Color("#FFF0CE")

var state: State = State.TITLE
var player_pos := Vector2(70, 420)
var npc_pos := Vector2(190, 330)
var dama_pos := Vector2(860, 400)
var lamps: Array[Dictionary] = [
	{"pos": Vector2(330, 300), "lit": false},
	{"pos": Vector2(500, 300), "lit": false},
	{"pos": Vector2(660, 300), "lit": false},
]
var talked_to_npc := false
var dialog_lines: PackedStringArray = []
var dialog_index := 0
var dialog_next := ""            # qué pasa al terminar el diálogo
var elapsed := 0.0
var hint_timer := 0.0

# Interfaz (se crea por código en _ready)
var ui: CanvasLayer
var title_screen: Control
var hud_label: Label
var dialog_panel: PanelContainer
var dialog_label: Label
var choice_panel: PanelContainer
var end_screen: Control
var end_title: Label
var end_text: Label
var end_button: Button


func _ready() -> void:
	_build_ui()
	_show_title()


# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	elapsed += delta
	hint_timer = maxf(hint_timer - delta, 0.0)
	if state == State.PLAYING:
		_move_player(delta)
		_update_hud()
	queue_redraw()


func _move_player(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if Input.is_physical_key_pressed(KEY_W): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.y += 1
	if dir.length() > 1.0:
		dir = dir.normalized()
	player_pos += dir * SPEED * delta
	var max_x := SCREEN.x - 30.0
	if _lit_count() < lamps.size():
		max_x = DARK_LIMIT_X
		if player_pos.x > DARK_LIMIT_X - 2.0 and hint_timer == 0.0:
			hint_timer = 3.0
	player_pos.x = clampf(player_pos.x, 25.0, max_x)
	player_pos.y = clampf(player_pos.y, STREET_TOP + 10.0, STREET_BOTTOM)


func _unhandled_input(event: InputEvent) -> void:
	var interact := event.is_action_pressed("ui_accept")
	var key := event as InputEventKey
	var key_down := key != null and key.pressed and not key.echo
	if key_down and key.physical_keycode == KEY_E:
		interact = true
	if state == State.CHOICE:
		if key_down and key.physical_keycode == KEY_1:
			_choose(false)
		elif key_down and key.physical_keycode == KEY_2:
			_choose(true)
		return
	if not interact:
		return
	if state == State.PLAYING:
		_interact()
		get_viewport().set_input_as_handled()
	elif state == State.DIALOG:
		_advance_dialog()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- lógica
func _lit_count() -> int:
	var n := 0
	for lamp in lamps:
		if lamp["lit"]:
			n += 1
	return n


func _interact() -> void:
	if player_pos.distance_to(npc_pos) < TALK_DISTANCE:
		if not talked_to_npc:
			talked_to_npc = true
			_start_dialog([
				"Vendedor: ¡Oiga, joven! ¿Va a cruzar el barrio a estas horas?",
				"Vendedor: Dicen que por aquí camina la Dama Tapada: elegante, con el rostro cubierto...",
				"Vendedor: Los que la siguen no vuelven. Encienda los 3 faroles de la calle y no la mire a la cara.",
			], "")
		else:
			_start_dialog(["Vendedor: Faroles encendidos: %d de 3. ¡Apúrese!" % _lit_count()], "")
		return
	for lamp in lamps:
		if not lamp["lit"] and player_pos.distance_to(lamp["pos"]) < TALK_DISTANCE:
			lamp["lit"] = true
			var n := _lit_count()
			if n < lamps.size():
				_start_dialog(["Encendiste un farol (%d de 3). La calle se ve un poco más clara." % n], "")
			else:
				_start_dialog([
					"Encendiste el último farol (3 de 3).",
					"Al fondo de la calle aparece una mujer elegante con el rostro cubierto por un velo...",
				], "")
			return
	if _lit_count() == lamps.size() and player_pos.distance_to(dama_pos) < TALK_DISTANCE + 20.0:
		_start_dialog([
			"Dama Tapada: Buenas noches, caballero... ¿me acompaña hasta el callejón?",
			"Un olor extraño llena la calle. Tienes que decidir.",
		], "choice")


func _start_dialog(lines: Array, next_step: String) -> void:
	dialog_lines = PackedStringArray(lines)
	dialog_index = 0
	dialog_next = next_step
	state = State.DIALOG
	dialog_label.text = dialog_lines[0] + "\n\n[E / Espacio para continuar]"
	dialog_panel.visible = true


func _advance_dialog() -> void:
	dialog_index += 1
	if dialog_index < dialog_lines.size():
		dialog_label.text = dialog_lines[dialog_index] + "\n\n[E / Espacio para continuar]"
		return
	dialog_panel.visible = false
	if dialog_next == "choice":
		state = State.CHOICE
		choice_panel.visible = true
	else:
		state = State.PLAYING


func _choose(good: bool) -> void:
	choice_panel.visible = false
	state = State.ENDING
	end_screen.visible = true
	if good:
		end_title.text = "FINAL: Llegaste a casa"
		end_text.text = "No la miraste a la cara y seguiste la luz de los faroles.\nLa Dama Tapada se desvaneció entre la neblina del Guayas."
	else:
		end_title.text = "FINAL: Te llevó el susto"
		end_text.text = "La seguiste hasta el callejón. Al levantar el velo, viste su rostro...\nNadie volvió a saber de ti. (Vuelve a intentarlo para el final bueno)"
	end_button.text = "Ver créditos"


func _show_credits() -> void:
	state = State.CREDITS
	end_title.text = "CRÉDITOS"
	end_text.text = "La Dama Tapada - Demo PyWeekend\nLeyenda adaptada: La Dama Tapada (Guayaquil, Ecuador)\nJuego de prueba de la organización del PyWeekend 19 - ESPOL\nProgramación: [Tu nombre aquí]\nHecho con Godot Engine 4 y GDScript - Gráficos dibujados por código\n¡Gracias por jugar!"
	end_button.text = "Volver al inicio"


func _on_end_button() -> void:
	if state == State.ENDING:
		_show_credits()
	else:
		_show_title()


func _start_game() -> void:
	player_pos = Vector2(70, 420)
	talked_to_npc = false
	for lamp in lamps:
		lamp["lit"] = false
	title_screen.visible = false
	end_screen.visible = false
	hud_label.visible = true
	state = State.PLAYING
	_start_dialog([
		"Guayaquil, 1700 y tantos. Es medianoche y debes volver a casa por una calle oscura.",
		"Muévete con las flechas o WASD. Interactúa con E o Espacio. Habla primero con el vendedor.",
	], "")


func _show_title() -> void:
	state = State.TITLE
	title_screen.visible = true
	end_screen.visible = false
	dialog_panel.visible = false
	choice_panel.visible = false
	hud_label.visible = false


func _update_hud() -> void:
	var text := "Faroles: %d / 3" % _lit_count()
	if hint_timer > 0.0:
		text += "   |   Está demasiado oscuro... enciende los 3 faroles."
	elif _lit_count() == lamps.size():
		text += "   |   Acércate a la figura del fondo y presiona E."
	hud_label.text = text


# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	if state == State.TITLE:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), C_SKY)
		return
	var font := ThemeDB.fallback_font
	# Cielo, luna y casas coloniales
	draw_rect(Rect2(0, 0, SCREEN.x, STREET_TOP), C_SKY)
	draw_circle(Vector2(820, 70), 34, C_CREAM)
	for i in range(7):
		var x := 10.0 + i * 140.0
		var h := 150.0 + (i % 3) * 25.0
		draw_rect(Rect2(x, STREET_TOP - h, 125, h), Color("#3d2370"))
		draw_rect(Rect2(x - 6, STREET_TOP - h - 10, 137, 12), Color("#8a3b2c"))
		for wy in range(2):
			var lit_window := (i + wy) % 2 == 0
			draw_rect(Rect2(x + 20, STREET_TOP - h + 25 + wy * 60, 28, 34), C_YELLOW if lit_window else Color("#1c0d3a"))
			draw_rect(Rect2(x + 75, STREET_TOP - h + 25 + wy * 60, 28, 34), Color("#1c0d3a") if lit_window else C_YELLOW)
	# Calle empedrada
	draw_rect(Rect2(0, STREET_TOP, SCREEN.x, SCREEN.y - STREET_TOP), Color("#4a3f63"))
	for row in range(6):
		var y := STREET_TOP + 20.0 + row * 40.0
		draw_line(Vector2(0, y), Vector2(SCREEN.x, y), Color("#3a3150"), 2.0)
	# Faroles
	for lamp in lamps:
		var p: Vector2 = lamp["pos"]
		if lamp["lit"]:
			draw_circle(p + Vector2(0, -10), 70, Color(1.0, 0.83, 0.16, 0.18))
		draw_rect(Rect2(p.x - 4, p.y - 10, 8, 75), Color("#222222"))
		draw_circle(p + Vector2(0, -14), 12, C_YELLOW if lamp["lit"] else Color("#555555"))
	# Vendedor
	draw_rect(Rect2(npc_pos.x - 14, npc_pos.y - 10, 28, 40), C_BLUE)
	draw_circle(npc_pos + Vector2(0, -20), 12, Color("#c98d5f"))
	draw_string(font, npc_pos + Vector2(-34, -40), "Vendedor", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CREAM)
	# Dama Tapada (aparece con los 3 faroles)
	if _lit_count() == lamps.size():
		var a := 0.65 + 0.3 * sin(elapsed * 3.0)
		var veil := PackedVector2Array([dama_pos + Vector2(0, -60), dama_pos + Vector2(26, 40), dama_pos + Vector2(-26, 40)])
		draw_colored_polygon(veil, Color(0.05, 0.02, 0.1, a))
		draw_circle(dama_pos + Vector2(0, -48), 13, Color(0.2, 0.15, 0.3, a))
		draw_string(font, dama_pos + Vector2(-30, -75), "¿...?", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, C_CREAM)
	# Jugador
	draw_rect(Rect2(player_pos.x - 12, player_pos.y - 8, 24, 34), C_ORANGE)
	draw_circle(player_pos + Vector2(0, -16), 11, Color("#e0b088"))
	draw_rect(Rect2(player_pos.x - 16, player_pos.y - 30, 32, 6), Color("#5a3a1a"))
	# Oscuridad: baja a medida que se encienden faroles
	var darkness := 0.55 - 0.15 * _lit_count()
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0, 0, 0, darkness))


# ---------------------------------------------------------------- interfaz
func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)

	# Pantalla de inicio (el botón Jugar también habilita el audio en la web)
	title_screen = _make_center_box([
		_make_label("PYWEEKEND 19 · DEMO", 18, C_BLUE),
		_make_label("LA DAMA TAPADA", 48, C_YELLOW),
		_make_label("Una leyenda de Guayaquil en un RPG corto", 20, C_CREAM),
		_make_button("Jugar", _start_game),
		_make_label("Flechas / WASD: moverse   ·   E / Espacio: interactuar", 16, C_CREAM),
	])

	hud_label = _make_label("", 18, C_YELLOW)
	hud_label.position = Vector2(16, 10)
	ui.add_child(hud_label)

	# Caja de diálogo
	dialog_panel = PanelContainer.new()
	dialog_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialog_panel.offset_left = 20
	dialog_panel.offset_right = -20
	dialog_panel.offset_top = -140
	dialog_panel.offset_bottom = -16
	dialog_panel.add_theme_stylebox_override("panel", _panel_style())
	dialog_label = _make_label("", 20, Color.WHITE)
	dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_panel.add_child(dialog_label)
	ui.add_child(dialog_panel)

	# Decisión
	choice_panel = PanelContainer.new()
	choice_panel.set_anchors_preset(Control.PRESET_CENTER)
	choice_panel.offset_left = -300
	choice_panel.offset_right = 300
	choice_panel.offset_top = -90
	choice_panel.offset_bottom = 90
	choice_panel.add_theme_stylebox_override("panel", _panel_style())
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 12)
	choices.add_child(_make_label("¿Qué haces?", 22, C_YELLOW))
	choices.add_child(_make_button("1. Seguirla hasta el callejón", func(): _choose(false)))
	choices.add_child(_make_button("2. No mirarla y seguir la luz de los faroles", func(): _choose(true)))
	choice_panel.add_child(choices)
	ui.add_child(choice_panel)

	# Final y créditos
	end_title = _make_label("", 34, C_YELLOW)
	end_text = _make_label("", 20, C_CREAM)
	end_button = _make_button("Ver créditos", _on_end_button)
	end_screen = _make_center_box([end_title, end_text, end_button])


func _make_center_box(children: Array) -> Control:
	var root := ColorRect.new()
	root.color = Color(0.17, 0.06, 0.33, 0.96)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	for child in children:
		box.add_child(child)
	center.add_child(box)
	root.add_child(center)
	ui.add_child(root)
	return root


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 48)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(callback)
	return button


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.04, 0.22, 0.95)
	style.border_color = C_VIOLET
	style.set_border_width_all(3)
	style.set_content_margin_all(16)
	return style
