class_name CustomerGroup
extends RefCounted
## Un grupo de clientes que llega, espera, se sienta, pide, come, paga y se va.
## Cada ronda (bebidas, comida, postre y café, otra ronda) repite ESPERANDO_PEDIR ->
## ESPERANDO_COMIDA -> (COMIENDO): el camarero no necesita saber en qué ronda están.
## SOBREMESA y PAGANDO no necesitan a nadie del personal.

enum State {
	LLEGANDO,
	EN_COLA,
	YENDO_A_MESA,
	ESPERANDO_PEDIR,
	ESPERANDO_COMIDA,
	COMIENDO,
	ESPERANDO_CUENTA,
	SALIENDO,
	FUERA,
	## Ya han comido: charlan un rato (y quizá piden otra ronda) antes de pedir la cuenta.
	SOBREMESA,
	## Ya han pagado: se reparten la cuenta, recogen y se levantan.
	PAGANDO,
}

const STATE_NAMES := {
	State.LLEGANDO: "Llegando",
	State.EN_COLA: "Esperando sitio",
	State.YENDO_A_MESA: "Sentándose",
	State.ESPERANDO_PEDIR: "Quiere pedir",
	State.ESPERANDO_COMIDA: "Esperando la comida",
	State.COMIENDO: "Comiendo",
	State.ESPERANDO_CUENTA: "Quiere pagar",
	State.SALIENDO: "Se va",
	State.FUERA: "Fuera",
	State.SOBREMESA: "De sobremesa",
	State.PAGANDO: "Pagando",
}

## Rondas de la visita y lo que se pide en cada una.
const ROUND_NAMES := {
	"bebidas": "Bebidas", "comida": "Comida", "postre": "Postre y café", "copas": "Otra ronda",
}

## Puntos de momento que equivalen al ánimo entero (y 1 punto = 1 punto de satisfacción).
const MOMENT_SCALE := 40.0

## Minutos que un grupo tolera en cada espera antes de empezar a enfadarse.
## Si espera el doble, se marcha.
const PATIENCE := {
	State.EN_COLA: 24.0,
	State.ESPERANDO_PEDIR: 13.0,
	State.ESPERANDO_COMIDA: 24.0,
	State.ESPERANDO_CUENTA: 13.0,
}

