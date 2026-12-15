class_name SwipeScroll
extends Node
## Deslizar con el dedo una lista (las tarjetas del catálogo de construir), como en el móvil:
## arrastrar mueve la lista y, al soltar, sigue un poco por la inercia. Las tarjetas son
## botones y se quedaban con el toque, así que la lista no se movía; ahora el arrastre se
## mira antes que los botones y, si ha habido arrastre, el toque no cuenta como pulsación.

## Lo que hay que mover el dedo para que sea arrastrar y no tocar.
const SLOP := 14.0
## Cuánto frena la inercia por segundo (0..1: lo que queda de velocidad tras un segundo).
const FRICTION := 0.02

var scroll: ScrollContainer
var _finger := -1
var _start := Vector2.ZERO
var _dragging := false
var _swiped := false
var _velocity := 0.0


func _init(target: ScrollContainer) -> void:
	scroll = target


## ¿El último toque fue un arrastre? (entonces no se pulsa la tarjeta que había debajo)
func just_swiped() -> bool:
	return _swiped


func _input(event: InputEvent) -> void:
	if scroll == null or not scroll.is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _finger == -1 and scroll.get_global_rect().has_point(event.position):
				_finger = event.index
				_start = event.position
				_dragging = false
				_swiped = false
				_velocity = 0.0
		elif event.index == _finger:
			_finger = -1
			_dragging = false
	elif event is InputEventScreenDrag and event.index == _finger:
		if not _dragging and absf(event.position.x - _start.x) > SLOP:
			_dragging = true
			_swiped = true
		if _dragging:
			scroll.scroll_horizontal -= int(event.relative.x)
			var dt := maxf(get_process_delta_time(), 1.0 / 120.0)
			_velocity = lerpf(_velocity, -event.relative.x / dt, 0.5)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _finger != -1 or absf(_velocity) < 20.0:
		return
	scroll.scroll_horizontal += int(_velocity * delta)
	_velocity *= pow(FRICTION, delta)
	var bar := scroll.get_h_scroll_bar()
	if scroll.scroll_horizontal <= 0 or scroll.scroll_horizontal >= int(bar.max_value - bar.page):
		_velocity = 0.0
