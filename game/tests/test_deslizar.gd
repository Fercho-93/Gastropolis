extends RefCounted
## Pruebas de las listas que se deslizan con el dedo (TouchList), con pulsaciones y
## arrastres que pasan por los botones y las listas de verdad.
## `t` es el ejecutor (run_tests.gd).

const FINGER := Vector2(200, 150)


static func run(t) -> void:
	await _cards_and_buttons(t)
	await _computer(t)


## El dedo le llega a la interfaz como ratón (así lo convierte Godot en el móvil). Se manda
## directo a la ventana porque sin pantalla no hay ventana de verdad que traduzca posiciones.
static func _touch(t, pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	t.root.push_input(e, true)
	await t.process_frame


static func _swipe(t, from: Vector2, by: Vector2) -> void:
	await _touch(t, from, true)
	for i in 10:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from + by * (i + 1) / 10.0
		e.global_position = e.position
		e.relative = by / 10.0
		t.root.push_input(e, true)
		await t.process_frame
	await _touch(t, from + by, false)


## Una lista de tarjetas con botones: arrastrar encima la mueve sin pulsar; tocar, pulsa.
static func _cards_and_buttons(t) -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(400, 300)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var pressed := []
	for i in 12:
		var card := PanelContainer.new()
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 100)
		button.pressed.connect(func(): pressed.append(i))
		card.add_child(button)
		list.add_child(card)
	TouchList.prepare(scroll)
	t.root.add_child(scroll)
	await t.process_frame
	await _touch(t, FINGER, true)
	await _touch(t, FINGER, false)
	t.check(pressed.size() == 1, "un toque en un botón de la lista lo pulsa (%s)" % [pressed])
	await _swipe(t, FINGER, Vector2(0, -100))
	t.check(scroll.scroll_vertical > 50, "arrastrar sobre los botones desliza la lista (%d)" % scroll.scroll_vertical)
	t.check(pressed.size() == 1, "al arrastrar no se pulsa el botón de debajo (%s)" % [pressed])
	scroll.queue_free()
	await t.process_frame


## Todas las secciones del ordenador que no caben enteras se deslizan, se toque donde se toque.
static func _computer(t) -> void:
	var game = t.root.get_node("Game")
	game.start_scenario("montado")
	await t.process_frame
	var screen := ComputerScreen.new()
	screen.size = Vector2(1100, 620)
	screen.theme = load("res://ui/theme/game_theme.tres")
	t.root.add_child(screen)
	screen.open()
	var moved := 0
	for id in ComputerScreen.MODULES:
		screen.show_module(id)
		for k in 3:
			await t.process_frame
		var bar := screen._scroll.get_v_scroll_bar()
		var room := bar.max_value - bar.page
		if room < 60.0:
			continue
		var area: Rect2 = screen._scroll.get_global_rect()
		for x in [0.1, 0.35, 0.6, 0.93]:
			screen._scroll.scroll_vertical = 0
			# El dedo de la prueba no pasa por Input, que es lo que frena el refresco de cada segundo
			# mientras se toca: se aparta para que no caiga a mitad del gesto.
			screen._refresh_left = 1000.0
			await _swipe(t, area.position + area.size * Vector2(x, 0.8), Vector2(0, -120))
			t.check(screen._scroll.scroll_vertical >= 40, "ordenador, %s: se desliza desde el %d %% del ancho (%d)" % [id, x * 100, screen._scroll.scroll_vertical])
			moved += 1
			for k in 2:
				await t.process_frame
	t.check(moved > 0, "alguna sección del ordenador es más larga que la pantalla")
	screen.queue_free()
	await t.process_frame