var id: int
var size: int
## Acumulados de la visita para que un instante de ruido no marque toda la comida.
var exposure_time := 0.0
var exposure_loss := 0.0
var heat_stress := 0.0
var members: Array[Mover] = []
var state: State = State.LLEGANDO
## Minutos que lleva en el estado actual.
var state_time := 0.0
## Unos grupos son más pacientes que otros.
var patience_factor := 1.0
## Minutos extra de paciencia mientras esperan la comida (según lo que tarden los platos).
var food_patience_extra := 0.0
var table: RestaurantLayout.Table = null
var queue_cell := Vector2i(-999, -999)
## Camarero (StaffMember) que le está atendiendo ahora mismo.
var waiter = null
var dishes: Array[String] = []
var dishes_ready := 0
var eat_time_left := 0.0
var bill := 0.0
## Lo que costaría la cuenta a precios "normales" de mercado.
var fair_bill := 0.0
## Penalización acumulada por esperas excesivas (0 = ninguna).
var wait_penalty := 0.0
var food_quality_sum := 0.0
var service_scores: Array[float] = []
var satisfaction := -1.0
var left_angry := false
var leave_reason := ""
## Ajuste de ánimo sin causa concreta (0-1); compatibilidad: lo que se explica va en `moments`.
var mood_bonus := 0.0
## Minutos extra de paciencia en la espera actual (p. ej. tras disculparse el gestor).
var patience_bonus := 0.0
## Conversaciones ya tenidas con el gestor: opción -> true (no se repiten los efectos).
var talked := {}
## Euros que se les ha invitado (se descuentan de la cuenta).
var comp_value := 0.0
## Cliente habitual (nombre) o "" si no lo es.
var regular_name := ""
## Crítico gastronómico de incógnito (su reseña pesa mucho en la reputación).
var is_critic := false
## Celebran un cumpleaños.
var birthday := false
## Miembro que es un niño (-1 si no hay): se aburre y se levanta a corretear.
var child_member := -1
## El niño: "" (en su sitio), "jugando" o "volviendo".
var child_state := ""
var child_timer := 0.0
## Ya se han quejado en voz alta (solo una vez).
var complained := false
## Hasta qué minuto se les oye quejarse ("¡Oiga!").
var shout_until := -1.0
## Vecino (Neighbor) que es cada miembro, o null (niños, clientes anónimos).
var people: Array = []
## Viaje al baño de un miembro: necesita ir (wc_need), quién (wc_member), "" / "yendo" /
## "dentro" / "al_lavabo" / "lavando" / "volviendo", la casilla a la que va y cuánto le queda dentro.
var wc_need := false
var wc_member := 0
var wc_state := ""
var wc_cell := Vector2i(-999, -999)
var wc_timer := 0.0
var wc_done := false
## Quería ir al baño y no había.
var wc_denied := false
## Baños en los que está (id de la habitación) y minutos que lleva esperando a que haya un puesto libre.
var wc_room := -1
## Puesto que usa (su casilla) y qué es: "cabina", "urinario" o "inodoro".
var wc_stall := Vector2i(-999, -999)
var wc_kind := ""
var wc_wait := 0.0
## Quien lidera el grupo deja los abrigos en el ropero: "" / "yendo" / "dejando" / "volviendo".
var coat_state := ""
var coat_cell := Vector2i(-999, -999)
var coat_timer := 0.0
## Lo cómodas que son las sillas de su mesa (0-100): más paciencia sentados.
var comfort := 50.0
## Esperan mesa sentados en un banco o sofá de espera.
var waiting_seated := false
## Esperan mesa sentados en la barra: sus taburetes y si ya han pedido algo.
var at_bar := false
var bar_cells: Array[Vector2i] = []
var bar_paid := false
## Alguien del grupo ha propuesto esperar en la barra (lo decide su IA).
var bar_wish := false

# --- IA de los clientes (CustomerAI) ------------------------------------------------------
## Minuto de juego de la última actualización (para los momentos y el ánimo).
var now := 0.0
## Lo que piensa y necesita cada miembro (vacío hasta que la IA los conoce).
var minds: Array[CustomerMind] = []
## Momentos que viven todos a la vez (el gestor les saluda, la mesa de al lado grita...).
var moments := Moodlets.new()
## Momentos del grupo que cuentan en la valoración final: id -> valor.
var marks := {}
## Ronda que van a pedir o que esperan: "bebidas", "comida", "postre" o "copas".
var round := "comida"
## Lo pedido en la ronda actual: [{receta, quien}] (quien = miembro, o -1 si es para compartir).
var items: Array[Dictionary] = []
## Rondas ya servidas (ids) y si alguna vez se les ha servido algo.
var rounds_done: Array[String] = []
var served_any := false
## Minuto en que la ronda quedó lista en el pase (-1 = aún no): si tarda en llegar, se enfría.
var ready_since := -1.0
## Calidad de lo que han comido (sin contar bebidas ni cafés) para la valoración.
var meal_quality_sum := 0.0
var meal_quality_count := 0
## Bebidas y cafés de la ronda actual: los sirve el camarero sin pasar por los cocineros,
## así que cuentan como listos desde que se piden (y no entran en la calidad de la comida).
var poured := 0
## Minutos de sobremesa que les quedan y si alguien pedirá otra ronda a mitad.
var sobremesa_left := 0.0
var wants_another_round := false
## Minutos que tardan en pagar y repartirse la cuenta.
var pay_left := 0.0
## Han mirado desde la puerta si entrar; y si se fueron sin entrar.
var door_checked := false
var turned_away := false
## Traen abrigos (según el tiempo) y si los han dejado en el ropero.
var has_coats := false
var coat_left := false
## Salida de un miembro (a llamar por teléfono, a fumar): quién, "" / "yendo" / "fuera" /
## "volviendo", a dónde y cuánto le queda fuera.
var trip_member := -1
var trip_state := ""
var trip_cell := Vector2i(-999, -999)
var trip_timer := 0.0
## El niño ha pedido levantarse a jugar (lo decide su IA).
var child_wants_play := false
## Barrio vivo: vínculo (SocialTies) con el que vienen juntos (pareja, familia...) o -1, y
## nombre del niño de la familia (el mismo en cada visita) o "".
var tie_id := -1
var child_name := ""


