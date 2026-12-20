class_name CustomerMind
extends RefCounted
## Lo que pasa por la cabeza de UNA persona de un grupo de clientes: sus necesidades, sus
## momentos, lo que está haciendo y lo que ha pedido. El grupo sigue siendo quien decide el
## guion de la visita (pedir, comer, pagar); cada persona decide sus pequeños gestos.
## Lógica pura: CustomerAI la rellena y la hace pensar.

## Índice del miembro en el grupo.
var member := 0
## Es un niño (sus necesidades y lo que puede hacer cambian).
var is_child := false
## Vecino que es (o null si es anónimo o un niño).
var who: Neighbor = null
var needs: Needs
## Puntos por minuto que pierde cada necesidad (con su perfil, rasgos y edad ya aplicados).
var rates := {}
var moments := Moodlets.new()
## Momentos que cuentan en la valoración final: id -> valor (el último, sin repetirlos).
var marks := {}
## Acción que está haciendo ahora ("" = nada especial) y hasta qué minuto.
var activity := ""
var activity_until := 0.0
## Gesto que se ve (lo que lee bot.gd) y el icono del bocadillo de esa acción.
var gesture := ""
var icon := ""
## Minuto en el que le toca volver a pensar y la última vez que se actualizaron sus necesidades.
var next_think := 0.0
var last_update := 0.0
## Las mejores opciones de la última vez que pensó ([{id, puntos}]), para el menú de pruebas.
var last_options: Array = []
## Minutos de comida que le quedan, lo que le sube el hambre por minuto mientras come y qué
## tiene delante ("plato" o "cafe").
var eat_left := 0.0
var eat_rate := 0.0
var eat_kind := ""
## Vaso que le queda (0 = nada, 1 = lleno).
var drink_left := 0.0
## Plato principal que ha pedido (para la ficha y lo que cuenta al gestor).
var main_dish := ""
## Euros que lleva pedidos.
var spent := 0.0
## Lo que quiere en la siguiente ronda: "postre", "cafe", "bebida" -> true.
var wants := {}
## Minuto en que le sirvieron lo último (para la foto al plato).
var served_at := -100.0
## Castigo al ánimo por necesidades mal cubiertas (0 a -0,3); lo calcula CustomerAI al pensar.
var needs_penalty := 0.0
## Cuánto le gusta cada acción por cómo es (perfil, rasgos, edad): no cambia en la visita,
## así que se calcula una vez (id de acción -> factor).
var liking := {}


## Lo que aporta esta persona al ánimo del grupo: necesidades y sus momentos (40 puntos de
## momento = el ánimo entero, como los momentos del grupo).
func mood_term(now: float) -> float:
	return needs_penalty + moments.total(now) / CustomerGroup.MOMENT_SCALE


## ¿Está haciendo ahora mismo esta acción?
func doing(action_id: String, now: float) -> bool:
	return activity == action_id and now < activity_until


## Suma de lo que le ha marcado la visita (puntos que van a la valoración final).
func marks_total() -> float:
	var total := 0.0
	for id in marks:
		total += float(marks[id])
	return total
