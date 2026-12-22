class_name TouchList
extends RefCounted
## Listas largas que se deslizan con el dedo (el ordenador del despacho, las partidas
## guardadas, el menú de pruebas). ScrollContainer ya sabe deslizarse, con su inercia, y anula
## la pulsación del botón de debajo; pero las tarjetas y los botones se quedaban con el toque
## y no le llegaba nunca. Aquí se les dice que lo dejen pasar también a la lista.

## Lo que hay que mover el dedo para que sea arrastrar y no tocar: sin este margen, el
## temblor de un toque anularía los botones.
const SLOP := 14


## Prepara la lista. Hay que llamarlo otra vez cada vez que se rehace su contenido.
static func prepare(scroll: ScrollContainer) -> void:
	scroll.scroll_deadzone = SLOP
	for child in scroll.get_children():
		_let_through(child)


static func _let_through(node: Node) -> void:
	if node is Control and node.mouse_filter == Control.MOUSE_FILTER_STOP:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	# Los desplegables se abren al apoyar el dedo: en una lista, mejor al levantarlo, para
	# poder arrastrar también desde ellos.
	if node is BaseButton:
		node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for child in node.get_children():
		_let_through(child)