func set_state(new_state: State) -> void:
	if PATIENCE.has(state):
		var limit := patience_limit()
		wait_penalty += maxf(0.0, state_time - limit) / limit
	state = new_state
	state_time = 0.0
	patience_bonus = 0.0


func patience_limit() -> float:
	if not PATIENCE.has(state):
		return INF
	var extra := food_patience_extra if state == State.ESPERANDO_COMIDA else 0.0
	return (PATIENCE[state] + extra) * patience_factor * comfort_factor() + patience_bonus


## Sentados a gusto se espera mejor: en la mesa, de ×0,9 (sillas incómodas) a ×1,1 (butacas);
## esperando mesa en un banco o sofá, ×1,5.
func comfort_factor() -> float:
	if state == State.EN_COLA:
		return 1.5 if waiting_seated else 1.0
	if state == State.ESPERANDO_PEDIR or state == State.ESPERANDO_COMIDA or state == State.ESPERANDO_CUENTA:
		return 0.9 + clampf(comfort, 0.0, 100.0) / 500.0
	return 1.0


func is_fed_up() -> bool:
	return state_time > 2.0 * patience_limit()


## Ánimo del grupo de 0 (furioso) a 1 (contento): la paciencia en las esperas (como
## siempre), más los momentos que han vivido y lo bien o mal cubiertas que tienen las
## necesidades (media de las personas).
func mood() -> float:
	var current := 0.0
	if PATIENCE.has(state):
		current = maxf(0.0, state_time - patience_limit()) / patience_limit()
	var m := 1.0 - 0.5 * (wait_penalty + current) + mood_bonus + moments.total(now) / MOMENT_SCALE
	if not minds.is_empty():
		var people := 0.0
		for mind in minds:
			people += mind.mood_term(now)
		m += people / minds.size()
	return clampf(m, 0.0, 1.0)


## Levantan la mano para llamar al camarero si llevan un rato esperando a pedir o pagar
## (o si alguien del grupo ha decidido llamarle).
func hand_raised() -> bool:
	if (state != State.ESPERANDO_PEDIR and state != State.ESPERANDO_CUENTA) or waiter != null:
		return false
	if state_time > 0.5 * patience_limit():
		return true
	for mind in minds:
		if mind.doing("levantar_mano", now):
			return true
	return false


## Lo que tiene en la cabeza el miembro `member` (o null si la IA aún no le conoce).
func mind_of(member: int) -> CustomerMind:
	return minds[member] if member >= 0 and member < minds.size() else null


## ¿Siguen sentados a la mesa (a lo largo de toda la visita, entre rondas)?
func at_table() -> bool:
	return table != null and state in [State.ESPERANDO_PEDIR, State.ESPERANDO_COMIDA, State.COMIENDO,
			State.ESPERANDO_CUENTA, State.SOBREMESA, State.PAGANDO]


func is_food_ready() -> bool:
	return state == State.ESPERANDO_COMIDA and not dishes.is_empty() and dishes_ready >= dishes.size()


func all_arrived() -> bool:
	for m in members:
		if not m.arrived():
			return false
	return true


## Vecino que es el miembro `member` (o null si no se sabe quién es).
func person(member: int) -> Neighbor:
	return people[member] if member >= 0 and member < people.size() else null


## Media del perfil y rasgos de los adultos del grupo para un efecto (1.0 si son anónimos).
func factor(effect: String) -> float:
	var total := 0.0
	var count := 0
	for p in people:
		if p != null:
			total += p.factor(effect)
			count += 1
	return total / count if count > 0 else 1.0


## ¿Alguien del grupo tiene este rasgo?
func has_trait(trait_id: String) -> bool:
	for p in people:
		if p != null and p.has_trait(trait_id):
			return true
	return false


func state_name() -> String:
	return STATE_NAMES[state]
